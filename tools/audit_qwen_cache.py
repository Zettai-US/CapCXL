#!/usr/bin/env python3
"""Recompute the bounded-cache experiment from published raw evidence, offline."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics as st

ROOT = Path(__file__).resolve().parents[1]


def audit(directory):
    used = {}
    def read(path):
        path = Path(path)
        raw = path.read_bytes()
        used[str(path.relative_to(ROOT))] = hashlib.sha256(raw).hexdigest()
        return json.loads(raw)
    def same(a, b):
        assert math.isclose(a, b, rel_tol=1e-10, abs_tol=1e-8), (a, b)

    baseline = read(ROOT/'results/qwen-20261012/result.json')
    old_samples = read(ROOT/'results/qwen-20261012/inference/measurements.json')
    old_correct = read(ROOT/'results/qwen-20261012/inference/correctness.json')
    baseline_rate = baseline['medians']['dax']['decode_tokens_s']
    same(baseline_rate, st.median(s['decode_tokens_s'] for s in old_samples if s['backend']=='dax'))
    source_hash = hashlib.sha256((directory/'sources/run_qwen_capcxl.py').read_bytes()).hexdigest()
    records, all_samples, boots = [], [], set()
    for budget in (0, 384, 640, 768, 832):
        prefix = directory/f'cache{budget}-r3'
        result = read(prefix/'result.json')
        guard = read(prefix/'hardware/result.json')
        before = read(prefix/'hardware/before.json')
        manifest = read(prefix/'inference/manifest.json')
        plan = read(prefix/'inference/cache-plan.json')
        placement = read(prefix/'inference/placement.json')
        trace = read(prefix/'inference/operator-placement.json')['dax_operand_calls']
        correct = read(prefix/'inference/correctness.json')
        samples = read(prefix/'inference/measurements.json')
        assert result['passed'] and not result['hardware_audit_required']
        assert result['all_tokens_equal'] and result['all_first_logits_exact'] and result['weights_unchanged']
        assert guard['passed'] and guard['aer_unchanged'] and guard['boot_unchanged']
        assert guard['ceu']['state']=='ready' and guard['ceu']['sat_live']==1
        assert guard['ceu']['pointer_tags'] is False
        boots.add(before['boot'])
        assert len(before['aer'])==195
        assert before['image']['rbf_sha256']=='6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668'
        assert before['image']['flash_sha256_verified'] and before['image']['current_image_verified']
        assert manifest['runner_sha256']==source_hash
        assert manifest['cache_budget_bytes']==budget*2**20 and manifest['dax_storage']=='bf16-stream'
        assert manifest['threads']==4 and manifest['cpus']==[2,3,4,5] and manifest['repeats']==3
        assert manifest['prompt_tokens']==128 and manifest['new_tokens']==32
        assert manifest['kernel']=='7.0.0-38-generic' and manifest['batch_size']==1
        assert manifest['dtype']=='float32' and manifest['cuda_visible_devices']==''
        assert placement['every_tensor_copy_equal'] and placement['unique_weight_bytes']==1192099840
        assert len(placement['tensors'])==310
        base, length = placement['base'], placement['mapped_bytes']
        for tensor in placement['tensors'].values():
            assert tensor['dax_address']==base+tensor['offset']
            assert 0 <= tensor['offset'] < tensor['offset']+tensor['bytes'] <= length
        matrices = {n:t['bytes'] for n,t in placement['tensors'].items() if len(t['shape'])==2}
        expected, remaining = {}, budget*2**20
        for name, amount in sorted(matrices.items(), key=lambda row:(-row[1],row[0])):
            if amount <= remaining:
                expected[name]=amount; remaining-=amount
        assert expected==plan['weights']
        selected = sum(expected.values())
        assert selected==plan['selected_bytes']==result['weight_cache_selected_bytes']
        assert selected<=budget*2**20 and len(matrices)==197
        assert trace.get('aten.clone.default',0)==len(expected)
        assert trace['aten._to_copy.default']+len(expected)==197
        assert trace['aten.embedding.default']==1
        assert len(correct)==3 and len(samples)==6
        for case, old in zip(correct,old_correct):
            assert case['name']==old['name'] and case['tokens_equal']
            assert case['first_logits_max_abs_error']==0
            assert case['answers']['dax']['token_ids']==case['answers']['dram']['token_ids']==old['answers']['dax']['token_ids']
        assert {(s['backend'],s['repeat']) for s in samples}=={(b,r) for b in ('dram','dax') for r in range(3)}
        for sample in samples:
            assert sample['input_tokens']==128 and sample['generated_tokens']==32
            assert sample['token_ids']==old_samples[0]['token_ids']
            same(sample['decode_tokens_s'],31/sum(sample['step_seconds'][1:]))
            same(sample['ttft_ms'],1000*sample['step_seconds'][0])
            cache = sample['weight_cache']
            if sample['backend']=='dax':
                assert cache['resident_bytes']==selected
                assert cache['loads']==len(expected) and cache['hits']==31*len(expected)
                assert cache['logical_dax_linear_bytes']==sum(matrices.values())+31*(sum(matrices.values())-selected)
            else:
                assert all(cache[k]==0 for k in ('resident_bytes','loads','hits','logical_dax_linear_bytes'))
            all_samples.append(dict(sample,budget_mib=budget,source=str(prefix.relative_to(ROOT))))
        medians = {b:{k:st.median(s[k] for s in samples if s['backend']==b)
                     for k in ('decode_tokens_s','ttft_ms','total_seconds')} for b in ('dram','dax')}
        for b in medians:
            for k in medians[b]: same(medians[b][k],result['medians'][b][k])
        records.append(dict(budget_mib=budget,selected_mib=selected/2**20,
            selected_fraction=selected/placement['unique_weight_bytes'],matrices_cached=len(expected),
            logical_dax_linear_bytes_per_decode=sum(matrices.values())-selected,
            medians=medians,speedup_over_original_fp32=medians['dax']['decode_tokens_s']/baseline_rate,
            loop_speedup_over_original_fp32=baseline['medians']['dax']['total_seconds']/medians['dax']['total_seconds']))
    assert boots=={'aee60d96-9e1a-4ecf-8215-a755e0c00ef7'}
    winner = records[-1]  # Follow-up 832 MiB configuration; never select a best repeat.
    report = dict(passed=True,baseline_tokens_s=baseline_rate,target_tokens_s=4*baseline_rate,
        achieved_4x=winner['speedup_over_original_fp32']>=4,
        all_three_observations_above_target=min(s['decode_tokens_s'] for s in all_samples if s['budget_mib']==832 and s['backend']=='dax')>=4*baseline_rate,
        selected_budget_mib=832,source_runner_sha256=source_hash,configurations=records,
        samples=all_samples,source_sha256=used,
        limitations=['Three paired repeats per budget; budgets are consecutive, not randomized',
          'Shared host with variable frequency; no inferential interval',
          'Hybrid placement: extra DRAM cache avoids device reads and is not hardware acceleration',
          'Cold weight-cache fills are in first-token time; cache cleanup before generation is excluded',
          'Logical source bytes are not measured PCIe traffic',
          'Full FP32 DRAM reference retained for validation; no total host-memory-saving claim',
          'No isolated hardware CEU overhead or deployed read-window measurement'])
    (directory/'independent-audit.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ('passed','achieved_4x','target_tokens_s','configurations')},indent=2))
    return report


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--results',type=Path,default=ROOT/'results/optimization-20261013')
    audit(p.parse_args().results.resolve())
