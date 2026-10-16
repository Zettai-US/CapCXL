#!/usr/bin/env python3
"""Run allocator correctness and paired application workloads on accepted CapCXL.

Destructive to the exclusively owned device-DAX allocator region. Requires
same-boot native-memory acceptance and a ready driver CEU audit. No flashing,
driver reload, policy changes, or System RAM onlining is performed here.
"""
import argparse
from datetime import datetime, timezone
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import statistics
import subprocess
import time
from capcxl_kernel_log import kernel_log_delta
from capcxl_hardware_profile import load_profile


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--bin-dir', type=Path, required=True)
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--native-acceptance', type=Path, required=True)
    ap.add_argument('--profile', type=Path)
    ap.add_argument('--device', default='/dev/dax0.0')
    ap.add_argument('--repeats', type=int, default=7)
    args = ap.parse_args()
    assert 3 <= args.repeats <= 31
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = args.bin_dir.resolve()
    boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
    accepted = json.loads(args.native_acceptance.read_text())
    profile = load_profile(args.profile)
    size = profile.get('payload_bytes',profile['capacity_bytes'])
    scope = 'object_directory' if profile.get('abi',2) == 3 else 'context_range'
    assert accepted.get('profile', load_profile()) == profile
    assert accepted['passed'] and accepted['hardware'] and accepted['native_capcxl_memory']
    assert accepted['image']['boot_id'] == boot
    assert accepted['correctness_capacity_bytes'] == size
    assert accepted['image']['rbf_sha256'] == profile['rbf_sha256']
    manifest = json.loads((binary/'manifest.json').read_text())
    assert manifest['commit'] == 'ce7f071895f76106c6a88d5cdca42640cd7f9986'
    for name, digest in manifest['binary_sha256'].items():
        assert hashlib.sha256((binary/name).read_bytes()).hexdigest() == digest
    device = Path(args.device)
    assert device.parent == Path('/dev') and re.fullmatch(r'dax[0-9]+\.[0-9]+', device.name)
    dax = Path('/sys/bus/dax/devices')/device.name
    assert (dax/'driver').resolve().name == 'device_dax'
    assert int((dax/'size').read_text(), 0) == size
    assert int((dax/'align').read_text(), 0) == 2**21
    assert (dax/'memmap_on_memory').read_text().strip() == '0'
    assert not Path('/sys/module/kmem').exists()
    hpa = int((dax/'resource').read_text(), 0)
    assert hpa == profile['hpa']
    for line in Path('/proc/iomem').read_text().splitlines():
        m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM$',line)
        if m:
            lo,hi = (int(x,16) for x in m.groups())
            assert not (lo < hpa+size and hi >= hpa)
    assert subprocess.run(['fuser',str(device)],capture_output=True).returncode == 1
    policy_lock = open('/run/lock/capcxl-0000:3b:00.0.lock','a')
    fcntl.flock(policy_lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    device_lock = open(device,'rb',buffering=0)
    fcntl.flock(device_lock,fcntl.LOCK_EX|fcntl.LOCK_NB)

    def save(name,data):
        with (out/name).open('w') as f:
            json.dump(data,f,indent=2); f.write('\n'); f.flush(); os.fsync(f.fileno())

    def snapshot():
        assert Path('/proc/sys/kernel/random/boot_id').read_text().strip() == boot
        p = Path('/sys/bus/pci/devices/0000:3b:00.0')
        assert (p/'driver').resolve().name == 'capcxl_memory'
        state = json.loads((p/'ceu_check').read_text())
        assert state['state'] == 'ready' and state['scope'] == scope
        assert state['abi'] == profile.get('abi',2)
        if state['abi'] == 3:
            assert state['raw_bytes'] == profile['capacity_bytes']
            assert state['hdm_bytes'] == profile['capacity_bytes'] and state['object_status'] == 6
        assert state['hpa'] == hpa and state['bytes'] == size and state['sat_live'] == 1
        return state

    def aer():
        result = {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        assert all('/sys/bus/pci/devices/0000:3b:00.0/aer_dev_'+kind in result
                   for kind in ('correctable','nonfatal','fatal'))
        return result

    logs = []
    def run(label,argv,env=None,timeout=180):
        argv = list(map(str,argv))
        save(label+'-intent.json',dict(utc=datetime.now(timezone.utc).isoformat(),argv=argv,
                                    ceu=snapshot(),env_overrides=env or {}))
        started = time.monotonic()
        p = subprocess.Popen(argv,env=dict(os.environ,**(env or {})),stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE,text=True,start_new_session=True)
        try:
            stdout,stderr = p.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid,signal.SIGKILL)
            stdout,stderr = p.communicate()
            (out/(label+'.stdout')).write_text(stdout)
            (out/(label+'.stderr')).write_text(stderr)
            raise RuntimeError(label+' timed out; dependent tests stopped')
        (out/(label+'.stdout')).write_text(stdout)
        (out/(label+'.stderr')).write_text(stderr)
        record = dict(label=label,exit_code=p.returncode,wall_seconds=time.monotonic()-started)
        logs.append(record); save('progress.json',dict(completed=logs))
        print(label, 'PASS' if p.returncode == 0 else 'FAIL', flush=True)
        assert p.returncode == 0, label+' failed; inspect preserved output'
        return stdout

    before_aer = aer()
    before_log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
    save('aer-before.json',before_aer)
    (out/'dmesg-before.log').write_text(before_log)
    (out/'lscpu.json').write_text(subprocess.check_output(['lscpu','-J'],text=True))
    save('start.json',dict(boot_id=boot,device=str(device),hpa=hpa,bytes=size,profile=profile,
         image=accepted['image'],ceu=snapshot(),manifest=manifest,
         driver_srcversion=Path('/sys/module/capcxl_memory/srcversion').read_text().strip(),
         allocator_scope='single host, exclusively owned devdax; fork test is two processes, not two physical hosts'))
    for name in ('basic','bounds','cap','cpp','multihost','resize'):
        for backend in ('posix','dax'):
            env = {'CAPCXL_TEST_PREFIX':f'capcxl_{os.getpid()}_{name}'}
            if backend == 'dax': env['CAPCXL_TEST_DAX'] = str(device)
            text = run(backend+'-test-'+name,[binary/('test_'+name)],env)
            assert 'PASS' in text and 'FAIL' not in text
    measurements = []
    for workload in ('hot','scan'):
        for backend in ('posix','dax'):
            target = device if backend == 'dax' else '/capcxl_bench_'+str(os.getpid())
            text = run(backend+'-'+workload,
                       ['numactl','--physcpubind=2','--membind=0',binary/'allocator-bench',
                        backend,target,workload,args.repeats],timeout=600)
            rows = [json.loads(line) for line in text.splitlines()]
            assert len(rows) == args.repeats*3
            assert all(r['cpu'] == 2 and r['ns'] > 0 for r in rows)
            assert len({r['checksum'] for r in rows}) == 1
            measurements.extend(rows)
    after_aer = aer()
    after_log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
    save('aer-after.json',after_aer)
    (out/'dmesg-after.log').write_text(after_log)
    assert before_aer == after_aer, 'AER changed during application tests'
    assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|CXL.*error|WARNING:|BUG:|Oops:',
                         kernel_log_delta(before_log, after_log),re.I)
    summaries = []
    for workload in ('hot','scan'):
        med = {}
        for backend in ('posix','dax'):
            for mode in ('offset_check_each','cap_check_each','cap_borrow_phase'):
                values = [r['ns'] for r in measurements
                          if (r['workload'],r['backend'],r['mode']) == (workload,backend,mode)]
                med[backend,mode] = statistics.median(values)
                summaries.append(dict(workload=workload,backend=backend,mode=mode,
                                      median_ns=statistics.median(values),min_ns=min(values),max_ns=max(values)))
        for row in summaries:
            if row['workload'] != workload: continue
            row['capcxl_vs_dram_time_ratio'] = med['dax',row['mode']] / med['posix',row['mode']]
            row['cap_check_vs_this_mode_speedup'] = med[row['backend'],'cap_check_each'] / row['median_ns']
    save('result.json',dict(passed=True,hardware=True,boot_id=boot,image=accepted['image'],profile=profile,
         test_suites=logs,measurements=measurements,summary=summaries,ceu_after=snapshot(),
         aer_files_unchanged=len(before_aer),new_hardware_errors=False,
         capability_hardware_offload_speedup_measured=False,
         notes=['Both DAX API variants retain hardware SAT/CEU and upstream object checks.',
                'Borrow is an application optimization under a shared mutation lock, including validation setup.',
                'No speedup for equivalent per-object hardware offload is claimed: current RTL enforces one context.',
                'Scan reads one 8-byte word per 64-byte line across 256 MiB of payload.',
                'Hot performs 2097152 object reads in cache; it is not a DDR bandwidth benchmark.',
                'All results are on one physical host.']))
    print('CAPCXL_ALLOCATOR_CORRECTNESS_AND_WORKLOADS_PASS',flush=True)


if __name__ == '__main__':
    main()
