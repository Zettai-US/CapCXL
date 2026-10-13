#!/usr/bin/env python3
"""Qwen3-0.6B FP32 CPU inference with master weights in native CapCXL DAX.

Runs through run_guarded.py; overwrites the idle DAX arena. KV cache and scratch
stay in DRAM. Optional --cache-mib explicitly enables hybrid placement with a
bounded BF16 DRAM weight cache, cold-filled within each generation's timing.
Does not program CEU, change drivers, use CUDA, or reboot.
"""
import argparse
import ctypes
import hashlib
import json
import mmap
import os
from pathlib import Path
import statistics
import subprocess
import sys
import time

REVISION = 'c1899de289a04d12100db370d81485cdf75e47ca'
WEIGHT_SHA256 = 'f47f71177f32bcd101b7573ec9171e6a57f4f4d31148d38e382306f42996874b'
MODEL = Path('/root/.cache/huggingface/hub/models--Qwen--Qwen3-0.6B/snapshots')/REVISION
ACCEPTANCE = Path('/root/capcxl-kernel7-20261012/evidence/full-acceptance/result.json')


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def digest(path):
    with Path(path).open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def save(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False)+'\n')


def worker(a):
    # All inference is CPU-only; do not initialize or allocate on the shared GPU.
    os.environ.update(CUDA_VISIBLE_DEVICES='', HF_HUB_OFFLINE='1',
                      TRANSFORMERS_OFFLINE='1', TOKENIZERS_PARALLELISM='false',
                      MKL_NUM_THREADS=str(a.threads), MKL_DYNAMIC='FALSE',
                      OMP_PROC_BIND='false')
    os.environ.pop('OMP_PLACES',None)
    require(os.environ.get('CAPCXL_BACKEND') == 'dax', 'Use the guarded launcher')
    import torch
    import transformers
    from transformers import AutoModelForCausalLM, AutoTokenizer

    out = a.output
    out.mkdir(parents=True, exist_ok=False)
    torch.set_num_threads(a.threads)
    torch.set_num_interop_threads(1)
    torch.backends.mkldnn.enabled = False
    torch.set_grad_enabled(False)
    torch.manual_seed(42)
    require(len(os.sched_getaffinity(0)) == a.threads, 'Unexpected CPU affinity')
    require(digest(a.model/'model.safetensors') == WEIGHT_SHA256,
            'Model weights differ from the pinned official snapshot')
    manifest = dict(model='Qwen/Qwen3-0.6B', revision=REVISION,
                    files={p.name:digest(p) for p in a.model.iterdir()
                           if p.is_file() and not p.name.startswith('.')},
                    runner_sha256=digest(__file__), torch=torch.__version__,
                    transformers=transformers.__version__, python=sys.version,
                    kernel=os.uname().release, threads=a.threads,
                    cpus=sorted(os.sched_getaffinity(0)), dtype='float32',
                    dax_storage=a.storage, cache_budget_bytes=a.cache_mib*2**20,
                    weight_cache_tier='dram' if a.cache_mib else 'none',
                    attention='eager', mkldnn=False, cuda_visible_devices='',
                    weight_tiers=['dram','dax'], kv_cache_tier='dram',
                    scratch_tier='dram', app_capability_instrumentation=False,
                    thinking=False, decoding='greedy', batch_size=1,
                    prompt_tokens=a.prompt_tokens, new_tokens=a.new_tokens,
                    repeats=a.repeats, frequency_fixed=False)
    save(out/'manifest.json', manifest)
    (out/'torch-config.txt').write_text(torch.__config__.show())
    print('MODEL_HASH_PASS; loading CPU FP32 model', flush=True)
    tokenizer = AutoTokenizer.from_pretrained(a.model, local_files_only=True,
                                               trust_remote_code=False)
    model = AutoModelForCausalLM.from_pretrained(
        a.model, dtype=torch.float32, local_files_only=True,
        trust_remote_code=False, attn_implementation='eager').eval()
    require(model.config.model_type == 'qwen3' and model.config.num_hidden_layers == 28,
            'Wrong model architecture')
    require(model.lm_head.weight is model.model.embed_tokens.weight,
            'Expected tied embedding/head weights')
    storage_dtype = torch.bfloat16 if a.storage == 'bf16-stream' else torch.float32
    storage_bytes = 2 if a.storage == 'bf16-stream' else 4
    # A bounded, per-generation BF16 cache is a separate hybrid-placement mode.
    # It preserves numerical values, loads misses inside prefill timing and
    # never silently relabels DRAM cache hits as device reads.
    cache_state = dict(backend='dram', tensors={}, bytes=0, loads=0, hits=0,
                       dax_linear_bytes=0, plan={})
    if a.storage == 'bf16-stream':
        # The official checkpoint is BF16. Retain those exact values in DAX,
        # materializing only one Linear weight at a time for FP32 CPU GEMM.
        # Optional bounded caching is explicitly accounted separately below.
        import types
        def streamed_linear(module, inputs):
            weight = module.weight
            if cache_state['backend'] == 'dax':
                name = module._capcxl_weight_name
                amount = weight.numel()*weight.element_size()
                if name in cache_state['plan']:
                    if name not in cache_state['tensors']:
                        copy = weight.clone()
                        require(not (base <= copy.data_ptr() < base+length),
                                'Weight cache unexpectedly aliases DAX')
                        cache_state['tensors'][name] = copy
                        cache_state['bytes'] += amount
                        cache_state['loads'] += 1
                        cache_state['dax_linear_bytes'] += amount
                        require(cache_state['bytes'] <= a.cache_mib*2**20,
                                'Weight cache exceeded its declared budget')
                    else:
                        cache_state['hits'] += 1
                    weight = cache_state['tensors'][name]
                else:
                    cache_state['dax_linear_bytes'] += amount
            return torch.nn.functional.linear(inputs, weight.float(),
                None if module.bias is None else module.bias.float())
        for module in model.modules():
            if isinstance(module,torch.nn.Linear):
                module.forward = types.MethodType(streamed_linear,module)
            elif isinstance(module,torch.nn.Embedding):
                # Gather only requested rows in BF16 before promoting activations.
                module.register_forward_hook(lambda _m,_args,output:output.float())
    params = dict(model.named_parameters())
    names_by_id = {id(p):name for name,p in params.items()}
    linear_weights = {}
    for module in model.modules():
        if isinstance(module,torch.nn.Linear):
            name = names_by_id[id(module.weight)]
            module._capcxl_weight_name = name
            linear_weights[name] = module.weight.numel()*storage_bytes
    remaining = a.cache_mib*2**20
    for name,amount in sorted(linear_weights.items(),key=lambda row:(-row[1],row[0])):
        if amount <= remaining:
            cache_state['plan'][name] = amount
            remaining -= amount
    save(out/'cache-plan.json',dict(budget_bytes=a.cache_mib*2**20,
         selected_bytes=sum(cache_state['plan'].values()),weights=cache_state['plan'],
         policy='largest linear matrices first; deterministic name tie-break',
         lifetime='cleared before each generation; cold loads included in first-token time',
         cache_dtype='bfloat16',permanent_dram_weight_offload=False))
    dram = {n:p.detach() for n,p in params.items()}
    layout, offset = {}, 0
    for name, p in params.items():
        require(p.device.type == 'cpu' and p.dtype == torch.float32 and p.is_contiguous(),
                'Expected contiguous CPU FP32 parameters')
        offset = (offset+63)//64*64
        layout[name] = dict(offset=offset, bytes=p.numel()*storage_bytes, shape=list(p.shape))
        offset += p.numel()*storage_bytes
    device = Path('/sys/bus/dax/devices/dax0.0')
    alignment = int((device/'align').read_text(), 0)
    length = (offset+alignment-1)//alignment*alignment
    require(length <= int((device/'size').read_text(),0), 'Model exceeds DAX capacity')
    fd = os.open('/dev/dax0.0', os.O_RDWR)
    arena = mmap.mmap(fd, length, flags=mmap.MAP_SHARED,
                      prot=mmap.PROT_READ | mmap.PROT_WRITE)
    os.close(fd)
    base = ctypes.addressof(ctypes.c_char.from_buffer(arena))
    dax = {}
    for name, p in params.items():
        item = layout[name]
        target = torch.frombuffer(arena, dtype=storage_dtype, count=p.numel(),
                                  offset=item['offset']).reshape(p.shape)
        target.copy_(p)
        require(torch.equal(target.float(),p), 'DAX weight copy is not lossless: '+name)
        dax[name] = target
        item.update(dram_address=dram[name].data_ptr(), dax_address=target.data_ptr())
    maps = [line for line in Path('/proc/self/maps').read_text().splitlines()
            if '/dev/dax0.0' in line]
    require(len(maps) == 1, 'Expected one real device DAX mapping')
    lo, hi = (int(x,16) for x in maps[0].split()[0].split('-'))
    require(lo == base and hi-lo == length, 'DAX VMA differs from tensor arena')
    save(out/'placement.json', dict(base=base, mapped_bytes=length,
         unique_weight_bytes=sum(v['bytes'] for v in layout.values()),
         unique_parameters=sum(p.numel() for p in params.values()),
         every_tensor_copy_equal=True, maps=maps, tensors=layout))
    print('DAX_WEIGHTS_VERIFIED', len(params), 'tensors', length, 'mapped bytes', flush=True)

    def select(backend):
        cache_state['tensors'].clear()
        cache_state['backend'] = backend
        storage = dax if backend == 'dax' else dram
        for name, p in params.items():
            p.data = storage[name]
        for name, p in model.named_parameters():
            require(p.data_ptr() == storage[name].data_ptr(), 'Weight backing changed')
            in_dax = base <= p.data_ptr() and p.data_ptr()+p.numel()*p.element_size() <= base+length
            require(in_dax == (backend == 'dax'), 'Wrong weight tier')
        require(model.lm_head.weight.data_ptr() == model.model.embed_tokens.weight.data_ptr(),
                'Tied weight placement changed')

    def generate(ids, count, stop_eos):
        # Explicit forward loop separates prefill/first-token and subsequent decode.
        # No torch.compile, quantizer or GPU offloader. A requested cache lasts
        # only this generation and its cold loads remain in the timed region.
        cache_state['tensors'].clear()
        for field in ('bytes','loads','hits','dax_linear_bytes'):
            cache_state[field] = 0
        tokens, latencies, cache = [], [], None
        x = torch.tensor([ids], dtype=torch.long)
        first_logits = None
        started = time.perf_counter()
        for i in range(count):
            step = time.perf_counter()
            result = model(input_ids=x, past_key_values=cache, use_cache=True,
                           logits_to_keep=1)
            logits = result.logits[0,-1]
            require(bool(torch.isfinite(logits).all()), 'Non-finite logits')
            token = int(logits.argmax())
            latencies.append(time.perf_counter()-step)
            if i == 0:
                first_logits = logits.detach().clone()
            cache = result.past_key_values
            tokens.append(token)
            if stop_eos and token == model.config.eos_token_id:
                break
            x = torch.tensor([[token]], dtype=torch.long)
        seconds = time.perf_counter()-started
        decode = sum(latencies[1:])
        if cache_state['backend'] == 'dax':
            require(cache_state['loads'] == len(cache_state['plan']), 'Missing cache load')
            require(cache_state['hits'] == (len(tokens)-1)*len(cache_state['plan']),
                    'Unexpected cache lifetime or hit count')
        return (dict(input_tokens=len(ids), generated_tokens=len(tokens), token_ids=tokens,
                    text=tokenizer.decode(tokens,skip_special_tokens=True),
                    ttft_ms=1000*latencies[0], decode_tokens_s=(len(tokens)-1)/decode if decode else None,
                    total_seconds=seconds, step_seconds=latencies,
                    weight_cache=dict(budget_bytes=a.cache_mib*2**20,
                        resident_bytes=cache_state['bytes'],loads=cache_state['loads'],
                        hits=cache_state['hits'],logical_dax_linear_bytes=cache_state['dax_linear_bytes'],
                        byte_counter_scope='forward-call source bytes; not measured PCIe traffic')),
                    first_logits)

    # Observe real eager matrix-operation operands during one forward pass.
    from torch.utils._python_dispatch import TorchDispatchMode
    class WeightTrace(TorchDispatchMode):
        def __init__(self):
            super().__init__()
            self.calls = {}
        def __torch_dispatch__(self, func, types, args=(), kwargs=None):
            hits = [x for x in args if isinstance(x,torch.Tensor) and x.numel()
                    and base <= x.data_ptr() < base+length]
            if hits:
                key = str(func)
                self.calls[key] = self.calls.get(key,0)+1
            return func(*args,**(kwargs or {}))
    select('dax')
    with WeightTrace() as trace:
        generate([tokenizer.bos_token_id or 151643,9707],1,False)
    if a.storage == 'bf16-stream':
        require(trace.calls.get('aten._to_copy.default',0) +
                trace.calls.get('aten.clone.default',0) >= 28*7,
                'Did not observe each linear weight copied or promoted from DAX')
        require(trace.calls.get('aten.clone.default',0) == len(cache_state['plan']),
                'Cache load count differs from the planned DAX matrices')
        require(trace.calls.get('aten.embedding.default',0) == 1,
                'Embedding did not read DAX storage')
    else:
        require(trace.calls.get('aten.mm.default',0) >= 28*7,
                'Did not observe DAX-backed weights entering every decoder layer GEMM')
    save(out/'operator-placement.json', dict(dax_operand_calls=trace.calls,
         enabled_for_benchmarks=False))
    print('DAX_MATRIX_OPERANDS_VERIFIED',trace.calls,flush=True)

    prompts = [
        ('arithmetic','What is 17 plus 25? Reply with only the number.'),
        ('factual','What is the capital of France? Reply with only the city name.'),
        ('chinese','请用两句话解释什么是计算机内存。'),
    ]
    correctness = []
    for label, prompt in prompts:
        text = tokenizer.apply_chat_template([dict(role='user',content=prompt)],
            tokenize=False,add_generation_prompt=True,enable_thinking=False)
        ids = tokenizer(text,add_special_tokens=False)['input_ids']
        answers, logits = {}, {}
        for backend in ('dram','dax'):
            select(backend)
            answers[backend], logits[backend] = generate(ids,48,True)
        equal = answers['dram']['token_ids'] == answers['dax']['token_ids']
        max_error = (logits['dram']-logits['dax']).abs().max().item()
        record = dict(name=label,prompt=prompt,answers=answers,tokens_equal=equal,
                      first_logits_max_abs_error=max_error)
        correctness.append(record)
        save(out/'correctness.json',correctness)
        require(equal and max_error == 0, 'DRAM/DAX inference mismatch')
        print('CORRECTNESS_PASS',label,repr(answers['dax']['text']),flush=True)

    text = ('Computer memory stores data and instructions for running applications. '*64)
    ids = tokenizer(text,add_special_tokens=False)['input_ids'][:a.prompt_tokens]
    require(len(ids) == a.prompt_tokens, 'Prompt is too short')
    samples = []
    for repeat in range(a.repeats):
        order = ('dram','dax') if repeat % 2 == 0 else ('dax','dram')
        pair = {}
        for backend in order:
            select(backend)
            generate(ids[:8],2,False)  # Per-run warmup; model load/copy excluded.
            sample,_ = generate(ids,a.new_tokens,False)
            sample.update(backend=backend,repeat=repeat)
            samples.append(sample)
            pair[backend] = sample
            save(out/'measurements.json',samples)
            print('BENCH',backend,repeat,'ttft_ms',round(sample['ttft_ms'],2),
                  'decode_tokens_s',round(sample['decode_tokens_s'],3),flush=True)
        require(pair['dram']['token_ids'] == pair['dax']['token_ids'],
                'Benchmark generation differs between memory tiers')
    select('dram')
    for name,tensor in dax.items():
        require(torch.equal(tensor.float(),dram[name]), 'Weights changed during inference')
    medians = {b:{k:statistics.median(s[k] for s in samples if s['backend']==b)
               for k in ('ttft_ms','decode_tokens_s','total_seconds')} for b in ('dram','dax')}
    result = dict(passed=True,correctness_cases=len(correctness),
                  all_tokens_equal=True,all_first_logits_exact=True,
                  weights_unchanged=True,medians=medians,
                  decode_slowdown=medians['dram']['decode_tokens_s']/medians['dax']['decode_tokens_s'],
                  ttft_slowdown=medians['dax']['ttft_ms']/medians['dram']['ttft_ms'],
                  unique_weight_bytes=sum(v['bytes'] for v in layout.values()),
                  weight_cache_budget_bytes=a.cache_mib*2**20,
                  weight_cache_selected_bytes=sum(cache_state['plan'].values()),
                  placement_mode='hybrid_bf16_cache' if a.cache_mib else 'all_weights_dax',
                  samples=len(samples),hardware_audit_required=True)
    save(out/'result.json',result)
    print('QWEN_CAPCXL_INFERENCE_PASS',json.dumps(result),flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--model',type=Path,default=MODEL)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--native-acceptance',type=Path,default=ACCEPTANCE)
    p.add_argument('--threads',type=int,choices=(1,2,4,8),default=4)
    p.add_argument('--storage',choices=('fp32','bf16-stream'),default='fp32',
                   help='DAX weight format; bf16-stream promotes one linear matrix at a time losslessly')
    p.add_argument('--cache-mib',type=int,default=0,
                   help='Explicit per-generation DRAM BF16 weight-cache budget; cold loads timed')
    p.add_argument('--repeats',type=int,default=3)
    p.add_argument('--prompt-tokens',type=int,default=128)
    p.add_argument('--new-tokens',type=int,default=32)
    p.add_argument('--worker',action='store_true',help=argparse.SUPPRESS)
    a=p.parse_args()
    require(0 <= a.cache_mib <= 1024 and (a.cache_mib == 0 or a.storage == 'bf16-stream'),
            'Cache requires BF16 storage and a budget of at most 1024 MiB')
    require(1 <= a.repeats <= 20 and 2 <= a.new_tokens <= 256
            and 8 <= a.prompt_tokens <= 2048, 'Unsupported test dimensions')
    if a.worker:
        worker(a)
        return
    a.output=a.output.resolve()
    a.output.mkdir(parents=True,exist_ok=False)
    command=[sys.executable,str(Path(__file__).with_name('run_guarded.py')),
             '--out',str(a.output/'hardware'),'--backend','dax','--threads',str(a.threads),
             '--timeout','3600','--native-acceptance',str(a.native_acceptance),
             sys.executable,str(Path(__file__).resolve()),'--worker',
             '--model',str(a.model.resolve()),'--output',str(a.output/'inference'),
             '--threads',str(a.threads),'--repeats',str(a.repeats),
             '--storage',a.storage,
             '--cache-mib',str(a.cache_mib),
             '--prompt-tokens',str(a.prompt_tokens),'--new-tokens',str(a.new_tokens)]
    save(a.output/'command.json',command)
    r=subprocess.run(command)
    if r.returncode:
        save(a.output/'result.json',dict(passed=False,guard_exit_code=r.returncode))
        raise SystemExit(r.returncode)
    result=json.loads((a.output/'inference/result.json').read_text())
    audit=json.loads((a.output/'hardware/result.json').read_text())
    require(result['passed'] and audit['passed'], 'Inference or hardware audit failed')
    result.update(hardware_audit=audit,hardware_audit_required=False)
    save(a.output/'result.json',result)
    print(json.dumps(result,indent=2))


if __name__ == '__main__':
    main()
