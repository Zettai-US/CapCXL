#!/usr/bin/env python3
"""Recompute matched permission-cache results from guarded Tigon logs."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import statistics as st

ROOT = Path(__file__).resolve().parents[1]


def audit(directory):
    sources = {}
    def read(path):
        data = path.read_bytes()
        sources[str(path.relative_to(ROOT))] = hashlib.sha256(data).hexdigest()
        return json.loads(data)
    cohorts, summaries = {}, []
    correctness_manifest=read(directory/'correctness-source-manifest.json')
    correctness_count=0
    for cohort in ('linear', 'set8', 'set8-large'):
        base = directory/cohort
        manifest = read(base/'matrix/manifest.json')
        jobs=42 if cohort=='set8-large' else 112
        assert read(base/'matrix/DONE.json') == dict(passed=True,jobs=jobs,samples=jobs)
        rows = read(base/'matrix/measurements.json')
        assert len(rows) == jobs and manifest['repeats'] == 7
        assert manifest['kernel'] == '7.0.0-38-generic'
        assert manifest['boot'] == 'aee60d96-9e1a-4ecf-8215-a755e0c00ef7'
        for name, digest in manifest['sha256'].items():
            if Path(name).name in ('tigon_cxlalloc.cpp','run_permission_cache.py','run_guarded.py','capcxl_kernel_log.py'):
                assert hashlib.sha256((base/'sources'/Path(name).name).read_bytes()).hexdigest() == digest
        if cohort in correctness_manifest:
            for name,digest in correctness_manifest[cohort].items():
                if Path(name).suffix=='.cpp':
                    assert hashlib.sha256((base/'sources'/Path(name).name).read_bytes()).hexdigest()==digest
            capacities=(0,4,64) if cohort=='linear' else (0,4,64,16384,65536)
            for tier in ('dram','dax'):
                for entries in capacities:
                    dest=base/'tests'/f'{"test2-" if cohort=="linear" else ""}{tier}-{entries}'
                    guard,before=read(dest/'result.json'),read(dest/'before.json')
                    assert guard['passed'] and guard['aer_unchanged'] and guard['boot_unchanged']
                    assert before['executable_sha256']==next(v for k,v in correctness_manifest[cohort].items() if k.endswith('/permission-test'))
                    assert before['boot']==manifest['boot'] and guard['ceu']['state']=='ready'
                    assert 'TIGON_PERMISSION_CACHE_PASS' in (dest/'stdout').read_text()
                    log=(dest/'stderr').read_text()
                    stats=json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})',log)[-1])
                    assert stats['permission_cache_entries']==entries and not stats['permission_cache_process_local']
                    correctness_count+=1
        expected = {x['name']:x for x in manifest['cases']}
        assert set(expected) == {x['name'] for x in rows}
        groups = defaultdict(dict)
        for row in rows:
            dest = base/'matrix'/row['name']
            assert read(dest/'row.json') == row
            assert all(row[k] == v for k,v in expected[row['name']].items())
            guard, before = read(dest/'result.json'), read(dest/'before.json')
            assert guard['passed'] and guard['exit_code'] == 0 and guard['aer_unchanged'] and guard['boot_unchanged']
            assert before['boot'] == manifest['boot'] and len(before['aer']) == 195
            assert before['executable_sha256'] == next(v for k,v in manifest['sha256'].items() if k.endswith('/build/bench_ycsb'))
            assert before['image']['rbf_sha256'] == '6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668'
            assert before['image']['current_image_verified'] and before['image']['flash_sha256_verified']
            assert guard['ceu']['state'] == 'ready' and guard['ceu']['sat_live'] == 1 and not guard['ceu']['pointer_tags']
            log = (dest/'stderr').read_text()
            sources[str((dest/'stderr').relative_to(ROOT))] = hashlib.sha256((dest/'stderr').read_bytes()).hexdigest()
            assert 'CAPCXL_YCSB_CONTENT_PASS' in log
            stats = json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})',log)[-1])
            throughput = float(re.findall(r'average commit: ([0-9.e+]+)',log)[-1])
            assert throughput == row['throughput'] > 0
            assert row['ns_per_commit'] == 1e9/throughput and stats == row['stats']
            assert stats['app_check'] == row['app_check'] and stats['permission_cache_entries'] == row['entries']
            checks = stats['permission_cache_hits']+stats['permission_cache_misses']
            assert checks == (stats['scc_reads']+stats['scc_writes'] if row['app_check'] else 0)
            if row['entries']: assert stats['permission_cache_hits'] > 0 and stats['permission_cache_process_local']
            if cohort.startswith('set8'):
                assert stats['permission_cache_ways'] == (min(8,row['entries']) if row['entries'] else 0)
                assert stats['permission_cache_bytes_per_thread'] == row['entries']*32+(row['entries']//8 if row['entries'] else 0)
                assert stats['permission_policy_version'] == stats['objects']+1 # No steady-state allocator churn in these runs.
            groups[row['backend'],row['keys'],row['workers'],row['mode']][row['rep']] = row
        for (tier,keys,workers,mode), reps in sorted(groups.items()):
            assert set(reps) == set(range(7))
            off = groups[tier,keys,workers,'off']; uncached = groups[tier,keys,workers,'uncached']
            overhead = [100*(off[r]['throughput']/reps[r]['throughput']-1) for r in range(7)]
            speedup = [reps[r]['throughput']/uncached[r]['throughput'] for r in range(7)]
            hit_rates = [reps[r]['stats']['permission_cache_hits']/max(1,reps[r]['stats']['permission_cache_hits']+reps[r]['stats']['permission_cache_misses']) for r in range(7)]
            summaries.append(dict(cohort=cohort,backend=tier,keys=keys,workers=workers,mode=mode,
                entries=reps[0]['entries'],throughput_median=st.median(x['throughput'] for x in reps.values()),
                overhead_pct=st.median(overhead),paired_overhead_pct=overhead,
                speedup_vs_uncached=st.median(speedup),paired_speedup=speedup,
                hit_rate=st.median(hit_rates),hit_rates=hit_rates))
        cohorts[cohort] = dict(jobs=len(rows),samples=len(rows))
    negative=read(directory/'set8/negative/validation.json')
    assert negative['passed'] and len(negative['cases'])==3
    for case in negative['cases']:
        assert case['passed'] and case['negative_control'] and case['backend']=='dram'
        dest=directory/'set8/negative'/case['name']
        assert hashlib.sha256((dest/'tigon_cxlalloc.cpp').read_bytes()).hexdigest()==case['source_sha256']
        result=read(dest/'dram-16384/result.json')
        assert not result['passed'] and result['exit_code']!=0 and result['aer_unchanged'] and result['boot_unchanged']
        assert 'PERMISSION_ORACLE_FAILED line=' in (dest/'dram-16384/stderr').read_text()
    hardening=read(directory/'fork-hardening/evidence/validation.json')
    assert hardening['passed'] and len(hardening['cases'])==14
    assert sum(not c['negative_control'] for c in hardening['cases'])==10
    assert sum(c['negative_control'] for c in hardening['cases'])==4
    for name,digest in hardening['input_sha256'].items():
        if Path(name).suffix=='.cpp':
            assert hashlib.sha256((directory/'fork-hardening/sources'/Path(name).name).read_bytes()).hexdigest()==digest
    for case in hardening['cases']:
        base=directory/'fork-hardening/evidence'/case['name']
        dest=base/f"{case['backend']}-{case['entries']}"
        guard,before=read(dest/'result.json'),read(dest/'before.json')
        assert case['passed'] and guard['aer_unchanged'] and guard['boot_unchanged']
        assert before['executable_sha256']==case['executable_sha256']
        assert hashlib.sha256((base/'tigon_cxlalloc.cpp').read_bytes()).hexdigest()==case['source_sha256']
        if case['negative_control']:
            assert not guard['passed'] and 'PERMISSION_ORACLE_FAILED line=' in (dest/'stderr').read_text()
        else:
            assert guard['passed'] and 'early-parent fork fallback' in (dest/'stdout').read_text()
    report = dict(passed=True,cohorts=cohorts,positive_allocator_tests=correctness_count,
        detected_software_mutations=3,current_allocator_tests=10,current_detected_mutations=4,
        summaries=summaries,source_sha256=sources,
        limitations=['Separate cohorts, never pair linear and set-associative timings',
          'Seven repeats on a shared host without fixed CPU frequency',
          'Hit counters cover initialization and warmup as well as measurement',
          'The larger-capacity follow-up has its own contemporaneous off/uncached controls',
          'Performance uses frozen sources before the atfork prepare-handler hardening; these timed workloads never fork',
          'Only single-process Tigon adapter; no arVM cache, physical multihost or hostile-process claim',
          'No steady-state allocation churn; update-rate performance remains unmeasured',
          'Hardware SAT and CEU enabled and unchanged in every application arm'])
    (directory/'independent-audit.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(dict(passed=True,cohorts=cohorts,summaries=[x for x in summaries if x['mode'].startswith('cache')]),indent=2))
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--results',type=Path,default=ROOT/'results/permission-cache-20261013')
    audit(p.parse_args().results.resolve())
