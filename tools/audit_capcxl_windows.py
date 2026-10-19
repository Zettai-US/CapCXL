#!/usr/bin/env python3
"""Audit archived ABI-4 RTL and Linux/LAM evidence; never grants SOF acceptance."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require(ok, message):
    if not ok:
        raise ValueError(message)


def audit(directory):
    d = directory.resolve()
    manifest = json.loads((d/'manifest.json').read_text())
    require(manifest['hardware_evidence'] is False, 'Wrong evidence boundary')
    for name, expected in manifest['artifact_sha256'].items():
        require(sha(d/name) == expected, 'Changed artifact: '+name)
    for name, expected in manifest['source_sha256'].items():
        require(sha(ROOT/name) == expected, 'Changed implementation: '+name)
    reports = []

    def load(name):
        r = json.loads((d/name).read_text())
        require(r.get('passed') is True, 'Failed report: '+name)
        reports.append(name)
        return r

    def tested_sources(report):
        for case in [report, *report.get('cases', [])]:
            for name, expected in case.get('source_sha256', {}).items():
                relative = name if name.startswith('rtl/') else (
                    'rtl/'+name.split('/rtl/', 1)[1] if '/rtl/' in name else None)
                if relative:
                    require(sha(ROOT/relative) == expected, 'Tested RTL differs: '+relative)

    for sim, unit, backend, csr in [
        ('verilator', 'verilator/unit', 'verilator/backend', 'verilator/csr'),
        ('vcs', 'vcs/table-v1', 'vcs/backend-final', 'vcs/csr-v2')]:
        r = load(unit+'/mapping-windows.json'); tested_sources(r)
        require(r['simulator'] == sim and not r.get('negative_control'), 'Wrong unit run')
        require(any('MAPPING_WINDOWS_PASS' in x for x in r['evidence']), 'Missing unit oracle')
        r = load(backend+'/object-directory.json'); tested_sources(r)
        require(r['mapping_windows'] and len(r['cases']) == 4, 'Missing integrated window test')
        case = r['cases'][-1]
        require(case['passed'] and case['simulator'] == sim and case['mapping_windows'], 'Wrong backend mode')
        require('rtl/tb/capcxl_mapping_windows_tests.svh' in case['source_sha256'], 'Unpinned included test')
        require(any('MAPPING_WINDOWS_STRESS_PASS operations=4096' in x for x in case['evidence']), 'Missing concurrent stress')
        require(any('transactions=3970 denied=1173' in x for x in case['evidence']), 'Changed backend coverage')
        r = load(csr+'/csr-fabric.json'); tested_sources(r)
        require(r['simulator'] == sim and r['mapping_windows'] and r['guard_boundary_passed'], 'Missing window CSR ingress')
        for mutation in ['short-key','ignore-rights','wrong-backing','early-revoke']:
            name = ('verilator/'+mutation if sim == 'verilator' else 'vcs/table-'+mutation)
            r = load(name+'/mapping-windows.json')
            require(r['negative_control'] and r['mutation'] == mutation and r['simulator'] == sim,
                    'Wrong RTL mutation')
            text = (d/name/'run.log').read_text()
            require(r['oracle'] in text and ('Fatal:' in text or 'Error' in text) and
                    'MAPPING_WINDOWS_PASS' not in text, 'Missing semantic negative oracle')

    kernel_hashes = set()
    for suffix, cpus in [('v6',4), ('v6-cpu1',1), ('v6-cpu8',8)]:
        r = load('kvm/kvm-'+suffix+'/result.json')
        build = json.loads((d/'guest-builds/v6/build.json').read_text())
        require(r['initrd_sha256'] == build['artifact_sha256']['windows-test-initrd.cpio.gz'], 'Wrong guest image')
        require(r['argv'][r['argv'].index('-smp')+1] == str(cpus), 'Wrong CPU count')
        require(r['kvm']['enabled'] and r['native_cxl_hardware'] is False, 'Wrong KVM boundary')
        require(r['test']['checks'] == 4428 and r['test']['lam_key_transport'] is False,
                'Wrong Linux/LAM evidence')
        require('WINDOW_DRIVER_GUEST_EXIT 0' in (d/'kvm'/('kvm-'+suffix)/'console.log').read_text(),
                'Driver module did not unload')
        for name, expected in build['source_sha256'].items():
            require(sha(ROOT/name) == expected, 'Guest driver source changed: '+name)
        kernel_hashes.add(r['kernel_sha256'])
    for mutation in ['short-key','omit-zap','stale-fault','mmap-bounds']:
        r = load('kvm/kvm-v6-'+mutation+'/result.json')
        build_dir = d/'guest-builds'/('v6-'+mutation)
        b = json.loads((build_dir/'build.json').read_text())
        require(r['negative_control'] and r['native_cxl_hardware'] is False, 'Wrong negative guest')
        require(b['mutation'] == mutation and r['initrd_sha256'] == b['artifact_sha256']['windows-test-initrd.cpio.gz'],
                'Wrong mutated guest image')
        require(sha(build_dir/'mutated-capcxl_windows.c') == b['source_sha256']['sw/driver/capcxl_windows.c'],
                'Unpinned mutated driver')
        require(r['oracle'] in (d/'kvm'/('kvm-v6-'+mutation)/'console.log').read_text(), 'Missing guest semantic oracle')
        kernel_hashes.add(r['kernel_sha256'])
    require(len(kernel_hashes) == 1, 'Mixed test kernels')
    memory = load('memory-oracle/result.json')
    require(memory['hardware_evidence'] is False and memory['driver_evidence'] is False,
            'Memory-oracle model must not be relabeled as hardware')
    memory_build = json.loads((d/'memory-oracle/build.json').read_text())
    for name, expected in memory_build['source_sha256'].items():
        require(sha(ROOT/name) == expected, 'Sparse test-oracle source changed: '+name)
    for name, case in memory['cases'].items():
        require(case['passed'], 'Sparse address oracle failed: '+name)
        text = (d/'memory-oracle'/(name+'.log')).read_text()
        if name == 'positive':
            require('WINDOW_MEMORY_ORACLE_MODEL_PASS' in text and 'windows=16 pages=337' in text,
                    'Sparse oracle coverage incomplete')
        else:
            require(name in ('ignore-backing','drop-address-bit') and case['negative_control'] and
                    'WINDOW_MEMORY_DATA ' in text and 'WINDOW_MEMORY_ORACLE_MODEL_PASS' not in text,
                    'Sparse oracle did not catch address aliasing')
    legacy = load('s15-vcs/regression.json')
    require(legacy['sources_unchanged'] and legacy['reported_cases'] == 105 and legacy['negative_controls'] == 9,
            'Incomplete predecessor regression')
    return dict(passed=True, reports_checked=len(reports), hardware_evidence=False,
                physical_timing_accepted=False, scope='Matched ABI-4 RTL and modeled-MMIO Linux/LAM tests; '
                'S15 predecessor regression is separate. No native CPU-to-card or SOF acceptance.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--directory', type=Path, default=ROOT/'results/windows-20261020')
    a = p.parse_args()
    print(json.dumps(audit(a.directory), indent=2))


if __name__ == '__main__':
    main()
