#!/usr/bin/env python3
"""Hardware ABI-3 policy/cache acceptance without issuing denied CPU loads.

Requires a reviewed image and current-boot first-cacheline activation. All
clients must be stopped and dirty CPU data flushed before invoking this tool.
The parent retains the policy lock across every child command and data test.
On failure admission is left paused whenever the CSR path remains responsive.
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

from activate_capcxl_kernel7 import BDF, KERNEL, read, require
from capcxl_hardware_profile import load_profile
from capcxl_kernel_log import kernel_log_delta


def crc31(value):
    crc = 0
    for bit in range(96, -1, -1):
        feedback = (crc >> 30) ^ ((value >> bit) & 1)
        crc = (crc << 1) & 0x7fffffff
        if feedback:
            crc ^= 0x04c11db7
    return crc


def decode_record(low, high, index):
    value = low | (high << 64)
    require(value & ((1 << 25)-1) == index, 'Metadata object tag mismatch')
    require(value >> 97 == crc31(value & ((1 << 97)-1)), 'Metadata CRC mismatch')
    return dict(valid=(value >> 25) & 1, rights=(value >> 26) & 3,
        host=(value >> 28) & 65535, lower=(value >> 44) & 1023,
        upper=(value >> 54) & 2047, generation=(value >> 65) & 0xffffffff)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--profile', type=Path, required=True)
    p.add_argument('--activation', type=Path, required=True)
    p.add_argument('--driver-dir', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    profile = load_profile(a.profile)
    require(profile.get('abi') == 3, 'An explicitly reviewed ABI-3 image is required')
    require(os.geteuid() == 0 and os.uname().release == KERNEL, 'Matching root/kernel required')
    boot = read('/proc/sys/kernel/random/boot_id')
    active = json.loads((a.activation/'state.json').read_text())
    require(active['state'] == 'FIRST_CACHELINES_PASS' and active['boot_id'] == boot
            and active['image']['rbf_sha256'] == profile['rbf_sha256'], 'Current-boot activation differs')
    require(json.loads((a.activation/'hardware-profile.json').read_text()) == profile,
            'Activation profile differs')
    modules = json.loads((a.activation/'modules.json').read_text())
    driver = a.driver_dir.resolve()
    require(Path(modules['capcxl_memory']['path']) == driver/'capcxl_memory.ko', 'Driver stage differs')
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    pf = Path('/sys/bus/pci/devices')/BDF
    dax = Path('/sys/bus/dax/devices/dax0.0')
    lock = open('/run/lock/capcxl-'+BDF+'.lock', 'a')
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    env = dict(os.environ, CAPCXL_POLICY_LOCK_FD=str(lock.fileno()))
    stages, serial = [], 0

    def save(name, value):
        with (out/name).open('w') as f:
            json.dump(value,f,indent=2); f.write('\n'); f.flush(); os.fsync(f.fileno())

    def preflight(ready=False):
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        require((pf/'driver').resolve().name == 'capcxl_memory', 'Driver changed')
        require((dax/'driver').resolve().name == 'device_dax'
                and int(read(dax/'size'),0) == profile['payload_bytes']
                and int(read(dax/'resource'),0) == profile['hpa']
                and int(read(dax/'align'),0) == 2**21
                and read(dax/'memmap_on_memory') == '0', 'Wrong payload DAX mapping')
        require(not Path('/sys/module/kmem').exists(), 'kmem must remain absent')
        require(subprocess.run(['fuser','/dev/dax0.0'],capture_output=True).returncode == 1,
                'DAX has active users; stop and flush clients first')
        for name, evidence in modules.items():
            require(read(Path('/sys/module')/name/'srcversion') == evidence['srcversion']
                    and hashlib.sha256(Path(evidence['path']).read_bytes()).hexdigest() == evidence['sha256'],
                    'Module evidence changed: '+name)
        c = json.loads(read(pf/'ceu_check'))
        require(c['abi'] == 3 and c['scope'] == 'object_directory'
                and c['bytes'] == profile['payload_bytes'] and c['raw_bytes'] == profile['capacity_bytes']
                and c['hdm_bytes'] == profile['capacity_bytes'] and c['hpa'] == profile['hpa']
                and c['retired_dpa_page'] == 0x53fac7000 and c['spare_dpa_page'] == 0x7fffff000
                and c['state'] in (('ready',) if ready else ('ready','paused')), 'Object CEU not qualified')
        return c

    def aer():
        data = {str(f):f.read_text() for f in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        require(all(str(pf/('aer_dev_'+s)) in data for s in ['correctable','nonfatal','fatal']),
                'Missing endpoint AER counters')
        return data

    def control(command, *args):
        nonlocal serial
        preflight()
        serial += 1
        name = f'{serial:03d}-{command}'
        argv = list(map(str,[driver/'capcxl-memory-ctl',BDF,command,*args,out/(name+'.jsonl')]))
        save(name+'-intent.json',dict(argv=argv,boot_id=boot))
        start = time.monotonic()
        with (out/(name+'.stdout')).open('w') as so, (out/(name+'.stderr')).open('w') as se:
            result = subprocess.run(argv,env=env,pass_fds=[lock.fileno()],stdout=so,stderr=se,timeout=400)
        require(result.returncode == 0, 'Control failed: '+name)
        status = json.loads((out/(name+'.stdout')).read_text())
        require(status['abi'] == 3 and status['object_status'] == 6, 'Object command returned a fault')
        stages.append(dict(name=name,seconds=time.monotonic()-start,status=status))
        save('progress.json',dict(complete=False,stages=stages))
        return status

    def probe(index, host, write, offset, allow):
        value = control('object-check',index,host,write,offset)
        require(value['object_readback'] == [int(allow),0,int(allow),0], 'Wrong hardware probe decision')
        return value

    def delta(after, before, field):
        return [a[field]-b[field] for a,b in zip(after['object_counters'],before['object_counters'])]

    before = aer(); before_log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
    save('aer-before.json',before); (out/'dmesg-before.log').write_text(before_log)
    save('hardware-profile.json',profile)
    save('metadata.json',dict(boot_id=boot,image=active['image'],modules=modules,
         initial_ceu=preflight(ready=True),kernel=KERNEL,
         source_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
         binaries={n:hashlib.sha256((driver/n).read_bytes()).hexdigest() for n in
                   ['capcxl-memory-ctl','capcxl-memory-test','capcxl-ring-cell-test']}))

    def audit():
        after = aer(); save('aer-after.json',after)
        require(after == before,'AER changed')
        after_log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
        (out/'dmesg-after.log').write_text(after_log)
        change = kernel_log_delta(before_log,after_log); (out/'new-dmesg.log').write_text(change)
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
            r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',change,re.I),
            'New hardware/driver failure')

    try:
        objects = [0, 0x53fac7000 >> 10, profile['payload_bytes']//1024-1]
        for index in objects:
            initial = control('object-read',index)
            raw = initial['object_readback']
            require(raw[:2] == raw[2:],'Replicas disagree')
            old = decode_record(*raw[:2],index)
            require(old['valid'] == 1 and old['rights'] == 3 and old['host'] == 1
                    and old['lower'] == 0 and old['upper'] == 1024
                    and 0 < old['generation'] < 0xfffffff0, 'Expected an unrestricted initial benchmark slot')
            first = probe(index,1,0,0,True)
            require(delta(first,initial,'misses') == [1,1] and delta(first,initial,'fills') == [1,1],
                    'Cold hardware probe did not demand-fill both replicas')
            hit = probe(index,1,1,0,True)
            require(delta(hit,first,'hits') == [1,1] and delta(hit,first,'misses') == [0,0],
                    'Warm hardware probe did not hit both caches')
            for step, (host, rights, lower, upper, probes) in enumerate([
                (1,0,0,1024,[(1,0,0,False),(1,1,0,False)]),
                (1,1,0,1024,[(1,0,0,True),(1,1,0,False)]),
                (1,2,0,1024,[(1,0,0,False),(1,1,0,True)]),
                (2,3,0,1024,[(1,0,0,False),(2,0,0,True)]),
                (1,3,128,256,[(1,0,0,False),(1,0,128,True),(1,1,192,True),(1,0,256,False)])],1):
                changed = control('object-set',index,host,rights,lower,upper,old['generation']+step)
                require(delta(changed,hit,'invalidations') == [1,1], 'Update did not invalidate both replicas')
                for host_id,wr,offset,allowed in probes:
                    hit = probe(index,host_id,wr,offset,allowed)
                require(delta(hit,changed,'misses') == [1,1] and delta(hit,changed,'fills') == [1,1],
                        'Updated record did not refill exactly once per replica')
            control('object-set',index,1,3,0,1024,old['generation']+6)
            probe(index,1,0,0,True); probe(index,1,1,960,True)
            restored = control('object-read',index)
            record = decode_record(*restored['object_readback'][:2],index)
            require(record == dict(old,generation=old['generation']+6),'Failed to restore rights/bounds with a fresh version')
            audit()
        # Four neighboring slots share one metadata line; slot 128 conflicts
        # with slot 0 in a 32-line direct-mapped cache. Exercise both replicas.
        previous = control('object-invalidate')
        for index, hit_expected in [(0,False),(1,True),(128,False),(0,False),(3,True)]:
            observed = probe(index,1,0,0,True)
            require(delta(observed,previous,'hits') == [int(hit_expected)]*2
                    and delta(observed,previous,'misses') == [int(not hit_expected)]*2
                    and delta(observed,previous,'fills') == [int(not hit_expected)]*2,
                    'Metadata line sharing or conflicting full tags failed')
            previous = observed
        invalidated = control('object-invalidate')
        require(delta(invalidated,previous,'invalidations') == [1,1], 'Explicit invalidation failed')
        cold = probe(0,1,0,0,True)
        require(delta(cold,invalidated,'misses') == [1,1], 'Explicit invalidation retained stale cache state')
        control('object-invalidate'); control('resume'); preflight(ready=True)
        for name, argv in [
            ('allowed-payload',[driver/'capcxl-memory-test','/dev/dax0.0',2**21,1,4,out/'payload.jsonl']),
            ('quarantined-page',[driver/'capcxl-ring-cell-test','/dev/dax0.0',profile['payload_bytes'],
                                 22543102464,10000,out/'quarantine.jsonl'])]:
            preflight(ready=True)
            with (out/(name+'.stdout')).open('w') as so,(out/(name+'.stderr')).open('w') as se:
                r = subprocess.run(list(map(str,['numactl','--membind=0','--physcpubind=2',*argv])),
                                   stdout=so,stderr=se,timeout=600)
            require(r.returncode == 0,'Allowed payload test failed: '+name)
            stages.append(dict(name=name,passed=True)); audit()
        save('result.json',dict(passed=True,hardware=True,boot_id=boot,profile=profile,objects=objects,
             stages=stages,final_ceu=preflight(ready=True),aer_files_unchanged=len(before),
             scope='Safe privileged hardware policy probes use the real metadata DDR/cache/check path; '
                   'denied CPU loads are not issued. Allowed payload and quarantined-page writes are checked. '
                   'Requires cooperative host quiescence; no pointer-generation or per-process identity claim.'))
        save('progress.json',dict(complete=True,passed=True,stages=stages))
        print('CAPCXL_OBJECT_DIRECTORY_HARDWARE_PASS',flush=True)
    except BaseException as e:
        save('progress.json',dict(complete=True,passed=False,error=str(e),stages=stages))
        # Do not attempt a policy rollback after uncertain DDR state. Preserve
        # failed records and prevent new payload admission if CSR is responsive.
        with (out/'failure-pause.log').open('w') as f:
            subprocess.run([str(driver/'capcxl-memory-ctl'),BDF,'pause',str(out/'failure-pause.jsonl')],
                           env=env,pass_fds=[lock.fileno()],stdout=f,stderr=subprocess.STDOUT,timeout=15)
        raise


if __name__ == '__main__':
    main()
