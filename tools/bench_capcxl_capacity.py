#!/usr/bin/env python3
"""Paired large-working-set kernels on an already accepted native CapCXL boot.

Destructive within the requested DAX extent. The benchmark owns the DAX flock;
this parent holds the policy lock, so policy changes cannot race its children.
This measures the installed image, not a prospective external metadata CEU.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

from activate_capcxl_kernel7 import BDF, KERNEL, require, read
from capcxl_hardware_profile import load_profile
from capcxl_kernel_log import kernel_log_delta


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--activation', type=Path, required=True)
    p.add_argument('--acceptance', type=Path, required=True)
    p.add_argument('--object-acceptance', type=Path,
                   help='Required current-boot hardware cache/revocation acceptance for ABI 3')
    p.add_argument('--driver-dir', type=Path, required=True)
    p.add_argument('--profile', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--bytes', type=int, default=33317453824)
    p.add_argument('--repeats', type=int, default=3)
    p.add_argument('--benchmark', type=Path, help='Separately staged benchmark binary; modules stay pinned')
    p.add_argument('--backend', choices=['both','capcxl','dram'], default='both')
    a = p.parse_args()
    profile = load_profile(a.profile)
    hpa, size = profile['hpa'], profile.get('payload_bytes',profile['capacity_bytes'])
    directory = profile.get('abi',2) == 3
    scope = 'object_directory' if directory else 'context_range'
    require(2**21 <= a.bytes <= size and a.bytes % 2**21 == 0, 'Invalid aligned extent')
    require(3 <= a.repeats <= 31, 'Invalid repeat count')
    require(os.geteuid() == 0 and os.uname().release == KERNEL, 'Matching root/kernel required')
    boot = read('/proc/sys/kernel/random/boot_id')
    accepted = json.loads(a.acceptance.read_text())
    require(accepted['passed'] is True and accepted['boot_id'] == boot
            and accepted['profile'] == profile and accepted['correctness_capacity_bytes'] == size,
            'Matching full-capacity current-boot acceptance required')
    if directory:
        require(a.object_acceptance is not None, 'ABI 3 requires cache/revocation acceptance')
        object_acceptance = json.loads(a.object_acceptance.read_text())
        require(object_acceptance['passed'] is True and object_acceptance['hardware'] is True
                and object_acceptance['boot_id'] == boot and object_acceptance['profile'] == profile,
                'Object acceptance differs from this image/boot')
    activation = json.loads((a.activation/'state.json').read_text())
    require(activation['state'] == 'FIRST_CACHELINES_PASS' and activation['boot_id'] == boot,
            'Matching activation required')
    require(json.loads((a.activation/'hardware-profile.json').read_text()) == profile,
            'Activation profile differs')
    image = activation['image']
    require(image['rbf_sha256'] == profile['rbf_sha256'] and image['boot_id'] == boot,
            'Image evidence differs')
    modules = json.loads((a.activation/'modules.json').read_text())
    driver = a.driver_dir.resolve()
    binary = a.benchmark.resolve() if a.benchmark else driver/'capcxl-memory-bench'
    require(driver/'capcxl_memory.ko' == Path(modules['capcxl_memory']['path']),
            'Driver directory differs')
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    policy_lock = open('/run/lock/capcxl-'+BDF+'.lock', 'a')
    fcntl.flock(policy_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    pf0 = Path('/sys/bus/pci/devices')/BDF
    dax = Path('/sys/bus/dax/devices/dax0.0')

    def save(name, value):
        with (out/name).open('w') as f:
            json.dump(value, f, indent=2)
            f.write('\n'); f.flush(); os.fsync(f.fileno())

    def preflight():
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        for name, m in modules.items():
            require(read(Path('/sys/module')/name/'srcversion') == m['srcversion']
                    and hashlib.sha256(Path(m['path']).read_bytes()).hexdigest() == m['sha256'],
                    'Module changed: '+name)
        require((pf0/'driver').resolve().name == 'capcxl_memory', 'Driver changed')
        c = json.loads(read(pf0/'ceu_check'))
        require(c['state'] == 'ready' and c['hpa'] == hpa and c['bytes'] == size
                and c['sat_live'] == 1 and c['scope'] == scope
                and c['abi'] == profile.get('abi',2), 'CEU not ready')
        if directory:
            require(c['raw_bytes'] == profile['capacity_bytes'] and c['object_status'] == 6
                    and c['hdm_bytes'] == profile['capacity_bytes'], 'Object geometry/status differs')
        require((dax/'driver').resolve().name == 'device_dax'
                and int(read(dax/'resource'), 0) == hpa and int(read(dax/'size'), 0) == size
                and int(read(dax/'align'), 0) == 2**21
                and read(dax/'memmap_on_memory') == '0', 'Unexpected DAX mapping')
        require(not Path('/sys/module/kmem').exists(), 'kmem is active')
        require(subprocess.run(['fuser', '/dev/dax0.0'], capture_output=True).returncode == 1,
                'DAX is occupied')
        for line in read('/proc/iomem').splitlines():
            m = re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
            if m:
                lo, hi = (int(v, 16) for v in m.groups())
                require(not (lo < hpa+size and hi >= hpa), 'System RAM overlap')
        return c

    def aer():
        values = {str(p): p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        require(all(str(pf0/('aer_dev_'+k)) in values for k in ('correctable', 'nonfatal', 'fatal')),
                'Missing PF0 AER counters')
        return values

    def object_counters(label):
        if not directory:
            return None
        argv = [str(driver/'capcxl-memory-ctl'),BDF,'status',str(out/(label+'-csr.jsonl'))]
        with (out/(label+'-csr.stdout')).open('w') as so, (out/(label+'-csr.stderr')).open('w') as se:
            subprocess.run(argv,env=dict(os.environ,CAPCXL_POLICY_LOCK_FD=str(policy_lock.fileno())),
                           pass_fds=[policy_lock.fileno()],stdout=so,stderr=se,check=True,timeout=30)
        status = json.loads((out/(label+'-csr.stdout')).read_text())
        require(status['abi'] == 3 and status['object_status'] == 6, 'Object counters are faulted')
        return status['object_counters']

    ceu = preflight()
    before = aer()
    log = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
    save('aer-before.json', before)
    (out/'dmesg-before.log').write_text(log)
    save('hardware-profile.json', profile)
    save('metadata.json', dict(boot_id=boot, kernel=KERNEL, profile=profile, image=image,
         ceu=ceu, modules=modules, cpu=2, numa_node=0, bytes=a.bytes, repeats=a.repeats,
         seed=20261016, permission_scope=scope, backend_selection=a.backend,
         external_object_metadata_enabled=directory, host_permutation_scratch_bytes=a.bytes//64*4,
         governor=read('/sys/devices/system/cpu/cpu2/cpufreq/scaling_governor'),
         input_sha256={str(f): hashlib.sha256(f.read_bytes()).hexdigest() for f in
             [a.acceptance, a.profile, binary, Path(__file__),
              Path(__file__).with_name('summarize_capcxl_memory_bench.py'),
              *([a.object_acceptance,driver/'capcxl-memory-ctl'] if directory else [])]}))
    records, summaries = [], {}

    def audit():
        current = aer()
        save('aer-after.json', current)
        require(current == before, 'AER counters changed')
        current_log = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
        (out/'dmesg-after.log').write_text(current_log)
        delta = kernel_log_delta(log, current_log)
        (out/'new-dmesg.log').write_text(delta)
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
                r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', delta, re.I),
                'New hardware/driver error')

    try:
        for name, target in [('capcxl', '/dev/dax0.0'), ('ordinary-dram', '--dram')]:
            if (a.backend == 'dram' and name == 'capcxl') or (a.backend == 'capcxl' and name != 'capcxl'):
                continue
            journal = out/(name+'-journal.jsonl')
            argv = list(map(str, ['numactl', '--membind=0', '--physcpubind=2',
                binary, target, a.bytes, a.repeats, 2, 20261016, journal]))
            save(name+'-intent.json', dict(argv=argv, ceu=preflight(), boot_id=boot))
            save('progress.json', dict(complete=False, running=name, stages=records))
            print('START', name, a.bytes, flush=True)
            counters_before = object_counters(name+'-before')
            start = time.monotonic()
            with (out/(name+'.stdout')).open('w') as so, (out/(name+'.stderr')).open('w') as se:
                r = subprocess.run(argv, stdout=so, stderr=se, timeout=18000)
            records.append(dict(name=name, returncode=r.returncode, seconds=time.monotonic()-start))
            preflight(); audit()
            counters_after = object_counters(name+'-after')
            if directory:
                save(name+'-object-counters.json',dict(before=counters_before,after=counters_after,
                     delta=[{k:after[k]-before[k] for k in after}
                            for before,after in zip(counters_before,counters_after)],
                     scope='Whole subprocess including initialization and validation; not timed regions alone'))
            require(r.returncode == 0, 'Benchmark failed: '+name)
            summary = out/(name+'-summary.json')
            subprocess.run(['python3', Path(__file__).with_name('summarize_capcxl_memory_bench.py'),
                '--results', out/(name+'.stdout'), '--journal', journal, '--output', summary], check=True)
            summaries[name] = json.loads(summary.read_text())
            print('PASS', name, flush=True)
        save('result.json', dict(passed=True, hardware='capcxl' in summaries, boot_id=boot, profile=profile,
             working_set_bytes=a.bytes, repeats=a.repeats, measurements=summaries, stages=records,
             ceu_after=preflight(), aer_files_unchanged=len(before), new_hardware_errors=False,
             permission_scope=scope, external_object_metadata_enabled=directory,
             scope='Single-thread kernels on the explicitly selected backend(s); '
                   'host permutation scratch excluded from timed regions.'))
        save('progress.json', dict(complete=True, passed=True, stages=records))
    except BaseException as e:
        save('progress.json', dict(complete=True, passed=False, error=str(e), stages=records))
        raise


if __name__ == '__main__':
    main()
