#!/usr/bin/env python3
"""Activate an isolated CapCXL stack on a supported 6787p kernel.

Never reboots, flashes, installs system modules, or onlines System RAM.
Fresh activation requires exclusive device ownership and overwrites 128 bytes.
--control-only stops before memory registration, policy writes and DAX binding.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
from contextlib import contextmanager
from capcxl_kernel_log import kernel_log_delta
from capcxl_hardware_profile import load_profile

KERNEL = '7.0.0-38-generic'
IMAGE = 'capcxl_spd_20261012_s10_agib023_450mhz.rbf'
RBF_SHA256 = '6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668'
BDF = '0000:3b:00.0'
HPA = 0x4080000000
SIZE = 2**32


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def read(path):
    return Path(path).read_text().strip()


@contextmanager
def deferred_dax_probe(dax, save):
    """Fence asynchronous udev/module probing before any memory registration.

    Restore only after the complete explicit activation succeeds. On failure
    leave probing disabled: restoring it could let kmem touch disarmed memory.
    """
    previous = read(dax/'drivers_autoprobe')
    require(previous in ('0', '1'), 'Unexpected DAX autoprobe state')
    save('defer-dax-probe-intent.json', dict(previous=previous,
         failure_policy='leave disabled until explicit recovery'))
    (dax/'drivers_autoprobe').write_text('0\n')
    require(read(dax/'drivers_autoprobe') == '0', 'Could not defer DAX probing')
    try:
        yield
    except BaseException:
        save('dax-probe-held-after-failure.json', dict(previous=previous, current=read(dax/'drivers_autoprobe')))
        raise
    else:
        (dax/'drivers_autoprobe').write_text(previous+'\n')
        save('restore-dax-probe.json', dict(restored=previous))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--stage', type=Path, default=Path('/root/capcxl-kernel7-20261012'))
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--image-evidence', type=Path, required=True)
    p.add_argument('--profile',type=Path,help='Reviewed image/capacity pins; default is the accepted 4 GiB image')
    p.add_argument('--control-only', action='store_true')
    p.add_argument('--kernel', choices=(KERNEL, '6.18.0-rc5-capcxl-lam-20261017'),
                   default=KERNEL, help='Exact release; all module identities must match')
    a = p.parse_args()
    kernel = a.kernel
    profile = load_profile(a.profile)
    IMAGE, RBF_SHA256 = profile["image"], profile["rbf_sha256"]
    HPA, SIZE = profile["hpa"], profile["capacity_bytes"]
    PAYLOAD = profile.get('payload_bytes', SIZE)
    object_directory = profile.get('abi', 2) == 3
    require(os.geteuid() == 0 and os.uname().release == kernel, 'Matching root/kernel required')
    boot = read('/proc/sys/kernel/random/boot_id')
    image = json.loads(a.image_evidence.read_text())
    require(image['boot_id'] == boot and image['card_serial'] == '9100125'
            and image['current_image'] == IMAGE and image['rbf_sha256'] == RBF_SHA256
            and image['current_image_verified'] and image['flash_sha256_verified']
            and image['fpga_configured_normal'], 'Current-boot BMC/image verification required')
    stage = a.stage.resolve()
    driver = stage/'driver'
    out = a.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)

    def save(name, value):
        with (out/name).open('w') as f:
            json.dump(value, f, indent=2)
            f.write('\n')
            f.flush()
            os.fsync(f.fileno())
        fd = os.open(out, os.O_RDONLY | os.O_DIRECTORY)
        os.fsync(fd)
        os.close(fd)

    def run(name, argv, timeout=60):
        argv = list(map(str, argv))
        save(name+'-intent.json', dict(argv=argv, time=time.time(), boot=boot))
        r = subprocess.run(argv, capture_output=True, text=True, timeout=timeout)
        save(name+'-result.json', dict(exit_code=r.returncode, stdout=r.stdout, stderr=r.stderr))
        print(name, r.returncode, (r.stdout if len(r.stdout) < 2000 else '[saved]'), r.stderr, flush=True)
        require(r.returncode == 0, name+' failed; inspect preserved evidence')
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        return r.stdout

    save('hardware-profile.json',profile)
    pf0 = Path('/sys/bus/pci/devices')/BDF
    for pf, cls in ((pf0, '0x050210'), (pf0.with_name('0000:3b:00.1'), '0x120000')):
        require({k: read(pf/k) for k in ('vendor','device','class','revision')} ==
                dict(vendor='0x8086', device='0x0ddb', **{'class':cls}, revision='0x03'),
                'Native PCI identity required')
    require(not Path('/sys/module/kmem').exists(), 'kmem is active')
    for line in read('/proc/iomem').splitlines():
        m = re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
        if m:
            lo, hi = (int(x,16) for x in m.groups())
            require(not (lo < HPA+SIZE and hi >= HPA), 'Target range overlaps System RAM')
    modules = {m:stage/'cxl'/(('core/' if m == 'cxl_core' else '')+m+'.ko')
               for m in ('cxl_core','cxl_port','cxl_pmem','cxl_acpi','cxl_mem')}
    modules['capcxl_memory'] = driver/'capcxl_memory.ko'
    versions = {}
    for m, f in modules.items():
        require(run('vermagic-'+m, ['modinfo','-F','vermagic',f]).split()[0] == kernel,
                'Module kernel mismatch: '+m)
        versions[m] = run('srcversion-'+m, ['modinfo','-F','srcversion',f]).strip()
        require(versions[m], 'Missing module source identity')
    save('modules.json', {m:dict(path=str(f), srcversion=versions[m],
         sha256=hashlib.sha256(f.read_bytes()).hexdigest()) for m,f in modules.items()})
    save('boot', dict(boot_id=boot, kernel=kernel, cmdline=read('/proc/cmdline'), image=image))

    def loaded(m):
        return Path('/sys/module',m).exists()

    def matching(m):
        return loaded(m) and read(Path('/sys/module')/m/'srcversion') == versions[m]

    def ceu():
        return json.loads((pf0/'ceu_check').read_text())

    def aer():
        counters = {str(f):f.read_text() for f in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        require(all(str(pf0/('aer_dev_'+kind)) in counters
                    for kind in ('correctable','nonfatal','fatal')), 'Missing PF0 AER counters')
        return counters

    def idle():
        require(not list(Path('/sys/bus/dax/devices').glob('*')), 'DAX already exists')
        require(not any(f.name.startswith(('mem','endpoint','region'))
                        for f in Path('/sys/bus/cxl/devices').glob('*')), 'CXL memory already exists')
        require(not list(Path('/dev/cxl').glob('*')), 'CXL memdev already exists')

    before = aer()
    save('aer-before.json', before)
    logs = run('dmesg-before',['dmesg','--time-format','raw'])

    def audit():
        after = aer()
        save('aer-after.json', after)
        require(before == after, 'AER counters changed')
        after_log = run('dmesg-after',['dmesg','--time-format','raw'])
        new = kernel_log_delta(logs, after_log)
        (out/'new-dmesg.log').write_text(new)
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
                              r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', new, re.I),
                'New kernel hardware/driver failure')

    if (pf0/'driver').exists():
        require((pf0/'driver').resolve().name == 'capcxl_memory', 'Unexpected bound driver')
        require(all(matching(m) for m in modules), 'Loaded modules differ from stage')
        if read('/sys/module/capcxl_memory/parameters/enable_memory') == 'Y':
            d = Path('/sys/bus/dax/devices/dax0.0')
            require(ceu()['state'] == 'ready' and (d/'driver').resolve().name == 'device_dax'
                    and int(read(d/'resource'),0) == HPA and int(read(d/'size'),0) == PAYLOAD
                    and int(read(d/'align'),0) == 2**21,
                    'Existing memory is not ready; do not reinitialize it')
            audit()
            save('state.json', dict(state='ALREADY_READY', boot_id=boot, ceu=ceu(),
                                   hardware_mutated=False, new_payload_test_performed=False))
            return
    else:
        idle()
        require(not any(loaded(m) for m in ('cxl_type2_accel','cxl_pci','dax_cxl')),
                'Unexpected PCI or DAX driver loaded')
        if any(loaded(m) and not matching(m) for m in modules):
            for m in modules:
                outsiders = {f.name for f in (Path('/sys/module')/m/'holders').glob('*')} - set(modules)
                require(not outsiders, 'External module users: '+str(outsiders))
            for m in ('cxl_acpi','cxl_pmem','cxl_mem','cxl_port','cxl_core'):
                if loaded(m):
                    idle()
                    run('unload-'+m,['rmmod',m])
        for m in ('cxl_core','cxl_port','cxl_pmem','cxl_acpi','cxl_mem'):
            if loaded(m):
                require(matching(m), 'Unmatched loaded module: '+m)
                continue
            params = ['capcxl_rch_uid=2','capcxl_vh_uid=3'] if m == 'cxl_acpi' else []
            run('load-'+m,['insmod',modules[m],*params])
        run('load-control',['insmod',modules['capcxl_memory'],'enable_memory=0','trace_probe=1'])
    require((pf0/'driver').resolve().name == 'capcxl_memory', 'Control probe did not bind')
    require(read('/sys/module/cxl_acpi/parameters/capcxl_rch_uid') == '2'
            and read('/sys/module/cxl_acpi/parameters/capcxl_vh_uid') == '3', 'Topology alias differs')
    if kernel.startswith('6.18.'):
        for name, value in (('rch_hpa_size', '0'), ('rch_force_ram_hpa_base', '0'),
                            ('rch_parent_uid', '-1')):
            require(read('/sys/module/cxl_acpi/parameters/'+name) == value,
                    'Legacy diagnostic topology override is active: '+name)
    status = json.loads(run('control-status',[driver/'capcxl-memory-ctl',BDF,'status',out/'control-mmio.jsonl']))
    save('control-ceu.json', ceu())
    require(status['hpa'] == HPA and status['size'] == SIZE
            and all(c['raw'] == 30 for c in status['ddr']), 'Unexpected decoder geometry / DDR state')
    audit()
    if a.control_only:
        save('state.json',dict(state='CONTROL_VALIDATED',boot_id=boot,ceu=ceu()))
        return
    idle()
    require(ceu()['state'] == 'disarmed', 'Disarm SAT/CEU under exclusive maintenance before registering memory')
    dax = Path('/sys/bus/dax')
    with deferred_dax_probe(dax, save):
        run('unload-control',['rmmod','capcxl_memory'])
        cxl = Path('/sys/bus/cxl')
        old_autoprobe = read(cxl/'drivers_autoprobe')
        save('defer-cxl-probe-intent.json',dict(previous=old_autoprobe))
        (cxl/'drivers_autoprobe').write_text('0\n')
        try:
            run('load-memory',['insmod',modules['capcxl_memory'],'enable_memory=1','trace_probe=1'])
            require((pf0/'driver').resolve().name == 'capcxl_memory', 'Memory probe did not bind')
            mems = list((cxl/'devices').glob('mem*'))
            require(len(mems) == 1, 'Expected one native memory device')
            mem = mems[0]
        finally:
            (cxl/'drivers_autoprobe').write_text(old_autoprobe+'\n')
        save('bind-cxl-mem-intent.json',dict(memdev=mem.name))
        (cxl/'drivers/cxl_mem/bind').write_text(mem.name+'\n')
        regions = list((cxl/'devices').glob('region*'))
        require(len(regions) == 1, 'Expected one hardware-backed CXL region')
        region = regions[0]
        require(read(region/'commit') == '1' and int(read(region/'resource'),0) == HPA
                and int(read(region/'size'),0) == SIZE, 'Region geometry/commit mismatch')
        save('region.json',dict(name=region.name,hpa=HPA,bytes=SIZE,commit=True))
        audit()
        # udev may already have loaded dax_cxl. Creation of an unbound DAX device
        # is harmless; automatic binding to kmem before the grant is not.
        run('settle-before-grant',['udevadm','settle','--timeout=30'])
        require(read(dax/'drivers_autoprobe') == '0', 'DAX probe fence changed')
        for candidate in (dax/'devices').glob('*'):
            require(not (candidate/'driver').exists(), 'DAX bound before authorization')
            require(int(read(candidate/'resource'),0) == HPA
                    and int(read(candidate/'size'),0) == SIZE, 'Unexpected early DAX device')
        save('early-dax-fenced.json', dict(autoprobe=read(dax/'drivers_autoprobe'),
             kmem_module_loaded=loaded('kmem'), dax_cxl_module_loaded=loaded('dax_cxl'),
             devices=[p.name for p in (dax/'devices').glob('*')], all_unbound=True,
             ceu=ceu()))
        if object_directory:
            run('object-init',[driver/'capcxl-memory-ctl',BDF,'object-init',out/'object-init-mmio.jsonl'],timeout=400)
        run('grant',[driver/'capcxl-memory-ctl',BDF,'grant',hex(HPA),hex(SIZE),out/'grant-mmio.jsonl'])
        require(ceu()['state'] == 'ready', 'CEU did not accept the grant')
        for m in ('device_dax','dax_cxl'):
            run('load-'+m,['modprobe',m])
        run('settle-dax-creation',['udevadm','settle','--timeout=30'])
        require(read(dax/'drivers_autoprobe') == '0', 'DAX probe fence changed')
        devices = list((dax/'devices').iterdir())
        require(len(devices) == 1, 'Expected one DAX device')
        d = devices[0]
        require(int(read(d/'resource'),0) == HPA and int(read(d/'size'),0) == SIZE
                and int(read(d/'align'),0) == 2**21,
                'DAX geometry mismatch')
        require(not (d/'driver').exists(), 'DAX was bound before explicit activation')
        if object_directory:
            # Keep the real 32 GiB DVSEC/HDM/CXL region. The dynamic DAX
            # allocator exposes only its aligned payload subextent; the
            # metadata tail remains guarded in RTL even against raw access.
            save('dax-payload-resize-intent.json',dict(device=d.name,raw_bytes=SIZE,payload_bytes=PAYLOAD))
            (d/'size').write_text(str(PAYLOAD)+'\n')
            require(int(read(d/'size'),0) == PAYLOAD and int(read(d/'resource'),0) == HPA,
                    'Payload-only DAX extent did not latch')
        # Retain the explicit no-kmem acceptance policy. Dynamic device_dax
        # already keeps vmemmap backing on host RAM; this attribute controls
        # the kmem path, not the device_dax allocation itself.
        save('dax-memmap-intent.json',dict(device=d.name,memmap_on_memory=0))
        (d/'memmap_on_memory').write_text('0\n')
        require(read(d/'memmap_on_memory') == '0', 'DAX metadata policy did not latch')
        # The DAX modalias can load kmem even while binding is fenced. Remove
        # only this unused module, after the event queue has drained.
        if loaded('kmem'):
            require(not list(Path('/sys/module/kmem/holders').glob('*'))
                    and all(not (x/'driver').exists() for x in devices),
                    'kmem has active users')
            run('unload-idle-kmem',['rmmod','kmem'])
        require(not loaded('kmem'), 'kmem must remain inactive')
        save('dax-bound.json',dict(device=d.name,hpa=HPA,bytes=PAYLOAD,raw_bytes=SIZE))
        # Retain raw host accounting around the explicit bind. These global
        # counters also include unrelated activity; a delta is not by itself
        # an attribution of all host RAM consumed by this DAX device.
        def host_memory_snapshot():
            return dict(time=time.time(), boot_id=boot,
                        meminfo=read('/proc/meminfo'), vmstat=read('/proc/vmstat'),
                        scope='Global host counters; attribution requires separate review')
        save('host-memory-before-dax-bind.json', host_memory_snapshot())
        (dax/'drivers/device_dax/new_id').write_text(d.name+'\n')
        if not (d/'driver').exists():
            (dax/'drivers/device_dax/bind').write_text(d.name+'\n')
        require((d/'driver').resolve().name == 'device_dax', 'DAX binding failed')
        save('host-memory-after-dax-bind.json', host_memory_snapshot())
        dev = '/dev/'+d.name
        require(subprocess.run(['fuser',dev],capture_output=True).returncode == 1, 'DAX is occupied')
        text = run('test-128',[driver/'capcxl-memory-test',dev,128,1,4,out/'test-128-journal.jsonl'])
        require('MEMORY_TEST_PASS' in text, 'First cachelines failed')
        audit()
        save('state.json',dict(state='FIRST_CACHELINES_PASS',boot_id=boot,kernel=kernel,
                              hpa=HPA,bytes=PAYLOAD,raw_bytes=SIZE,ceu=ceu(),image=image))
    print('CAPCXL_KERNEL7_FIRST_CACHELINES_PASS',flush=True)


if __name__ == '__main__':
    main()
