#!/usr/bin/env python3
"""Reconcile complete shared-object hardware matrices with raw guarded results.

Keeps October 15 hardware separate from October 14 local/simulation evidence.
Reports per-configuration paired ratios and all seven observations; no pooled
claim that a cache or tier meets the target for every workload.
"""
import argparse
from array import array
from functools import lru_cache
import hashlib
import itertools
import json
import math
from pathlib import Path
import re
import statistics

RBF = '6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668'
REPO = Path(__file__).resolve().parents[1]
RAW = ('before.json', 'result.json', 'stdout', 'stderr', 'new-dmesg.log')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(path):
    return json.loads(path.read_text())


def describe(values):
    require(len(values) >= 7 and all(math.isfinite(x) and x > 0 for x in values), 'Invalid paired samples')
    return dict(samples=values, n=len(values), median=statistics.median(values),
                minimum=min(values), maximum=max(values))


def guard(folder, row, backend, acceptance, binary_sha):
    require(set(row['evidence_sha256']) == set(RAW), 'Incomplete raw-evidence hashes')
    for name, digest in row['evidence_sha256'].items():
        require(sha(folder/name) == digest, 'Changed raw evidence: '+str(folder/name))
    before, result = read(folder/'before.json'), read(folder/'result.json')
    boot = acceptance['boot_id']
    require(before['boot'] == boot and before['image'] == acceptance['image'], 'Boot/image differs')
    require(before['backend'] == backend and before['executable_sha256'] == binary_sha, 'Wrong workload/backend')
    require(result['passed'] and result['exit_code'] == 0 and result['aer_unchanged']
            and result['boot_unchanged'], 'Failed hardware guard')
    require(len(before['aer']) == 195 and all('/sys/bus/pci/devices/0000:3b:00.0/aer_dev_'+kind
            in before['aer'] for kind in ('correctable', 'nonfatal', 'fatal')), 'Missing AER snapshot')
    require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|'
                         r'EDAC.*error|CXL.*error|WARNING:|BUG:|Oops:',
                         (folder/'new-dmesg.log').read_text(), re.I), 'New kernel hardware error')
    for state in (before['ceu'], result['ceu']):
        require(state['state'] == 'ready' and state['hpa'] == 0x4080000000
                and state['bytes'] == 2**32 and state['sat_live'] == 1
                and state['scope'] == 'context_range', 'Wrong CEU state')


def audit_provenance(root):
    provenance = read(root/'provenance.json')
    for path, digest in provenance['repository_source_sha256'].items():
        require(sha(REPO/path) == digest, 'Source differs from hardware build: '+path)
    for path, digest in provenance['evidence_sha256'].items():
        require(sha(root/path) == digest, 'Changed build/evidence input: '+path)
    build = read(root/'preparation/result.json')
    require(build['preparation_passed'] and not build['hardware_tested'], 'Incorrect preparation boundary')
    for phase, executable in [('tigon', 'build/tigon/bench_ycsb'), ('hybrid', 'bin/hybrid-shared')]:
        manifest = read(root/'workloads'/phase/'manifest.json')
        for path, digest in manifest['source_sha256'].items():
            relative = str(Path(path).relative_to('/root/capcxl-shared-hw-20261015'))
            expected = build['binaries'][executable] if relative == executable else provenance['repository_source_sha256'][relative]
            require(digest == expected, 'Runner/build source mismatch: '+path)
    return dict(sources=len(provenance['repository_source_sha256']), build=build['binaries'])


def audit_contracts(folder, acceptance, binaries):
    expected = {(name, entries) for name in ('tigon_fused_object_test', 'tigon_permission_cache_test')
                for entries in (0, 4, 16384)}
    records = read(folder/'contracts.json')
    require(len(records) == 6 and all(r['passed'] and r['hardware'] for r in records), 'Failed contract suite')
    require({r['name'] for r in records} == {f'{n}-{e}' for n, e in expected}, 'Missing contract cases')
    for name, entries in expected:
        d = folder/f'{name}-{entries}'
        row = dict(evidence_sha256={n: sha(d/n) for n in RAW})
        guard(d, row, 'dax', acceptance, binaries['bin/'+name])
        output = (d/'stdout').read_text()+(d/'stderr').read_text()
        marker = 'TIGON_FUSED_OBJECT_PASS' if name == 'tigon_fused_object_test' else 'TIGON_PERMISSION_CACHE_PASS'
        require(marker in output, 'Missing contract pass marker')
    return dict(cases=6, passed=True)


