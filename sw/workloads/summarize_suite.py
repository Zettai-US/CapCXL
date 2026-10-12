#!/usr/bin/env python3
"""Audit complete paired samples and report application overhead separately from tiers."""
import argparse
import collections
import csv
import datetime
import hashlib
import json
import math
import random
import re
import statistics as st
from pathlib import Path

DIMENSIONS = {
    'libpgas': ('operation', 'bytes', 'operations'),
    'splash-gapbs': ('algorithm', 'nodes', 'edges', 'threads'),
    'splash-memcached-pgas': ('keys', 'value_bytes', 'read_pct', 'operations'),
    'damer-arvm': ('workload', 'workers', 'capacity', 'operations'),
    'tigon-ycsb': ('keys', 'read_pct', 'workers'),
}


def interval(samples):
    samples = sorted(samples)
    return samples[int(.025*len(samples))], samples[int(.975*len(samples))]


def seed_for(key):
    return int(hashlib.sha256(repr(key).encode()).hexdigest()[:16], 16)


def summarize(root, output):
    manifest = json.loads((root/'manifest.json').read_text())
    done = json.loads((root/'DONE.json').read_text())
    runtime = json.loads((root/'runtime-sha256.json').read_text())
    environment = json.loads((root/'environment.json').read_text()) if (root/'environment.json').exists() else {}
    rows = [json.loads(line) for line in (root/'measurements.jsonl').read_text().splitlines()]
    reps = manifest['reps']
    assert done['passed'] and not manifest['hardware_switch'] and not manifest['reboot']
    assert len(rows) == done['measurements'] and len(manifest['cases']) == done['cases']
    assert 5 <= reps <= 15
    by_case = collections.defaultdict(list)
    groups = collections.defaultdict(dict)
    for row in rows:
        assert row['verified'] and math.isfinite(row['ns']) and row['ns'] > 0
        assert row['app_check'] in (0, 1) and row['backend'] in ('dax', 'dram')
        family = row['family']
        dims = tuple((k, row[k]) for k in DIMENSIONS[family])
        key = (family, dims, row['backend'])
        pair_key = (row['rep'], row['app_check'])
        assert pair_key not in groups[key], ('duplicate measurement', key, pair_key)
        groups[key][pair_key] = row
        by_case[row['case']].append(row)
        if family == 'tigon-ycsb':
            assert row['request_reads'] + row['request_writes'] > 0
            assert math.isclose(row['ns']*row['throughput'], 1e9, rel_tol=1e-12)

    boots, images, guard_rows = set(), set(), []
    assert set(by_case) == {case['name'] for case in manifest['cases']}
    for case in manifest['cases']:
        path = root/case['name']
        before = json.loads((path/'before.json').read_text())
        after = json.loads((path/'result.json').read_text())
        assert after['passed'] and after['exit_code'] == 0
        assert after['aer_unchanged'] and after['boot_unchanged']
        assert before['ceu']['state'] == after['ceu']['state'] == 'ready'
        assert before['ceu']['sat_live'] == after['ceu']['sat_live'] == 1
        assert before['ceu']['pointer_tags'] is False
        assert before['command'][3:] == case['cmd']
        assert before['backend'] == case['backend']
        executable = case['cmd'][0]
        if executable in manifest['binary_sha256']:
            assert before['executable_sha256'] == manifest['binary_sha256'][executable]
        accepted = json.loads((path/'rows.json').read_text())
        assert accepted == by_case[case['name']]
        assert len(accepted) == (1 if case['family'] == 'tigon' else 2*reps)
        assert all(row['backend'] == case['backend'] for row in accepted)
        window = {}
        if case['family'] == 'tigon':
            stderr = (path/'stderr').read_text()
            assert 'CAPCXL_YCSB_CONTENT_PASS' in stderr
            stats = json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})', stderr)[-1])
            assert stats['app_check'] == case['app_check'] == accepted[0]['app_check']
            for field in ('request_reads', 'request_writes', 'scc_reads', 'scc_writes'):
                assert stats[field] == accepted[0][field]
            bins = re.findall(r'^I(\d{8} \d{2}:\d{2}:\d{2}\.\d+) +\d+ Coordinator\.h:\d+\] commit: (\d+) ', stderr, re.M)
            assert len(bins) == 7, 'Tigon did not report all seven nominal sampling bins'
            commits = sum(int(count) for _, count in bins[2:])
            assert math.isclose(accepted[0]['throughput'], commits/5, rel_tol=5e-6)
            timestamps = [datetime.datetime.strptime(stamp, '%Y%m%d %H:%M:%S.%f') for stamp, _ in bins]
            elapsed = (timestamps[-1]-timestamps[1]).total_seconds()
            assert elapsed > 0
            window = dict(tigon_nominal_sample_seconds=5, tigon_sampled_commits=commits,
                          tigon_log_timestamp_span_seconds=elapsed)
        boots.add(before['boot'])
        images.add(before['image']['rbf_sha256'])
        guard_rows.append(dict(case=case['name'], passed=True, boot=before['boot'],
                               aer_files=len(before['aer']), seconds=after['seconds'],
                               executable_sha256=before['executable_sha256'], **window))
    assert len(boots) == len(images) == 1

    overhead = []
    for key, measurements in sorted(groups.items()):
        family, dims, backend = key
        assert set(measurements) == {(rep, mode) for rep in range(reps) for mode in (0, 1)}
        off = [measurements[(rep, 0)]['ns'] for rep in range(reps)]
        on = [measurements[(rep, 1)]['ns'] for rep in range(reps)]
        if family != 'tigon-ycsb':
            for rep in range(reps):
                assert measurements[(rep, 0)]['checksum'] == measurements[(rep, 1)]['checksum']
        ratios = [y/x for x, y in zip(off, on)]
        rng = random.Random(seed_for(key))
        lo, hi = interval([st.median(rng.choices(ratios, k=reps)) for _ in range(10000)])
        divisor = dict(dims).get('operations', 1)
        overhead.append(dict(family=family, config=dict(dims), backend=backend, pairs=reps,
            off_ns_median=st.median(off)/divisor, on_ns_median=st.median(on)/divisor,
            metric='ns/algorithm' if family == 'splash-gapbs' else 'ns/operation',
            overhead_pct=100*(st.median(ratios)-1),
            ci95_low_pct=100*(lo-1), ci95_high_pct=100*(hi-1),
            paired_ratio=ratios))

    tiers = []
    configs = sorted({(family, dims) for family, dims, backend in groups})
    for family, dims in configs:
        for mode in (0, 1):
            dax = [groups[(family, dims, 'dax')][(rep, mode)]['ns'] for rep in range(reps)]
            dram = [groups[(family, dims, 'dram')][(rep, mode)]['ns'] for rep in range(reps)]
            rng = random.Random(seed_for((family, dims, mode)))
            lo, hi = interval([st.median(rng.choices(dax, k=reps))/st.median(rng.choices(dram, k=reps))
                               for _ in range(10000)])
            tiers.append(dict(family=family, config=dict(dims), app_check=mode,
                dax_over_dram=st.median(dax)/st.median(dram), ci95_low=lo, ci95_high=hi))

    output.mkdir(parents=True, exist_ok=False)
    report = dict(complete=True, cases=len(guard_rows), samples=len(rows), configurations=len(configs),
        utc_start=environment.get('utc_start', 'unknown'), environment=environment,
        repetitions=reps, boot=next(iter(boots)), image_rbf_sha256=next(iter(images)),
        hardware_ceu_comparison='NOT MEASURED: production CEU enabled throughout; no reboot/image switch',
        confidence='Share with caveats: small repeated laboratory samples, no fixed CPU frequency',
        intervals='95% percentile bootstrap, 10000 draws; paired median ratios for overhead, independent median resampling for tiers; exploratory, no multiple-comparison correction',
        source_sha256=hashlib.sha256((root/'measurements.jsonl').read_bytes()).hexdigest(),
        runtime_sha256=runtime, overhead=overhead, memory_tier=tiers)
    (output/'summary.json').write_text(json.dumps(report, indent=2)+'\n')
    (output/'hardware-audit.json').write_text(json.dumps(guard_rows, indent=2)+'\n')
    for name, data in [('capability-overhead', overhead), ('memory-tier', tiers)]:
        flat = [{**row, 'config': json.dumps(row['config'], sort_keys=True)} for row in data]
        for row in flat: row.pop('paired_ratio', None)
        with (output/(name+'.csv')).open('w') as stream:
            writer = csv.DictWriter(stream, fieldnames=list(flat[0]))
            writer.writeheader(); writer.writerows(flat)
    print(json.dumps({key: report[key] for key in ('complete', 'cases', 'samples', 'configurations', 'confidence')}))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    summarize(args.input, args.output)
