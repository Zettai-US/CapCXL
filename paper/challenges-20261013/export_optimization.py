#!/usr/bin/env python3
"""Export challenge/evaluation numbers from the committed optimization evidence."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import statistics


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, default=Path(__file__).resolve().parent.parent)
    args = parser.parse_args()
    repo = args.repo.resolve()
    out = Path(__file__).resolve().parent
    used = {}

    def read(name, json_data=True):
        data = (repo / name).read_bytes()
        used[name] = hashlib.sha256(data).hexdigest()
        return json.loads(data) if json_data else data.decode()

    prefix = 'results/optimization-20261012/'
    old_prefix = 'results/qwen-20261012/'
    original = read(old_prefix + 'result.json')
    host = read(old_prefix + 'host.json')
    cpu = {row['field']: row['data'] for row in json.loads(host['cpu'])['lscpu']}
    assert cpu['Model name:'] == 'Intel(R) Xeon(R) 6710E'
    assert cpu['CPU(s):'] == '64' and cpu['L3 cache:'] == '96 MiB (1 instance)'
    optimized = read(prefix + 'qwen-bf16-stream/result.json')
    manifest = read(prefix + 'qwen-bf16-stream/inference/manifest.json')
    assert manifest['dax_storage'] == 'bf16-stream'
    assert manifest['threads'] == 4 and manifest['repeats'] == 3
    assert manifest['prompt_tokens'] == 128 and manifest['new_tokens'] == 32
    old_tokens = read(old_prefix + 'inference/measurements.json')[0]['token_ids']
    for base, result in ((old_prefix, original),
                         (prefix + 'qwen-bf16-stream/', optimized)):
        assert result['passed'] and result['weights_unchanged']
        hardware = read(base + 'hardware/result.json')
        assert hardware['passed'] and hardware['aer_unchanged'] and hardware['boot_unchanged']
        assert hardware['ceu']['sat_live'] == 1 and not hardware['ceu']['pointer_tags']
        measurements = read(base + 'inference/measurements.json')
        assert len(measurements) == 6
        for row in measurements:
            assert row['generated_tokens'] == len(row['step_seconds']) == 32
            assert row['token_ids'] == old_tokens
            assert math.isclose(row['decode_tokens_s'],
                                31 / sum(row['step_seconds'][1:]), rel_tol=1e-12)
            assert math.isclose(row['ttft_ms'], row['step_seconds'][0] * 1000,
                                rel_tol=1e-12)
        for tier in ('dram', 'dax'):
            for metric in ('decode_tokens_s', 'ttft_ms', 'total_seconds'):
                assert result['medians'][tier][metric] == statistics.median(
                    row[metric] for row in measurements if row['backend'] == tier)
        correctness = read(base + 'inference/correctness.json')
        assert len(correctness) == 3
        assert all(row['tokens_equal'] and row['first_logits_max_abs_error'] == 0
                   for row in correctness)
    assert original['unique_weight_bytes'] == 2 * optimized['unique_weight_bytes']
    scaling = read(prefix + 'read-scaling/result.json')
    assert scaling['passed'] and scaling['aer_unchanged'] and scaling['boot_unchanged']
    reads = [json.loads(line) for line in read(prefix + 'read-scaling/stdout', False).splitlines()]
    assert len(reads) == 24
    for row in reads:
        assert row['bytes'] == 512 * 2**20 and row['checksum'] == row['bytes'] // 8
        assert math.isclose(row['GB_s'], row['bytes'] / row['ns'], abs_tol=5.1e-10)
    medians = {(tier, n): statistics.median(row['GB_s'] for row in reads
                 if row['tier'] == tier and row['threads'] == n)
               for tier in ('dram', 'dax') for n in (1, 2, 4, 8)}
    streams = {}
    rtl_sources = None
    for depth in (1, 2, 16, 32):
        report = read(prefix + f'rtl/depth{depth}/backend.json')
        assert report['passed'] and report['read_depth'] == depth
        assert report['native_memory'] and report['read_window_test'] and not report['ceu_ablation']
        normalized = {'rtl/' + k.split('/rtl/', 1)[1]: v
                      for k, v in report['source_sha256'].items() if '/rtl/' in k}
        if rtl_sources is None:
            rtl_sources = normalized
        assert normalized == rtl_sources
        records = [{k: int(v) for k, v in re.findall(r'(\w+)=(\d+)', line)}
                   for line in report['evidence'] if line.startswith('MC_READ_WINDOW_RESULT:')]
        streams[depth] = sorted((r for r in records if r['count'] == 512 and r['stress'] == 0),
                                key=lambda r: r['channel'])
        assert [r['channel'] for r in streams[depth]] == [0, 1]
    formal = read(prefix + 'rtl/formal-default.json')
    assert formal['passed'] and formal['read_depth'] == 1
    assert all(row['expectation_met'] for row in formal['experiments'])
    before = original['medians']['dax']
    after = optimized['medians']['dax']
    macros = {
        'ReadOneCXL': f"{medians['dax', 1]:.3f}",
        'ReadEightCXL': f"{medians['dax', 8]:.3f}",
        'ReadOneDRAM': f"{medians['dram', 1]:.3f}",
        'ReadEightDRAM': f"{medians['dram', 8]:.3f}",
        'QwenBeforeRate': f"{before['decode_tokens_s']:.3f}",
        'QwenAfterRate': f"{after['decode_tokens_s']:.3f}",
        'QwenBeforeTTFT': f"{before['ttft_ms'] / 1000:.2f}",
        'QwenAfterTTFT': f"{after['ttft_ms'] / 1000:.2f}",
        'QwenBeforeLoop': f"{before['total_seconds']:.2f}",
        'QwenAfterLoop': f"{after['total_seconds']:.2f}",
        'QwenSpeedup': f"{after['decode_tokens_s'] / before['decode_tokens_s']:.2f}",
        'QwenDRAMSlowdown': f"{optimized['decode_slowdown']:.2f}",
        'WindowBeforeCycles': '/'.join(f"{r['cycles']:,}" for r in streams[1]),
        'WindowAfterCycles': '/'.join(f"{r['cycles']:,}" for r in streams[16]),
    }
    (out / 'optimization-results.tex').write_text(
        '% Generated by export_optimization.py; host and simulation scopes remain separate.\n' +
        ''.join('\\newcommand{\\' + k + '}{' + v + '}\n' for k, v in macros.items()))
    evidence = dict(source_reports_sha256=used, exported_macros=macros,
                    host_configuration=manifest, read_window_rtl_sha256=rtl_sources,
                    host_cpu=cpu['Model name:'], host_cpu_cores=64, host_llc_mib=96,
                    formal_scope=formal['scope'],
                    host_status='DEPLOYED_IMAGE_DIAGNOSTIC; original FP32 and optimized BF16 storage',
                    window_status='FUNCTIONAL_SIMULATION_ONLY; no board fit/STA/CDC or deployment',
                    isolated_ceu_overhead_measured=False, native_pointer_capability_claim=False)
    (out / 'optimization-evidence.json').write_text(json.dumps(evidence, indent=2) + '\n')
    print('Validated raw host timings, output checks, and matched read-window RTL sources.')


if __name__ == '__main__':
    main()
