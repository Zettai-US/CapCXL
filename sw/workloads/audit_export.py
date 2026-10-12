#!/usr/bin/env python3
"""Independently recompute every exported point estimate with exact fractions."""
import argparse
from fractions import Fraction
import hashlib
import json
import math
from pathlib import Path

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--input', type=Path, required=True)
a = p.parse_args()
root = a.input
report = json.loads((root/'summary.json').read_text())
raw = (root/'measurements.jsonl').read_bytes()
assert report['complete'] and hashlib.sha256(raw).hexdigest() == report['source_sha256']
rows = [json.loads(line) for line in raw.splitlines()]
assert len(rows) == report['samples']
reps = report['repetitions']
seen = set()
points = []


def median(values):
    values = sorted(values)
    size = len(values)
    return values[size//2] if size % 2 else (values[size//2-1]+values[size//2])/2


def same(actual, expected):
    assert math.isclose(actual, float(expected), rel_tol=1e-10, abs_tol=1e-9), (actual, expected)


def select(family, config, backend, mode):
    samples = [(i, r) for i, r in enumerate(rows) if r['family'] == family and
               r['backend'] == backend and r['app_check'] == mode and
               all(r[k] == v for k, v in config.items())]
    assert len(samples) == reps and sorted(r['rep'] for _, r in samples) == list(range(reps))
    return sorted(samples, key=lambda x: x[1]['rep'])


for item in report['overhead']:
    values = []
    for mode in (0, 1):
        samples = select(item['family'], item['config'], item['backend'], mode)
        for index, row in samples:
            assert index not in seen
            seen.add(index)
        values.append([Fraction(str(row['ns'])) for _, row in samples])
    ratios = [on/off for off, on in zip(*values)]
    estimate = 100*(median(ratios)-1)
    same(item['overhead_pct'], estimate)
    divisor = item['config'].get('operations', 1)
    same(item['off_ns_median'], median(values[0])/divisor)
    same(item['on_ns_median'], median(values[1])/divisor)
    for published, calculated in zip(item['paired_ratio'], ratios):
        same(published, calculated)
    assert float(100*(min(ratios)-1))-1e-9 <= item['ci95_low_pct'] <= item['ci95_high_pct'] <= float(100*(max(ratios)-1))+1e-9
    points.append({'family': item['family'], 'config': item['config'], 'backend': item['backend'],
                   'overhead_pct_recomputed': float(estimate)})
assert seen == set(range(len(rows)))
for item in report['memory_tier']:
    samples = {backend: [Fraction(str(row['ns'])) for _, row in select(
        item['family'], item['config'], backend, item['app_check'])] for backend in ('dax', 'dram')}
    same(item['dax_over_dram'], median(samples['dax'])/median(samples['dram']))
    assert float(min(samples['dax'])/max(samples['dram']))-1e-9 <= item['ci95_low'] <= item['ci95_high'] <= float(max(samples['dax'])/min(samples['dram']))+1e-9
assessment = dict(passed=True, method='Independent exact-fraction median/ratio recomputation from every raw sample',
    samples_checked=len(seen), overhead_estimates_checked=len(points),
    tier_estimates_checked=len(report['memory_tier']), source_sha256=report['source_sha256'],
    summary_sha256=hashlib.sha256((root/'summary.json').read_bytes()).hexdigest(),
    limits='Interval endpoints were bounded, not independently bootstrapped; rendered figures require separate visual review.',
    confidence='Share with caveats', points=points)
(root/'calculation-audit.json').write_text(json.dumps(assessment, indent=2)+'\n')
print(json.dumps({k: v for k, v in assessment.items() if k != 'points'}))
