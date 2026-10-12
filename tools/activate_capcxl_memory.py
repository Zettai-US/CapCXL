"""Activate the verified 6787p CapCXL native-memory stack with SAT/CEU checks.

Requires the isolated 6.18.0-rc5 boot and matching staged CXL modules.
Registers the firmware route, grants policy, exposes devdax, then tests 128 bytes.
The evidence directory must be new. This command writes the first cachelines;
run on an exclusively owned test device. It does not online System RAM.
"""
from pathlib import Path
import argparse
import json
import mmap
import os
import re
import struct
import subprocess
import time

ap = argparse.ArgumentParser()
ap.add_argument('--evidence', required=True, type=Path)
ap.add_argument('--driver-dir', type=Path, default=Path('/root/capcxl-ddr-20261011/driver'))
args = ap.parse_args()
out = args.evidence
out.mkdir(exist_ok=False)
stage = Path('/root/capcxl-ddr-20261011')
kernel = Path('/home/victoryang00/cxl')
driver = args.driver_dir
cxl = Path('/sys/bus/cxl')
dax = Path('/sys/bus/dax')

def save(name, obj):
    with (out/name).open('w') as f:
        f.write(json.dumps(obj, indent=2)+'\n')
        f.flush()
        os.fsync(f.fileno())
    os.sync()

def run(label, argv, timeout=60):
    argv = list(map(str, argv))
    save(label+'-intent.json', dict(argv=argv, time=time.time()))
    r = subprocess.run(argv, text=True, capture_output=True, timeout=timeout)
    save(label+'-result.json', dict(rc=r.returncode, stdout=r.stdout, stderr=r.stderr))
    print(label, r.returncode, r.stdout, r.stderr, flush=True)
    if r.returncode:
        raise RuntimeError(label+' failed')
    return r.stdout

assert os.uname().release == '6.18.0-rc5'
pf0 = Path('/sys/bus/pci/devices/0000:3b:00.0')
# Repeating the activation command on a healthy device is read-only. Never
# revoke or reinitialize an application's live memory merely to reload it.
if (pf0/'driver').exists():
    assert (pf0/'driver').resolve().name == 'capcxl_memory'
    expected_version = subprocess.check_output(
        ['modinfo','-F','srcversion',str(driver/'capcxl_memory.ko')],text=True).strip()
    assert Path('/sys/module/capcxl_memory/srcversion').read_text().strip() == expected_version
    ceu = json.loads((pf0/'ceu_check').read_text())
    assert ceu['state'] == 'ready' and ceu['bytes'] == 2**32
    dev, = (dax/'devices').iterdir()
    assert (dev/'driver').resolve().name == 'device_dax'
    assert int((dev/'resource').read_text(),0) == ceu['hpa']
    assert int((dev/'size').read_text(),0) == ceu['bytes']
    assert (dev/'memmap_on_memory').read_text().strip() == '0'
    assert not Path('/sys/module/kmem').exists()
    save('state.json',dict(state='ALREADY_READY',boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),
         device=dev.name,ceu=ceu,new_payload_test_performed=False,hardware_mutated=False))
    print('CapCXL already ready; existing memory and grants retained')
    raise SystemExit(0)
assert not list((dax/'devices').iterdir())
for m in ('kmem', 'dax_cxl', 'capcxl_memory', 'cxl_type2_accel', 'cxl_pci'):
    assert not Path('/sys/module', m).exists(), m
save('boot', dict(boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),
                  cmdline=Path('/proc/cmdline').read_text()))
