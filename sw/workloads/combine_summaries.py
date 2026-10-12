#!/usr/bin/env python3
"""Join disjoint, independently audited configurations from one hardware boot."""
import argparse
import csv
import hashlib
import json
from pathlib import Path

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--summaries', type=Path, nargs='+', required=True)
p.add_argument('--measurements', type=Path, nargs='+', required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
assert len(a.summaries) == len(a.measurements) >= 2
reports = [json.loads(path.read_text()) for path in a.summaries]
assert all(r['complete'] for r in reports)
raw_inputs = [path.read_bytes() for path in a.measurements]
for report, raw in zip(reports, raw_inputs):
    assert hashlib.sha256(raw).hexdigest() == report['source_sha256'], 'Raw evidence does not match audited summary'
    assert raw.endswith(b'\n'), 'Each input must end with a complete JSONL record'
    assert len(raw.splitlines()) == report['samples']
    configurations = {(row['family'], json.dumps(row['config'], sort_keys=True))
                      for row in report['overhead']}
    assert len(configurations) == report['configurations']
    assert len(report['overhead']) == len(report['memory_tier']) == 2*len(configurations)
for key in ('boot', 'image_rbf_sha256', 'repetitions', 'intervals', 'hardware_ceu_comparison'):
    assert len({r[key] for r in reports}) == 1, key
result = dict(reports[0])
result.pop('runtime_sha256', None)
result['source_reports'] = [dict(path=str(path), sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                               measurements=str(measurements), source_sha256=r['source_sha256'],
                               utc_start=r['utc_start'], runtime_sha256=r['runtime_sha256'])
                            for path, measurements, r in zip(a.summaries, a.measurements, reports)]
for name, dimension in [('overhead', 'backend'), ('memory_tier', 'app_check')]:
    rows = [row for r in reports for row in r[name]]
    keys = [(row['family'], json.dumps(row['config'], sort_keys=True), row[dimension]) for row in rows]
    assert len(keys) == len(set(keys)), 'Overlapping configurations cannot be silently pooled'
    result[name] = rows
for key in ('cases', 'samples', 'configurations'): result[key] = sum(r[key] for r in reports)
raw = b''.join(raw_inputs)
assert len(raw.splitlines()) == result['samples']
result['source_sha256'] = hashlib.sha256(raw).hexdigest()
a.output.mkdir(parents=True, exist_ok=False)
(a.output/'measurements.jsonl').write_bytes(raw)
(a.output/'summary.json').write_text(json.dumps(result, indent=2)+'\n')
for name, key in [('capability-overhead', 'overhead'), ('memory-tier', 'memory_tier')]:
    rows = [{**row, 'config': json.dumps(row['config'], sort_keys=True)} for row in result[key]]
    for row in rows: row.pop('paired_ratio', None)
    with (a.output/(name+'.csv')).open('w') as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0])); writer.writeheader(); writer.writerows(rows)
print(json.dumps({k: result[k] for k in ('complete', 'cases', 'samples', 'configurations')}))
