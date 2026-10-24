#!/usr/bin/env python3
"""Audit the isolated compact-record / GAPBS cohort and recompute paired results."""
import argparse
import csv
import gzip
import hashlib
import itertools
import json
import re
import statistics as st
import tarfile
from pathlib import Path
from capcxl_kernel_log import kernel_log_delta
from audit_capcxl_shared_malloc import archived_constants

ROOT = Path(__file__).resolve().parents[1]
VARIANTS = ['baseline104', 'compact32', 'snapshot32', 'index-cache32']
MODES = ['dram-off', 'dram-on', 'cxl-off', 'cxl-on']
GRAPH_MODES = dict(zip(VARIANTS, ['baseline', 'baseline', 'snapshot', 'index-cache']))
ERROR = re.compile(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', re.I)
sha = lambda data: hashlib.sha256(data).hexdigest()

def read_json(path):
    return json.loads(path.read_text())

def tagged(text, prefix):
    return [json.loads(s.removeprefix(prefix)) for s in text.splitlines() if s.startswith(prefix)]

def summary(values):
    return dict(samples=values, median=st.median(values), min=min(values), max=max(values))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--evidence', type=Path, default=ROOT/'results/allocator-gapbs-20261024')
    p.add_argument('--output', type=Path, default=ROOT/'papereval/allocator-gapbs')
    p.add_argument('--preflight-only', action='store_true', help='Validate completed controls; no formal performance claim')
    a = p.parse_args(); src = a.evidence.resolve(); out = a.output.resolve()
    load = lambda name: read_json(src/name)
    if not a.preflight_only:
        listed = {}
        for line in (src/'SHA256SUMS').read_text().splitlines():
            h, name = line.split('  ', 1)
            assert name not in listed and (src/name).resolve().is_relative_to(src)
            assert sha((src/name).read_bytes()) == h, name
            listed[name] = h
        assert set(listed) == {str(f.relative_to(src)) for f in src.rglob('*') if f.is_file() and f.name != 'SHA256SUMS'}
    definitions = archived_constants(src/'source-used/tools/check_capcxl_shared_malloc.py')
    sources, mutations = definitions['SOURCES'], definitions['MUTATIONS']
    baseline = load('kvm-positive/source-sha256.json')['baseline']
    assert set(baseline) == set(sources)
    for cohort, mutation in [('kvm-positive', None), ('native-off', None), ('native-required', None)] + [
            ('kvm-ignore-local-tag','ignore-local-tag'), ('kvm-omit-destroy-r2','omit-destroy'), ('kvm-omit-zero-r2','omit-zero')]:
        manifest = load(cohort+'/source-sha256.json')
        assert manifest['baseline'] == baseline and set(manifest['tested']) == set(sources)
        for name in sources:
            data = (src/cohort/'source'/name).read_bytes()
            assert sha(data) == manifest['tested'][name]
            original = (src/'kvm-positive/source'/name).read_bytes()
            assert sha(original) == baseline[name]
            if mutation and name == sources[0]:
                old, new, _ = mutations[mutation]
                assert original.count(old.encode()) == 1
                original = original.replace(old.encode(), new.encode())
            assert data == original
        result = load(cohort+'/result.json'); assert result['passed']
        if mutation:
            text = (src/cohort/'console.log').read_text()
            assert not result['native_cxl_hardware'] and result['mutation'] == mutation
            assert result['oracle'] == mutations[mutation][2]
            assert 'SHARED_MALLOC_FAIL ' in text and result['oracle'] in text
            assert not tagged(text, 'SHARED_MALLOC_RESULT ')
        else:
            rows = result.get('runs', [result.get('test')])
            native = cohort.startswith('native'); lam = cohort != 'native-off'
            assert len(rows) == (3 if native else 1)
            for i, row in enumerate(rows):
                log = src/cohort/(('native-%02d.log'%i) if native else 'console.log')
                assert tagged(log.read_text(), 'SHARED_MALLOC_RESULT ') == [row]
                assert row['passed'] and row['native_cxl_hardware'] == native and row['model'] != native
                assert row['lam_enabled'] == lam and row['owner_pid'] != row['recipient_pid']
                assert row['allocations'] == 140 and row['local_record_bytes'] == 32 and row['slot_limit_tested'] == 16
                assert row['size_cases'] == 16 and row['grants'] == 32 and row['withdrawals'] == 16
                assert row['cross_tag_alias_checks'] == (1024 if lam else 0)
                assert not row['per_load_tag_transport'] and not row['untrusted_os_enforcement']
            if native:
                assert load(cohort+'/aer-before.json') == load(cohort+'/aer-after.json')
                delta = kernel_log_delta((src/cohort/'dmesg-before.log').read_text(), (src/cohort/'dmesg-after.log').read_text())
                assert delta == (src/cohort/'new-dmesg.log').read_text() and not ERROR.search(delta)
            else:
                assert result['kvm'] == dict(enabled=True, present=True)
                assert 'SHARED_MALLOC_GUEST_EXIT 0' in (src/cohort/'console.log').read_text()
    upstream = load('upstream/results.json')
    assert {r['mode'] for r in upstream} == {'release','asan-ubsan'} and len(upstream) == 2
    for row in upstream:
        assert row['build_exit'] == 0 and {t['name'] for t in row['tests']} == {'basic','resize','multihost','cap','hwcap','cap_side'}
        assert len(row['tests']) == 6 and all(t['returncode'] == 0 for t in row['tests'])
        for test in row['tests']:
            text = (src/'upstream'/row['mode']/(test['name']+'.log')).read_text()
            assert text.strip() and not re.search(r'ERROR: AddressSanitizer|runtime error:|LeakSanitizer: detected', text)
    with tarfile.open(src/'allocator-source.tar.gz') as archive:
        members = {m.name.removeprefix('./'): archive.extractfile(m).read() for m in archive.getmembers() if m.isfile()}
    upstream_files = load('allocator-source.json')['source_sha256']
    # Upstream tracks prebuilt build/* files too; we rebuilt both modes from
    # source and deliberately did not package those old build products.
    assert {n:sha(b) for n,b in members.items()} == {n:h for n,h in upstream_files.items() if not n.startswith('build/')}
    # Source and binary snapshots are verified without extracting/executing them.
    with tarfile.open(src/'suite-evidence.tar.gz') as archive:
        files = {m.name:archive.extractfile(m).read() for m in archive.getmembers() if m.isfile()}
    sman = json.loads(files['source-sha256.json']); bman = json.loads(files['binary-sha256.json'])
    for n,h in {**sman,**bman}.items(): assert sha(files[n]) == h, n
    historical=ROOT/'results/lam-workloads-20261022'
    assert json.loads(files['baseline-source-sha256.json']) == read_json(historical/'matrix/source-sha256.json')
    with tarfile.open(src/'baseline-suite.tar.gz') as archive:
        old_files={m.name.removeprefix('./'):archive.extractfile(m).read() for m in archive.getmembers() if m.isfile()}
    for manifest in ['source-sha256.json','binary-sha256.json']:
        assert json.loads(old_files[manifest]) == json.loads(files['baseline-'+manifest])
        for n,h in json.loads(old_files[manifest]).items(): assert sha(old_files[n]) == h,n
    old=(historical/'source-used/runtime/capcxl_shared_malloc.c').read_bytes()
    diagnostic=b'\n/* Diagnostic only; allocation/access behavior is unchanged. */\nsize_t capcxl_shared_record_bytes(void) { return sizeof(struct allocation); }\n'
    assert files['baseline-runtime/capcxl_shared_malloc.c'] == old+diagnostic
    for n in ['capcxl_shared_malloc.c','capcxl_shared_malloc.h','capcxl_shared_record.h']:
        assert sman['runtime/'+n] == baseline['sw/runtime/'+n]
    integration=load('integration-build/result.json')
    assert integration['passed'] and integration['builder_sha256'] == sha((src/'source-used/sw/workloads/lam_shared/build.py').read_bytes())
    assert 'LAM_WORKLOAD_BUILD_PASS' in (src/'integration-build/build.log').read_text()
    integration_sources=load('integration-build/source-sha256.json')
    for n in ['runtime/capcxl_shared_malloc.c','runtime/capcxl_shared_malloc.h','runtime/capcxl_shared_record.h','harness/graph.cpp','harness/graph_optimization.py']:
        assert integration_sources[n] == sman[n],n
    assert files['reproduction/build_capcxl_gapbs_optimization.py'] == (src/'source-used/tools/build_capcxl_gapbs_optimization.py').read_bytes()
    negative = load('graph-negative-r2/result.json')
    assert negative['passed'] and not negative['native_hardware'] and negative['binary_sha256'] == bman['bin/gapbs']
    assert negative['checker_sha256'] == sha((src/'source-used/tools/check_capcxl_gapbs_optimization.py').read_bytes())
    assert {(r['mode'],r['mutation']) for r in negative['cases']} == set(itertools.product(['baseline','snapshot','index-cache'],['revoke-index','deny-neighbors','revoke-neighbors']))
    assert len(negative['cases']) == 9
    for r in negative['cases']:
        text = (src/'graph-negative-r2'/(r['mode']+'-'+r['mutation']+'.log')).read_text()
        assert r['passed'] and r['returncode'] == -6
        assert 'GAPBS_NEGATIVE_ARMED '+r['mutation'] in text and 'GAPBS_NEGATIVE_MISSED' not in text
    # Preserve harness/build failures explicitly; they are not semantic passes.
    assert not load('graph-negative/result.json')['passed']
    assert 'unused variable' in (src/'kvm-omit-destroy/build-library.log').read_text()
    matrices = ['smoke'] if a.preflight_only else ['smoke','formal']
    final_rows = None
    for cohort in matrices:
        status = load(cohort+'/result.json'); identity = load(cohort+'/identity.json')
        rows = load(cohort+'/results.json'); plan = load(cohort+'/plan.json')
        reps = 1 if cohort == 'smoke' else 5; sizes = [256] if cohort == 'smoke' else [4096,16384]
        assert status['passed'] and status['repetitions'] == reps and status['jobs'] == len(rows) == len(plan) == len(sizes)*5*4*4*reps
        assert status['variants'] == VARIANTS and status['modes'] == MODES
        assert load(cohort+'/source-sha256.json') == sman and load(cohort+'/binary-sha256.json') == bman
        assert load(cohort+'/aer-before.json') == load(cohort+'/aer-after.json')
        assert identity['kernel'] == '6.18.0-rc5-capcxl-lam-20261017' and identity['cpu_pair'] == [8,10]
        activation = ROOT/'results/shared-lam-native-20261022/activation'
        assert identity['activation_sha256'] == sha((activation/'result.json').read_bytes())
        accepted = read_json(activation/'result.json')
        assert identity['modules'] == read_json(activation/'modules.json')
        assert identity['ceu'] == status['ceu'] == accepted['ceu']
        assert identity['boot_id'] == status['boot_id'] == accepted['boot_id']
        assert identity['runner_sha256'] == sha((src/'source-used/tools/run_capcxl_gapbs_optimization.py').read_bytes())
        logs = {}; seen = set(); checksums = {}; permission = {}; graph_configs = {}; footprints = {}
        previous = identity['initial_dmesg_sha256']
        for index, x in enumerate(rows):
            job, r = x['job'],x['result']; config = r['config']; variant = job['variant']
            assert x['index'] == index and job == plan[index]
            key = config['algorithm'],config['nodes'],job['rep'],job['mode'],variant
            assert key not in seen; seen.add(key)
            assert job['args'][1:] == [str(config['nodes']),config['algorithm']]
            graph_key=config['algorithm'],config['nodes']
            assert graph_configs.setdefault(graph_key,config) == config
            footprint={k:r[k] for k in ['arena_bytes','used_bytes','control_bytes']}
            assert footprints.setdefault(graph_key,footprint) == footprint
            text = (src/cohort/(x['label']+'.log')).read_text()
            assert tagged(text,'LAM_WORKLOAD_RESULT ') == [r] and r['passed'] and r['family'] == 'gapbs'
            metrics = tagged(text,'GAPBS_OPT_RESULT ')
            assert metrics == x['graph_metrics'] and {m['role'] for m in metrics} == {0,1} and len(metrics) == 2
            backend,lam = job['mode'].split('-'); lam = lam == 'on'
            assert r['backend'] == backend and r['lam_enabled'] == r['owner_tagged'] == r['recipient_tagged'] == lam
            assert r['owner_pid'] != r['recipient_pid'] and r['different_va'] and config['threads_per_process'] == 1
            assert r['pregrant_denied'] == r['revoked_fault'] == (backend == 'cxl')
            assert r['operations'] == 2 and len(r['workers']) == 2 and r['wall_ns'] >= max(w['ns'] for w in r['workers']) > 0
            assert not r['per_load_tag_transport'] and not r['untrusted_os_enforcement']
            for m in metrics:
                assert m['mode'] == GRAPH_MODES[variant] and m['allocator_record_bytes'] == (104 if variant == 'baseline104' else 32)
                assert m['index_cache_bytes'] == ((config['nodes']+1)*8 if variant == 'index-cache32' else 0)
                assert 0 < m['index_prepare_ns'] < r['workers'][m['role']]['ns'] and m['permission_checks'] > 0
                ck = config['algorithm'],config['nodes'],m['role']
                value = m['permission_checks'] - (variant == 'index-cache32')
                assert permission.setdefault(ck,value) == value
            for w in r['workers']:
                assert w['operations'] == 1
                ck = config['algorithm'],config['nodes']
                assert checksums.setdefault(ck,w['checksum']) == w['checksum']
            assert x['aer_unchanged'] and x['window_refcnt_after'] == 0
            assert x['before_log_sha256'] == previous
            for h in [previous,x['after_log_sha256']]:
                if h not in logs:
                    data = gzip.decompress((src/cohort/'kernel-logs'/(h+'.txt.gz')).read_bytes())
                    assert sha(data) == h; logs[h] = data.decode()
            delta = kernel_log_delta(logs[previous],logs[x['after_log_sha256']])
            assert delta == x['kernel_delta'] and not ERROR.search(delta)
            previous = x['after_log_sha256']
        assert seen == set(itertools.product(['bfs','pr','cc','sssp','tc'],sizes,range(reps),MODES,VARIANTS))
        if cohort == 'formal': final_rows = rows
    if a.preflight_only:
        print(json.dumps(dict(passed=True,formal_performance_audited=False,smoke_jobs=80,native_allocator_runs=6,graph_negative_cases=9,semantic_mutations=3,upstream_test_executions=12),indent=2));return
    final = load('final-state.json')
    assert final['boot_id'] == identity['boot_id'] and final['kernel'] == identity['kernel'] and final['ceu'] == identity['ceu']
    assert final['window_refcnt'] == 0 and final['dax_autoprobe'] == '0' and not final['bound_dax']
    assert final['source_manifest_verified'] and final['binary_manifest_verified']
    assert all(final['module_srcversions'][n] == m['srcversion'] for n,m in identity['modules'].items())
    grouped = {(r['job']['label'],r['job']['rep'],r['job']['mode'],r['job']['variant']):r for r in final_rows}
    pairs = []; configurations = []
    for n,alg,mode in itertools.product([4096,16384],['bfs','pr','cc','sssp','tc'],MODES):
        label = alg+str(n); values = []
        for rep in range(5):
            cells = {v:grouped[label,rep,mode,v]['result'] for v in VARIANTS}
            t = {v:cells[v]['wall_ns'] for v in VARIANTS}
            row = dict(algorithm=alg,nodes=n,mode=mode,rep=rep,
                       compact_speedup=t['baseline104']/t['compact32'],snapshot_speedup=t['compact32']/t['snapshot32'],
                       cache_speedup=t['compact32']/t['index-cache32'],combined_speedup=t['baseline104']/t['index-cache32'])
            for v in VARIANTS: row[v+'_ms'] = t[v]/1e6
            pairs.append(row); values.append(row)
        details = dict(algorithm=alg,nodes=n,mode=mode)
        for metric in ['compact_speedup','snapshot_speedup','cache_speedup','combined_speedup']+[v+'_ms' for v in VARIANTS]:
            details[metric] = summary([r[metric] for r in values])
        details['index_cache_bytes_per_process'] = (n+1)*8
        details['control_plane_ms'] = {v:{m:summary([grouped[label,rep,mode,v]['result'][m]/1e6 for rep in range(5)]) for m in ['create_ns','grant_ns','import_ns','withdraw_ns']} for v in VARIANTS}
        details['cache_fill_ms_per_process'] = [summary([next(m for m in grouped[label,rep,mode,'index-cache32']['graph_metrics'] if m['role']==role)['index_prepare_ns']/1e6 for rep in range(5)]) for role in [0,1]]
        details['cxl_used_bytes'] = grouped[label,0,mode,'index-cache32']['result']['used_bytes']
        details['harness_control_bytes'] = grouped[label,0,mode,'index-cache32']['result']['control_bytes']
        configurations.append(details)
    tier_pairs=[]
    for n,alg,rep,variant in itertools.product([4096,16384],['bfs','pr','cc','sssp','tc'],range(5),VARIANTS):
        t={mode:grouped[alg+str(n),rep,mode,variant]['result']['wall_ns'] for mode in MODES}
        tier_pairs.append(dict(algorithm=alg,nodes=n,rep=rep,variant=variant,
            lam_cxl_overhead_percent=100*(t['cxl-on']/t['cxl-off']-1),
            lam_dram_overhead_percent=100*(t['dram-on']/t['dram-off']-1),
            cxl_dram_slowdown_lam_on=t['cxl-on']/t['dram-on'],
            cxl_dram_slowdown_lam_off=t['cxl-off']/t['dram-off']))
    report = dict(passed=True,jobs=800,native_cxl_jobs=400,repetitions=5,graph_configurations=10,
                  variants=VARIANTS,modes=MODES,native_allocator_runs=6,upstream_test_executions=12,
                  allocator_kvm_mutations_detected=3,graph_permission_negative_cases=9,smoke_jobs_excluded=80,
                  boot_id=identity['boot_id'],metadata=dict(local_record_before_bytes=104,local_record_after_bytes=32,
                  reduction_percent=100*(1-32/104),sixteen_records_before_bytes=1664,sixteen_records_after_bytes=512,
                  unchanged_page_bookkeeping_bytes=16384,physical_window_slots=16),
                  configurations=configurations,
                  scope='Two processes, immutable single-partition graphs, one OpenMP thread per process, CXL UC versus cached DRAM. Cache fill is timed; create/grant/import/withdraw are separate. Index cache is private DRAM data, not a CEU permission cache. Kernel/RTL unchanged; LAM local handles, explicit grant/import keys, no hostile-OS enforcement. Shared host with powersave/variable frequency; five paired samples, no confidence-interval or significance claim.',
                  evidence_sha256={n:sha((src/n).read_bytes()) for n in ['SHA256SUMS','formal/results.json','formal/plan.json','suite-evidence.tar.gz']})
    out.mkdir(parents=True,exist_ok=True)
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    with (out/'paired.csv').open('w') as f:
        w = csv.DictWriter(f,fieldnames=list(pairs[0])); w.writeheader();w.writerows(pairs)
    with (out/'tier-pairs.csv').open('w') as f:
        w = csv.DictWriter(f,fieldnames=list(tier_pairs[0])); w.writeheader();w.writerows(tier_pairs)
    print(json.dumps({k:v for k,v in report.items() if k != 'configurations'},indent=2))

if __name__ == '__main__': main()