aer_before = {str(p): p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
# This CXL image advertises the AER extended capability on PF0 only. PF1 has
# no AER capability; retain every available endpoint/upstream counter while
# requiring all three PF0 error classes.
assert all('/sys/bus/pci/devices/0000:3b:00.0/aer_dev_'+kind in aer_before
           for kind in ('correctable','nonfatal','fatal')), 'Missing PF0 AER counters'
save('aer-before.json', aer_before)
dmesg_before = run('dmesg-before', ['dmesg', '--time-format', 'raw'])
base = ['python3', stage/'tools/load_capcxl_native.py', '--driver', driver/'capcxl_memory.ko',
        '--cxl-modules', stage/'kernel-cxl', '--trace-probe']
run('control-load', base+['--evidence', out/'control-load'])
status = json.loads(run('ddr-status', [driver/'capcxl-memory-ctl', '0000:3b:00.0',
                                      'status', out/'ddr-mmio.jsonl']))
assert status['status'] == 27 and all(c['raw'] == 30 for c in status['ddr'])
run('unload-control', ['rmmod', 'capcxl_memory'])
(cxl/'drivers_autoprobe').write_text('0\n')
run('memory-load', base+['--register-memory', '--evidence', out/'memory-load'])
(cxl/'drivers_autoprobe').write_text('1\n')
mem, = (cxl/'devices').glob('mem*')
save('cxl-mem-bind-intent.json', dict(memdev=mem.name))
if not (mem/'driver').exists():
    (cxl/'drivers/cxl_mem/bind').write_text(mem.name+'\n')
region, = (cxl/'devices').glob('region*')
assert (region/'commit').read_text().strip() == '1'
hpa = int((region/'resource').read_text(), 0)
size = int((region/'size').read_text(), 0)
assert size == 0x100000000 and hpa == status['hpa']
assert not list((dax/'devices').iterdir())
iomem = Path('/proc/iomem').read_text()
overlap = []
for line in iomem.splitlines():
    match = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : (.*)', line)
    if match:
        lo, hi = [int(x, 16) for x in match.groups()[:2]]
        if lo < hpa+size and hi >= hpa:
            overlap.append(line)
            assert match[3] != 'System RAM', line
fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
with mmap.mmap(fd, 4096, flags=mmap.MAP_SHARED, prot=mmap.PROT_READ, offset=0xa2bf1000) as mm:
    regs = {hex(x): struct.unpack_from('<I', mm, x)[0]
            for x in (0x800, 0x804, 0x810, 0x814, 0x818, 0x81c, 0x820, 0x824, 0x828)}
os.close(fd)
save('route.json', dict(hpa=hpa, size=size, iomem_overlap=overlap, host_hdm_registers=regs,
                       region=region.name, host_component_page='0xa2bf1000'))
assert regs['0x810'] | regs['0x814'] << 32 == hpa
assert regs['0x818'] | regs['0x81c'] << 32 == size
assert regs['0x820'] & (1 << 10)
grant = json.loads(run('grant', [driver/'capcxl-memory-ctl', '0000:3b:00.0', 'grant',
                               hex(hpa), hex(size), out/'grant-mmio.jsonl']))
assert grant['status'] == 26 and all(c['raw'] == 30 for c in grant['ddr'])
ceu = json.loads(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check').read_text())
save('ceu-check.json', ceu)
assert ceu['state'] == 'ready' and ceu['hpa'] == hpa and ceu['bytes'] == size
(dax/'drivers_autoprobe').write_text('0\n')
for m in ('device_dax', 'dax_cxl'):
    run('load-'+m, ['insmod', kernel/'drivers/dax'/f'{m}.ko'])
dev, = (dax/'devices').iterdir()
assert int((dev/'resource').read_text(), 0) == hpa
assert int((dev/'size').read_text(), 0) == size
assert not (dev/'driver').exists()
assert (dev/'memmap_on_memory').read_text().strip() == '0'
save('dax-bind-intent.json', dict(device=dev.name, memmap_on_memory=False))
(dax/'drivers/device_dax/new_id').write_text(dev.name+'\n')
if not (dev/'driver').exists():
    (dax/'drivers/device_dax/bind').write_text(dev.name+'\n')
assert (dev/'driver').resolve().name == 'device_dax'
assert Path('/dev', dev.name).exists()
assert subprocess.run(['fuser', '/dev/'+dev.name], capture_output=True).returncode == 1
save('dax-bound.json', dict(device=dev.name, hpa=hpa, bytes=size))
# Observe memory before this program's first write. Firmware may already have
# written after FPGA initialization; this cannot verify hardware zeroing.
# Mapping the required DAX alignment does not imply reading that whole range.
save('initial-cachelines-intent.json', dict(device=dev.name, read_bytes=128))
fd = os.open('/dev/'+dev.name, os.O_RDONLY)
try:
    with mmap.mmap(fd, int((dev/'align').read_text(), 0), flags=mmap.MAP_SHARED,
                   prot=mmap.PROT_READ, offset=0) as mm:
        initial = bytes(mm[:128])
finally:
    os.close(fd)
save('initial-cachelines.json', dict(read_bytes=len(initial), hex=initial.hex(),
                                    all_zero=not any(initial), hardware=True,
                                    scope='Observation before first test write; not a correctness pass'))
run('test-128', [driver/'capcxl-memory-test', '/dev/'+dev.name, '128', '1', '4',
                 out/'test-128-journal.jsonl'])
aer_after = {str(p): p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
save('aer-after.json', aer_after)
assert aer_before == aer_after, 'AER counters changed during registration/first cachelines'
dmesg_after = run('dmesg-after', ['dmesg', '--time-format', 'raw'])
assert dmesg_after.startswith(dmesg_before), 'Kernel log rotated; review separately'
assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|CXL.*error',
                     dmesg_after[len(dmesg_before):], re.IGNORECASE), 'New hardware error during bring-up'
save('state.json', dict(state='FIRST_CACHELINES_PASS', hpa=hpa, bytes=size))
