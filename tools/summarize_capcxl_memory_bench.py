#!/usr/bin/env python3
"""Summarize complete memory-kernel runs without inferring device identity."""
import argparse
import hashlib
import json
from pathlib import Path
import statistics


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--results', type=Path, required=True)
    parser.add_argument('--journal', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    rows = [json.loads(s) for s in args.results.read_text().splitlines() if s.strip()]
    journal = [json.loads(s) for s in args.journal.read_text().splitlines() if s.strip()]
    header, samples = rows[0], rows[1:]
    assert header['memory_kind'] in ('ordinary_dram', 'devdax')
    repeats, size = header['repeats'], header['bytes']
    assert 3 <= repeats <= 31 and 4096 <= size <= 2**32 and size % 64 == 0
    assert len(samples) == 3 * repeats and journal[-1]['event'] == 'BENCHMARK_PASS'
    assert all(j['bytes'] == size for j in journal)
    expected = {'cold_scalar_read': 'COLD_SCALAR_READ_PASS',
                'cached_store_and_writeback': 'CACHED_STORE_WRITEBACK_PASS',
                'cold_dependent_loads_with_bounds_check': 'COLD_DEPENDENT_LOADS_PASS'}
    assert {s['kernel'] for s in samples} == set(expected)
    metrics = {}
    for kernel, marker in expected.items():
        group = sorted((s for s in samples if s['kernel'] == kernel), key=lambda s: s['iteration'])
        assert [s['iteration'] for s in group] == list(range(repeats))
        assert sorted(j['iteration'] for j in journal if j['event'] == marker) == list(range(repeats))
        sparse = kernel == 'cold_dependent_loads_with_bounds_check'
        values = []
        for row in group:
            assert row['working_set_bytes'] == size and row['elapsed_ns'] > 0
            assert row['accesses'] == (size // 64 if sparse else 0)
            metric = 'mean_ns_per_dependent_load' if sparse else 'useful_GB_s'
            value = row['elapsed_ns'] / row['accesses'] if sparse else size / row['elapsed_ns']
            assert abs(row[metric] - value) <= .00000051
            values.append(value)
        metrics[kernel] = {'metric': metric, 'runs': repeats, 'per_run': values,
                           'median_across_runs': statistics.median(values),
                           'minimum_across_runs': min(values), 'maximum_across_runs': max(values)}
    report = {'passed': True, 'configuration': header, 'measurements': metrics,
              'input_sha256': {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                               for p in (args.results, args.journal)},
              'scope': 'Single-thread software kernels; initialization and journal fsync excluded from timed regions. '
                       'Write timing includes writeback; dependent-load timing includes bounds checks. '
                       'Run-mean latency is not a per-access tail-latency distribution.',
              'capcxl_identity_verified_by_this_tool': False,
              'native_capcxl_hardware_result': 'NOT_ESTABLISHED_BY_THIS_TOOL'}
    args.output.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'memory_kind': header['memory_kind'], 'passed': True,
                      'working_set_bytes': size, 'runs_per_kernel': repeats,
                      'metrics': {k: {'metric': v['metric'], 'median': v['median_across_runs']}
                                  for k, v in metrics.items()}}, indent=2))


if __name__ == '__main__':
    main()