def audit_allocator(folder, acceptance):
    result, start = read(folder/'result.json'), read(folder/'start.json')
    require(result['passed'] and result['hardware'] and not result['new_hardware_errors']
            and result['boot_id'] == acceptance['boot_id'] and result['image'] == acceptance['image'], 'Invalid allocator cohort')
    before, after = read(folder/'aer-before.json'), read(folder/'aer-after.json')
    require(before == after and len(before) == result['aer_files_unchanged'] == 195, 'Allocator AER changed')
    tests = {f'{b}-test-{t}' for b in ('posix', 'dax') for t in ('basic', 'bounds', 'cap', 'cpp', 'multihost', 'resize')}
    stages = tests | {f'{b}-{w}' for b in ('posix', 'dax') for w in ('hot', 'scan')}
    require(len(result['test_suites']) == 16 and {r['label'] for r in result['test_suites']} == stages
            and all(r['exit_code'] == 0 for r in result['test_suites']), 'Incomplete allocator stages')
    for name in tests:
        text = (folder/(name+'.stdout')).read_text()
        require('PASS' in text and 'FAIL' not in text, 'Failed allocator API test')
    raw = [json.loads(line) for w in ('hot', 'scan') for b in ('posix', 'dax')
           for line in (folder/f'{b}-{w}.stdout').read_text().splitlines()]
    require(raw == result['measurements'], 'Allocator observations differ from stdout')
    expected = set(itertools.product(('posix', 'dax'), ('hot', 'scan'),
                                    ('offset_check_each', 'cap_check_each', 'cap_borrow_phase'), range(7)))
    require(len(raw) == 84 and {(r['backend'], r['workload'], r['mode'], r['rep']) for r in raw} == expected,
            'Missing allocator observations')
    for w in ('hot', 'scan'):
        require(len({r['checksum'] for r in raw if r['workload'] == w}) == 1, 'Allocator checksum differs')
    require(start['manifest']['commit'] == 'ce7f071895f76106c6a88d5cdca42640cd7f9986', 'Wrong allocator source')
    return dict(api_cases=12, performance_samples=84, passed=True)


