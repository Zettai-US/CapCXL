#!/usr/bin/env python3
"""Destructive full-capacity and paired-kernel acceptance after Kernel 7 activation."""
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
    p.add_argument('--driver-dir', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--profile',type=Path,help='Must match the activation profile')
    a = p.parse_args()
    profile = load_profile(a.profile)
    HPA, SIZE, RBF_SHA256 = profile['hpa'],profile.get('payload_bytes',profile['capacity_bytes']),profile['rbf_sha256']
    expected_scope = 'object_directory' if profile.get('abi',2) == 3 else 'context_range'
    # ABI 3's first adapter serializes payload transactions per stripe. Four
    # complete read/write patterns at 31 GiB can exceed the older 30-minute
    # budget without being hung; keep a bounded, explicitly recorded budget.
    stage_timeout = 18000 if profile.get('abi',2) == 3 else 1800
    active_profile = a.activation/'hardware-profile.json'
    require((json.loads(active_profile.read_text()) if active_profile.exists() else load_profile()) == profile,
            'Activation and acceptance profiles differ')
    require(os.geteuid() == 0 and os.uname().release == KERNEL, 'Matching root/kernel required')
    boot = read('/proc/sys/kernel/random/boot_id')
    activation = json.loads((a.activation/'state.json').read_text())
    require(activation['state'] == 'FIRST_CACHELINES_PASS' and activation['boot_id'] == boot,
            'Current-boot first-cacheline acceptance required')
    image = activation['image']
    require(image['boot_id'] == boot and image['rbf_sha256'] == RBF_SHA256,
            'Image evidence does not match this boot/profile')
    module_evidence = json.loads((a.activation/'modules.json').read_text())
    for m, record in module_evidence.items():
        require(read(Path('/sys/module')/m/'srcversion') == record['srcversion'],
                'Loaded module changed: '+m)
        require(hashlib.sha256(Path(record['path']).read_bytes()).hexdigest() == record['sha256'],
                'Staged module changed: '+m)
    driver = a.driver_dir.resolve()
    require(driver/'capcxl_memory.ko' == Path(module_evidence['capcxl_memory']['path']),
            'Driver directory differs from activated build')
    out = a.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    policy_lock = open('/run/lock/capcxl-'+BDF+'.lock','a')
    fcntl.flock(policy_lock,fcntl.LOCK_EX | fcntl.LOCK_NB)
    dax = Path('/sys/bus/dax/devices/dax0.0')
    pf0 = Path('/sys/bus/pci/devices')/BDF

    def save(name, value):
        with (out/name).open('w') as f:
            json.dump(value,f,indent=2); f.write('\n'); f.flush(); os.fsync(f.fileno())

    def preflight():
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        require((pf0/'driver').resolve().name == 'capcxl_memory', 'Driver changed')
        c = json.loads(read(pf0/'ceu_check'))
        require(c['state'] == 'ready' and c['hpa'] == HPA and c['bytes'] == SIZE
                and c['sat_live'] == 1 and c['scope'] == expected_scope, 'CEU not ready')
        require((dax/'driver').resolve().name == 'device_dax'
                and int(read(dax/'resource'),0) == HPA and int(read(dax/'size'),0) == SIZE
                and int(read(dax/'align'),0) == 2**21
                and read(dax/'memmap_on_memory') == '0', 'Unexpected DAX mapping')
        require(not Path('/sys/module/kmem').exists(), 'kmem is active')
        require(subprocess.run(['fuser','/dev/dax0.0'],capture_output=True).returncode == 1,
                'DAX device is occupied')
        for line in read('/proc/iomem').splitlines():
            m = re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM',line)
            if m:
                lo,hi = (int(v,16) for v in m.groups())
                require(not (lo < HPA+SIZE and hi >= HPA), 'System RAM overlap')
        return c

    def aer():
        values = {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        require(all(str(pf0/('aer_dev_'+k)) in values for k in ('correctable','nonfatal','fatal')),
                'Missing PF0 AER counters')
        return values

    save('hardware-profile.json',profile)
    before = aer()
    log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
    save('aer-before.json',before)
    (out/'dmesg-before.log').write_text(log)
    records = []

    def audit():
        current = aer()
        save('aer-after.json',current)
        require(current == before, 'AER counters changed')
        current_log = subprocess.check_output(['dmesg','--time-format','raw'],text=True)
        (out/'dmesg-after.log').write_text(current_log)
        new = kernel_log_delta(log,current_log)
        (out/'new-dmesg.log').write_text(new)
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
                              r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',new,re.I),
                'New hardware/driver error')

    def run(name, argv):
        argv = list(map(str,argv))
        save(name+'-intent.json',dict(argv=argv,ceu=preflight(),boot=boot,timeout_seconds=stage_timeout))
        start = time.monotonic()
        with (out/(name+'.stdout')).open('w') as so, (out/(name+'.stderr')).open('w') as se:
            r = subprocess.run(argv,stdout=so,stderr=se,timeout=stage_timeout)
        record = dict(name=name,returncode=r.returncode,seconds=time.monotonic()-start)
        records.append(record)
        save('progress.json',dict(complete=False,stages=records))
        print(name,record,flush=True)
        require(r.returncode == 0, 'Test failed: '+name)
        preflight()
        audit()
        return (out/(name+'.stdout')).read_text()

    save('metadata.json',dict(boot_id=boot,kernel=KERNEL,image=image,ceu=preflight(),
         modules=module_evidence,cpu=2,numa_node=0,benchmark_bytes=2**30,repeats=5,
         seed=20261011,governor=read('/sys/devices/system/cpu/cpu2/cpufreq/scaling_governor'),
         binaries={f.name:hashlib.sha256(f.read_bytes()).hexdigest()
                   for f in (driver/'capcxl-memory-test',driver/'capcxl-memory-bench')}))
    sizes = [(2**21,1),(2**28,1),(2**30,4)] + [(2**power,4) for power in range(32,SIZE.bit_length())]
    sizes = [(n,t) for n,t in sizes if n <= SIZE]
    if sizes[-1][0] != SIZE:
        sizes.append((SIZE,4))
    for size, threads in sizes:
        name = 'correctness-'+str(size)
        journal = out/(name+'.jsonl')
        text = run(name,['numactl','--membind=0','--physcpubind=2-5',
                        driver/'capcxl-memory-test','/dev/dax0.0',size,threads,4,journal])
        events = [json.loads(line) for line in journal.read_text().splitlines()]
        subword_ranges = [(e['begin'],e['end']) for e in events if e['event'] == 'SUBWORD_PASS']
        required_ranges = [(0,128)] + [(2**bit-64,2**bit+64)
                          for bit in range(20,size.bit_length()) if 2**bit <= size-64] + [(size-128,size)]
        require(f'MEMORY_TEST_PASS bytes={size} threads={threads} passes=4' in text
                and events[-1]['event'] == 'MEMORY_TEST_PASS'
                and not any(e['event'] == 'MISMATCH' for e in events)
                and subword_ranges == required_ranges, 'Incomplete memory validation')
        records[-1]['subword_ranges'] = subword_ranges
    summaries = {}
    for backend,target in (('capcxl','/dev/dax0.0'),('ordinary-dram','--dram')):
        journal = out/(backend+'-journal.jsonl')
        run(backend,['numactl','--membind=0','--physcpubind=2',
                     driver/'capcxl-memory-bench',target,2**30,5,2,20261011,journal])
        summary = out/(backend+'-summary.json')
        subprocess.run(['python3',Path(__file__).with_name('summarize_capcxl_memory_bench.py'),
                        '--results',out/(backend+'.stdout'),'--journal',journal,'--output',summary],check=True)
        summaries[backend] = json.loads(summary.read_text())
    audit()
    save('result.json',dict(passed=True,hardware=True,native_capcxl_memory=True,
         boot_id=boot,kernel=KERNEL,image=image,profile=profile,correctness_capacity_bytes=SIZE,
         passes=4,subword_neighbors_checked=True,measurements=summaries,stages=records,
         ceu_after=preflight(),aer_files_unchanged=len(before),new_hardware_errors=False,
         scope='Current-boot laboratory acceptance; single-thread 1 GiB kernels, five repeats; '
               'not peak bandwidth, per-access tail latency, coldboot validation or vendor signoff.'))
    save('progress.json',dict(complete=True,passed=True,stages=records))
    print('CAPCXL_KERNEL7_FULL_MEMORY_PASS',flush=True)


if __name__ == '__main__':
    main()
