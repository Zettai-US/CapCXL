#!/usr/bin/env python3
"""Destructive capacity validation on an explicitly accepted native CXL image.

Five allocation/correctness cases, not a statistically repeated performance
study. Every case retains per-object rights, shared locks and payload oracles.
No firmware, driver, decoder or System RAM configuration is changed.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.append(str(ROOT/'tools'))
from capcxl_hardware_profile import load_profile
from plan_shared_capacity import maximum, layout


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def save(path, value):
    tmp = path.with_suffix(path.suffix+'.tmp')
    tmp.write_text(json.dumps(value, indent=2)+'\n')
    tmp.replace(path)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--bin-dir', type=Path, required=True)
    p.add_argument('--native-acceptance', type=Path, required=True)
    p.add_argument('--profile', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--operations', type=int, default=200000)
    a = p.parse_args()
    if not 20000 <= a.operations <= 100000000:
        p.error('20,000 to 100,000,000 operations per process required')
    profile = load_profile(a.profile)
    payload_capacity = profile.get('payload_bytes',profile['capacity_bytes'])
    accepted = json.loads(a.native_acceptance.read_text())
    if not (profile['capacity_bytes'] == 2**35 and accepted['passed']
            and accepted['native_capcxl_memory'] and accepted['hardware']
            and accepted['correctness_capacity_bytes'] == payload_capacity
            and accepted.get('profile') == profile):
        raise RuntimeError('Explicit same-profile full payload hardware acceptance required')
    binaries = {payload:a.bin_dir.resolve()/f'hybrid-{payload}'
                for payload in (1024,4096,16384)}
    baseline = maximum(payload_capacity,1024,50,4,False)['objects']
    cases = [('reserved-matched',1024,baseline,False),
             ('compact-matched',1024,baseline,True)]
    cases += [(f'compact-full-{payload}',payload,
               maximum(payload_capacity,payload,50,4,True)['objects'],True)
              for payload in binaries]
    paths = [*binaries.values(),a.native_acceptance.resolve(),a.profile.resolve(),
        Path(__file__).resolve(),Path(__file__).with_name('plan_shared_capacity.py'),
        ROOT/'sw/workloads/run_guarded.py',ROOT/'tools/capcxl_hardware_profile.py',
        ROOT/'tools/capcxl_kernel_log.py']
    frozen = {str(path):sha(path) for path in paths}
    out = a.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    save(out/'manifest.json',dict(profile=profile,source_sha256=frozen,cases=cases,
        processes=4,read_percent=95,hot_percent=90,dram_percent=50,
        operations_per_process=a.operations,
        scope='Capacity and correctness, one observation per case; no slowdown target or throughput claim',
        memory_accounting='All explicitly reserved record/control/scratch bytes; excludes baseline runtime/OS RSS'))
    rows = []
    for name,payload,objects,compact in cases:
        expected = layout(objects,payload,50,4,compact,2**21)
        if not (expected['canonical_mapped_bytes'] <= payload_capacity
                and expected['dram_budget_satisfied']):
            raise RuntimeError('Allocation exceeds accepted capacity/budget')
        if any(sha(Path(path)) != digest for path,digest in frozen.items()):
            raise RuntimeError('Inputs changed since planning')
        command = [str(binaries[payload]),'--dax','/dev/dax0.0','--objects',str(objects),
            '--processes','4','--operations',str(a.operations),'--placement','tier',
            '--canonical-layout','compact' if compact else 'reserved',
            '--dram-percent','50','--read-percent','95','--hot-percent','90']
        guard = [sys.executable,str(ROOT/'sw/workloads/run_guarded.py'),
            '--out',str(out/name),'--backend','dax','--threads','4','--timeout','1800',
            '--native-acceptance',str(a.native_acceptance.resolve()),
            '--profile',str(a.profile.resolve()),*command]
        print(name,objects,'objects',flush=True)
        with (out/(name+'-guard.log')).open('w') as log:
            subprocess.run(guard,stdout=log,stderr=subprocess.STDOUT,check=True)
        actual = json.loads((out/name/'stdout').read_text())
        result = json.loads((out/name/'result.json').read_text())
        if not (result['passed'] and actual['passed'] and actual['hardware']
                and actual['cross_process_oracle'] and actual['independent_mappings']
                and actual['canonical_backend'] == 'dax' and actual['placement'] == 'tier'
                and actual['processes'] == 4 and actual['operations_per_process'] == a.operations
                and actual['version_sum'] == actual['writes']
                and actual['reads']+actual['writes'] == 4*a.operations):
            raise RuntimeError('Incomplete capacity/correctness observation')
        reported_fields = expected.keys() - {'capacity_overhead_fraction', 'dram_budget_satisfied'}
        for key in reported_fields:
            if key not in actual or actual[key] != expected[key]:
                raise RuntimeError(f'{name}: actual {key} differs from allocation model')
        row = dict(actual,name=name,capacity_overhead_fraction=
                   actual['capacity_overhead_bytes']/actual['logical_payload_bytes'],
                   evidence_sha256={n:sha(out/name/n) for n in
                       ('stdout','stderr','before.json','result.json','new-dmesg.log')})
        rows.append(row)
        save(out/'progress.json',dict(complete=False,cases=rows))
    if any(sha(Path(path)) != digest for path,digest in frozen.items()):
        raise RuntimeError('Inputs changed during execution')
    save(out/'result.json',dict(passed=True,hardware=True,profile=profile,cases=rows,
        matched_cxl_reservation_saved_bytes=rows[0]['canonical_mapped_bytes']-rows[1]['canonical_mapped_bytes'],
        physical_capacity_bytes=profile['capacity_bytes'],payload_capacity_bytes=payload_capacity,
        hardware_reserved_bytes=profile['capacity_bytes']-payload_capacity,
        performance_target_measured=False,
        scope='Single physical host, four cooperative processes; capacity and correctness only'))
    print('CAPCXL_CAPACITY_WORKLOADS_PASS',flush=True)


if __name__ == '__main__':
    main()