@lru_cache(maxsize=1)
def trace_counts(objects, operations):
    """Independent deterministic replay; no measured timing is synthesized."""
    mask = 2**64-1
    def rng(s):
        s ^= (s << 13) & mask
        s ^= s >> 7
        s ^= (s << 17) & mask
        return s
    hist = {hot: array('I', [0])*objects for hot in (0, 90)}
    writes = {read: 0 for read in (100, 95, 50)}
    result = {}
    for process in range(8):
        seed = 0x123456780+process+1
        for _ in range(operations):
            seed = rng(seed); hot = seed % 100 < 90
            seed = rng(seed); uniform_key = seed % objects
            skewed_key = seed % (objects//16 if hot else objects)
            hist[0][uniform_key] += 1
            hist[90][skewed_key] += 1
            seed = rng(seed)
            for readpct in writes:
                writes[readpct] += seed % 100 >= readpct
        if process+1 in (2, 4, 8):
            for hot in hist:
                result[process+1, hot] = dict(writes=dict(writes),
                    prefix=array('I', itertools.accumulate(hist[hot], initial=0)))
    return result


def audit_hybrid(folder, acceptance):
    m, done, rows = read(folder/'manifest.json'), read(folder/'DONE.json'), read(folder/'measurements.json')
    n = m['repeats']
    require(not m['plan_only'] and 7 <= n <= 15 and done['passed'], 'Incomplete hybrid experiment')
    require(m['acceptance_sha256'] == sha(acceptance) and m['boot_id'] == read(acceptance)['boot_id'], 'Wrong hybrid acceptance')
    modes = [('dram', 'cache', 0), ('dax', 'cache', 0), ('dax', 'cache', 25),
             ('dax', 'cache', 50), ('dax', 'tier', 25), ('dax', 'tier', 50)]
    expected = set(itertools.product([2, 4, 8], [100, 95, 50], [0, 90], range(n), modes))
    def key(r):
        return (r['processes'], r['read_percent'], r['hot_percent'], r['rep'],
                ('dax' if r['hardware'] else 'dram', r['placement'], r['dram_percent']))
    index = {key(r): r for r in rows}
    require(len(rows) == len(index) == len(expected) == done['cases'] and set(index) == expected, 'Missing/duplicate hybrid cases')
    traces = trace_counts(m['objects'], m['operations_per_process'])
    for r in rows:
        backend = 'dax' if r['hardware'] else 'dram'
        d = folder/r['name']
        guard(d, r, backend, read(acceptance), m['binary_sha256'])
        measured = read(d/'stdout')
        require(all(r[k] == v for k, v in measured.items()), 'Hybrid row differs from raw stdout')
        p, objects, operations = r['processes'], m['objects'], m['operations_per_process']
        require(r['passed'] and r['objects'] == objects and r['operations_per_process'] == operations,
                'Wrong hybrid work size')
        require(r['reads']+r['writes'] == p*operations and r['writes'] == r['version_sum'], 'Lost updates/work mismatch')
        require(r['cold_start'] and r['independent_mappings'] and r['cross_process_oracle']
                and not r['initial_placement_timed'], 'Changed hybrid semantics')
        require(r['payload_bytes_per_object'] == 1024 and r['record_bytes'] == r['cache_entry_bytes'] == 1088,
                'Unexpected record layout')
        control = 4096+(p+1)*65536
        budget = objects*1024*r['dram_percent']//100
        available = max(0, budget-control)
        private = available//p//4096*4096 if r['placement'] == 'cache' else 0
        hot = available//4096*4096 if r['placement'] == 'tier' else 0
        require(r['control_scratch_budget_bytes'] == control and r['dram_budget_bytes'] == budget,
                'Control/budget arithmetic differs')
        require(r['cache_mapped_bytes_per_process'] == private and r['shared_hot_mapped_bytes'] == hot
                and r['aggregate_dram_bytes'] == control+p*private+hot, 'Unaccounted placement storage')
        require(r['aggregate_dram_bytes'] <= objects*1024//2, 'Exceeds 50% target budget')
        if r['dram_percent']:
            require(r['aggregate_dram_bytes'] <= budget, 'Exceeds requested budget')
        require(r['cache_slots_per_process'] == private//1088 and r['shared_hot_objects'] == hot//1088,
                'Unaccounted cache/tier records')
        trace = traces[p, r['hot_percent']]
        require(r['writes'] == trace['writes'][r['read_percent']], 'Writes differ from independent trace replay')
        require(r['tier_operations'] == trace['prefix'][r['shared_hot_objects']], 'Wrong hot-tier operation count')
        require(r['cache_hits']+r['payload_fills'] == (r['reads'] if private else 0), 'Wrong private-cache accounting')
        require(r['canonical_mapped_bytes'] == objects*1088 and objects*1088 % 2**21 == 0,
                'Wrong DAX mapping extent')
        c = index[p, r['read_percent'], r['hot_percent'], r['rep'], ('dram', 'cache', 0)]
        require((c['reads'], c['writes']) == (r['reads'], r['writes']), 'Unmatched traces')
        ratio = r['max_worker_ns']/c['max_worker_ns']
        require(ratio == r['slowdown_vs_matched_dram'], 'Wrong paired slowdown')
    summary = []
    for p, readpct, hotpct, mode in itertools.product([2, 4, 8], [100, 95, 50], [0, 90], modes[1:]):
        selected = [index[p, readpct, hotpct, rep, mode] for rep in range(n)]
        ratios = describe([r['slowdown_vs_matched_dram'] for r in selected])
        summary.append(dict(processes=p, read_percent=readpct, hot_percent=hotpct,
            placement=mode[1], dram_percent=mode[2], **ratios,
            aggregate_dram_bytes=selected[0]['aggregate_dram_bytes'],
            payload_bytes=m['objects']*1024, median_below_1_2=ratios['median'] < 1.2,
            every_observation_below_1_2=ratios['maximum'] < 1.2))
    return dict(cases=len(rows), configurations=len(summary), summary=summary,
                median_target_configurations=sum(r['median_below_1_2'] for r in summary),
                all_observations_target_configurations=sum(r['every_observation_below_1_2'] for r in summary))


def audit_tigon(folder, acceptance):
    m, done, rows = read(folder/'manifest.json'), read(folder/'DONE.json'), read(folder/'measurements.json')
    require(not m['plan_only'] and done['passed'] and len(rows) == done['cases'] == len(m['cases']), 'Incomplete Tigon matrix')
    require(m['acceptance_sha256'] == sha(acceptance) and m['boot_id'] == read(acceptance)['boot_id'], 'Wrong Tigon acceptance')
    n = len({r['rep'] for r in rows})
    expected = set(itertools.product([(4096, 1), (65536, 4)], range(n), ['dram', 'dax'], [0, 1], [0, 1]))
    index = {((r['keys'], r['workers']), r['rep'], r['backend'], r['fused'], r['compact_directory']): r for r in rows}
    require(7 <= n <= 15 and len(index) == len(rows) == len(expected) and set(index) == expected, 'Unmatched Tigon cases')
    binary, = [digest for name, digest in m['source_sha256'].items() if name.endswith('/bench_ycsb')]
    plan = {r['name']: r for r in m['cases']}
    for r in rows:
        require(r['hardware'] == (r['backend'] == 'dax'), 'Incorrect Tigon backend label')
        require(all(r[k] == v for k, v in plan[r['name']].items()), 'Tigon row differs from plan')
        d = folder/r['name']
        guard(d, r, r['backend'], read(acceptance), binary)
        log = (d/'stderr').read_text()
        require('CAPCXL_YCSB_CONTENT_PASS' in log and r['content_verified'], 'No Tigon content oracle')
        for key, marker in [('stats', 'CAPCXL_TIGON'), ('storage', 'CAPCXL_TIGON_STORAGE')]:
            require(json.loads(re.findall(marker+r' (\{[^\n]+\})', log)[-1]) == r[key], 'Tigon raw accounting differs')
        throughput = float(re.findall(r'average commit: ([0-9.e+]+)', log)[-1])
        require(math.isfinite(throughput) and throughput > 0 and throughput == r['throughput'], 'Wrong throughput')
        s = r['storage']
        require(s['pairs'] == (r['keys']+1 if r['fused'] else 0) and s['fused'] == bool(r['fused']), 'Wrong pairing')
        capacity = r['keys']*(1 if r['fused'] else 2)+4096 if r['compact_directory'] else 1048576
        require(r['directory_capacity'] == capacity, 'Unexpected directory capacity')
        require(s['directory_capacity'] == r['directory_capacity']
                and s['reserved_header_directory_bytes'] == 200+96*s['directory_capacity'], 'Wrong directory cost')
        require(s['directory_live'] == s['blocks'] == r['stats']['objects']
                and s['map_value_bytes_lower_bound'] == 56*s['blocks']
                and s['heap_used_bytes']-s['requested_live_bytes'] >= 56*s['blocks'], 'Wrong allocator accounting')
        require(r['stats']['app_check'] == 1 and r['stats']['permission_cache_entries'] == 16384,
                'Application checks/cache changed')
        c = index[(r['keys'], r['workers']), r['rep'], 'dram', r['fused'], r['compact_directory']]
        require(r['slowdown_vs_matched_dram'] == c['throughput']/r['throughput'], 'Wrong Tigon slowdown')
    summary = []
    for kw, backend, compact in itertools.product([(4096, 1), (65536, 4)], ['dram', 'dax'], [0, 1]):
        off = [index[kw, rep, backend, 0, compact] for rep in range(n)]
        on = [index[kw, rep, backend, 1, compact] for rep in range(n)]
        speedup = describe([b['throughput']/a['throughput'] for a, b in zip(off, on)])
        savings = [a['storage']['heap_used_bytes']-b['storage']['heap_used_bytes'] for a, b in zip(off, on)]
        require(set(savings) == {48*(kw[0]+1)}, 'Paired block/header accounting changed')
        require(all(a['storage']['blocks']-b['storage']['blocks'] == kw[0]+1
                    and b['storage']['requested_live_bytes']-a['storage']['requested_live_bytes'] == 8*(kw[0]+1)
                    for a, b in zip(off, on)), 'Pair/lifetime mask accounting changed')
        summary.append(dict(keys=kw[0], workers=kw[1], backend=backend,
                            compact_directory=compact, paired_speedup=speedup, heap_bytes_saved=savings[0]))
    return dict(cases=len(rows), summary=summary)


def audit_continuity(root, native):
    bmc = read(root/'postflight-bmc/result.json')
    require(bmc['passed'] and bmc['boot_id'] == native['boot_id']
            and bmc['rbf_sha256'] == native['image']['rbf_sha256']
            and bmc['current_image'] == native['image']['current_image'], 'Final image differs')
    for name, digest in bmc['source_sha256'].items():
        require(sha(root/'postflight-bmc'/name) == digest, 'Changed final BMC evidence')
    require((root/'postflight-bmc/hash.stdout').read_text().split()[0] == RBF, 'Final flash hash differs')
    baseline = read(root/'full-acceptance/aer-before.json')
    require(len(baseline) == 195, 'Incomplete native AER baseline')
    snapshots = [read(root/name) for name in ('full-acceptance/aer-after.json',
        'workloads/allocator/aer-before.json', 'workloads/allocator/aer-after.json',
        'workloads/postflight/aer.json')]
    guards = list((root/'workloads/tigon').glob('*/before.json'))
    guards += list((root/'workloads/hybrid').glob('*/before.json'))
    guards += list((root/'workloads').glob('tigon_*_test-*/before.json'))
    require(len(guards) == 112+756+6, 'Missing raw guarded snapshots')
    snapshots.extend(read(p)['aer'] for p in guards)
    require(all(x == baseline for x in snapshots), 'AER changed between accepted phases')
    post = read(root/'workloads/postflight/status.json')
    require(post['identity_ready'] and post['boot_id'] == native['boot_id']
            and post['dax_users']['dax0.0']['exit_code'] == 1, 'Hardware not ready/idle after suite')
    health = read(root/'workloads/postflight/result.json')
    require(health['passed'] and health['boot_id'] == native['boot_id']
            and not health['kmem_loaded'] and not health['new_hardware_errors'], 'Failed final health check')
    kernel = (root/'workloads/postflight/new-dmesg.log').read_text()
    return dict(aer_counter_files=195, matching_raw_snapshots=len(snapshots)+1,
                final_device_idle=True, passed=True,
                unrelated_gpu_init_failures=len(re.findall(r'GPU .*rm_init_adapter failed', kernel)),
                scope='CXL/AER/MCE/EDAC and kernel warning/oops guard. Background NVIDIA initialization diagnostics are retained, not classified as CXL failures.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root', type=Path, default=Path('results/hardware-20261015'))
    a = p.parse_args()
    root = a.root.resolve()
    acceptance = root/'full-acceptance/result.json'
    native = read(acceptance)
    require(native['passed'] and native['hardware'] and native['correctness_capacity_bytes'] == 2**32
            and native['image']['rbf_sha256'] == RBF and not native['new_hardware_errors'], 'Invalid native acceptance')
    out = root/'workloads'
    require(read(out/'DONE.json')['passed'], 'Workload suite incomplete')
    provenance = audit_provenance(root)
    report = dict(passed=True, hardware_measured=True, boot_id=native['boot_id'],
        auditor_sha256=sha(Path(__file__)),
        provenance=provenance,
        continuity=audit_continuity(root, native),
        data_sha256={str(p.relative_to(root)): sha(p) for p in [acceptance,
            out/'tigon/measurements.json', out/'tigon/manifest.json',
            out/'hybrid/measurements.json', out/'hybrid/manifest.json']},
        contracts=audit_contracts(out, native, provenance['build']),
        allocator=audit_allocator(out/'allocator', native),
        tigon=audit_tigon(out/'tigon', acceptance), hybrid=audit_hybrid(out/'hybrid', acceptance),
        caveats=['Same-host cooperating processes; no physical multi-host fabric validation.',
                 'DRAM budget counts explicit data structures and scratch reserve, not baseline runtime/OS RSS.',
                 'Shared hot tier has static placement and one authoritative hot record; no migration cost included.',
                 'All modes retain hardware SAT/CEU; standalone RTL authorization batching is not deployed.',
                 'Error bars are min/max of seven paired observations, not confidence intervals.',
                 'CPU frequency was not locked; background NVIDIA initialization diagnostics were observed and retained.',
                 'Historical baseline and October 14 local/simulation evidence remain separate.'])
    (root/'workload-audit.json').write_text(json.dumps(report, indent=2)+'\n')
    print('SHARED_HARDWARE_AUDIT_PASS', report['tigon']['cases'], report['hybrid']['cases'])


if __name__ == '__main__':
    main()
