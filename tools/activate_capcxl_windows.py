#!/usr/bin/env python3
"""Activate a reviewed ABI-4 card on 6.18-rc5, keeping direct DAX unbound.

Requires a fresh, exclusively owned card and current-boot image verification.
Does not flash, reboot, install modules system-wide, or online memory. The
native test overwrites the initial granted backing pages. DAX autoprobing
stays disabled while windows are in use, including after an interrupted run.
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

from capcxl_kernel_log import kernel_log_delta

KERNEL = '6.18.0-rc5-capcxl-lam-20261017'
BDF = '0000:3b:00.0'


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def read(path):
    return Path(path).read_text().strip()


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def profile(path):
    p = json.loads(Path(path).read_text())
    require(p.get('schema') == 1 and p.get('abi') == 4 and
            p.get('controlled_lab_review') is True and p.get('card_serial') == '9100125',
            'Reviewed ABI-4 profile required')
    require(p.get('native_transport_contract') == 'trusted-kernel-uc-mapping-windows',
            'Wrong transport contract')
    require(p.get('capacity_bytes') == 2**35 and p.get('payload_bytes') == 33317453824,
            'Wrong physical/payload geometry')
    require(type(p.get('hpa')) is int and 0 < p['hpa'] < 2**52-2**35 and p['hpa'] % 2**28 == 0,
            'Invalid HPA window')
    require(re.fullmatch(r'[A-Za-z0-9_.-]+\.rbf',p.get('image','')) and
            re.fullmatch(r'[0-9a-f]{64}',p.get('rbf_sha256','')), 'Missing image identity')
    return p


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ['stage','profile','image-evidence','evidence']:
        parser.add_argument('--'+name, type=Path, required=True)
    a = parser.parse_args()
    require(os.geteuid() == 0 and os.uname().release == KERNEL, 'Exact root/kernel required')
    p = profile(a.profile)
    boot = read('/proc/sys/kernel/random/boot_id')
    image = json.loads(a.image_evidence.read_text())
    require(image['boot_id'] == boot and image['card_serial'] == p['card_serial'] and
            image['current_image'] == p['image'] and image['rbf_sha256'] == p['rbf_sha256'] and
            image['current_image_verified'] and image['flash_sha256_verified'] and
            image['fpga_configured_normal'], 'Current-boot BMC image verification required')
    require('CONFIG_ADDRESS_MASKING=y' in read('/boot/config-'+KERNEL), 'LAM kernel required')
    require(not Path('/sys/module/kmem').exists() and not Path('/sys/module/capcxl_windows').exists(),
            'Memory or window driver already active')
    pf = Path('/sys/bus/pci/devices')/BDF
    for dev, cls in [(pf,'0x050210'),(pf.with_name('0000:3b:00.1'),'0x120000')]:
        require({k:read(dev/k) for k in ['vendor','device','class','revision']} ==
                dict(vendor='0x8086',device='0x0ddb',revision='0x03',**{'class':cls}),
                'Native PCI identity required before MMIO')
    require(not (pf/'driver').exists(), 'Fresh unbound PF0 required')
    for line in read('/proc/iomem').splitlines():
        match = re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM',line)
        if match:
            lo,hi = (int(x,16) for x in match.groups())
            require(not (lo < p['hpa']+2**35 and hi >= p['hpa']), 'CXL HPA overlaps System RAM')
    cxl, dax = Path('/sys/bus/cxl'), Path('/sys/bus/dax')
    require(not list((dax/'devices').glob('*')), 'Existing DAX devices require separate maintenance')
    require(not any(x.name.startswith(('mem','endpoint','region')) for x in (cxl/'devices').glob('*')),
            'Existing CXL devices require separate maintenance')
    require(not any(Path('/sys/module',x).exists() for x in ['cxl_type2_accel','cxl_pci','dax_cxl']),
            'Unexpected competing PCI/DAX driver')
    out = a.evidence.resolve(); out.mkdir(parents=True,exist_ok=False)
    lock = open('/run/lock/capcxl-'+BDF+'.lock','a')
    fcntl.flock(lock,fcntl.LOCK_EX | fcntl.LOCK_NB)
    env = dict(os.environ,CAPCXL_POLICY_LOCK_FD=str(lock.fileno()),CAPCXL_WINDOW_SETUP='1')
    stage = a.stage.resolve(); driver = stage/'driver'

    def save(name, value):
        with (out/name).open('w') as stream:
            json.dump(value,stream,indent=2); stream.write('\n'); stream.flush(); os.fsync(stream.fileno())

    def run(name, argv, timeout=60):
        argv = list(map(str,argv))
        save(name+'-intent.json',dict(argv=argv,boot_id=boot,time=time.time()))
        # Persist the last completed native operation even if the process or
        # host stalls; capture_output would keep that diagnostic in RAM.
        with (out/(name+'.stdout')).open('w') as so, (out/(name+'.stderr')).open('w') as se:
            result = subprocess.run(argv,stdout=so,stderr=se,timeout=timeout,
                                    env=env,pass_fds=(lock.fileno(),))
        stdout, stderr = (out/(name+'.stdout')).read_text(), (out/(name+'.stderr')).read_text()
        save(name+'-result.json',dict(exit_code=result.returncode,stdout=stdout,stderr=stderr))
        require(result.returncode == 0, name+' failed; inspect saved evidence')
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        return stdout

    def loaded(name):
        return Path('/sys/module',name).exists()

    def ceu(expected):
        value = json.loads(read(pf/'ceu_check'))
        require(value['abi'] == 4 and value['scope'] == 'mapping_windows_backing' and
                value['raw_bytes'] == 2**35 and value['bytes'] == p['payload_bytes'] and
                value['hpa'] == p['hpa'] and value['hdm_bytes'] == 2**35 and
                value['state'] == expected, 'Wrong ABI-4 backing policy')
        return value

    def aer():
        counters = {str(x):x.read_text() for x in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        require(all(str(pf/('aer_dev_'+k)) in counters for k in ['correctable','nonfatal','fatal']),
                'Missing endpoint AER counters')
        return counters

    before = aer(); save('aer-before.json',before)
    before_log = run('dmesg-before',['dmesg','--time-format','raw'])
    modules = {m:stage/'cxl'/(('core/' if m=='cxl_core' else '')+m+'.ko')
               for m in ['cxl_core','cxl_port','cxl_pmem','cxl_acpi','cxl_mem']}
    modules.update({m:driver/(m+'.ko') for m in ['capcxl_memory','capcxl_windows']})
    versions = {}
    dependencies = set()
    for name, path in modules.items():
        require(run('vermagic-'+name,['modinfo','-F','vermagic',path]).split()[0] == KERNEL,
                'Module kernel mismatch: '+name)
        version = run('srcversion-'+name,['modinfo','-F','srcversion',path]).strip()
        require(version, 'Missing module source version')
        versions[name] = dict(path=str(path),sha256=sha(path),srcversion=version)
        require(not loaded(name) or read(Path('/sys/module',name,'srcversion')) == version,
                'Conflicting loaded module: '+name)
        dependencies.update(filter(None, run('depends-'+name,
            ['modinfo','-F','depends',path]).strip().split(',')))
    dependencies -= modules.keys()
    # This exact 6.18 build exports CXL error-injection support through einj.
    # insmod does not resolve dependencies. Load only the reviewed external
    # dependency; CXL modules themselves must still come from the staged tree.
    require(dependencies <= {'einj'}, 'Unexpected external module dependency')
    dependency_versions = {}
    for name in sorted(dependencies):
        path = Path(run('dependency-path-'+name,['modinfo','-n',name]).strip())
        require(path.is_file() and
                run('dependency-vermagic-'+name,['modinfo','-F','vermagic',path]).split()[0] == KERNEL,
                'Dependency kernel mismatch: '+name)
        version = run('dependency-srcversion-'+name,['modinfo','-F','srcversion',path]).strip()
        require(version and (not loaded(name) or
                read(Path('/sys/module',name,'srcversion')) == version),
                'Conflicting loaded dependency: '+name)
        dependency_versions[name] = dict(path=str(path),sha256=sha(path),srcversion=version)
    save('dependencies.json',dependency_versions)
    save('modules.json',versions); save('profile.json',p); save('image.json',image)
    save('boot.json',dict(boot_id=boot,kernel=KERNEL,cmdline=read('/proc/cmdline')))
    save('executables.json',{n:sha(driver/n) for n in
        ['capcxl-memory-ctl','test-capcxl-windows','test-capcxl-windows-memory']})
    try:
        for name in sorted(dependencies):
            if not loaded(name):
                # Module loading only; never write an error-injection control.
                run('load-dependency-'+name,['modprobe',name])
            require(read(Path('/sys/module',name,'srcversion')) == dependency_versions[name]['srcversion'],
                    'Dependency source version changed: '+name)
        for name in ['cxl_core','cxl_port','cxl_pmem','cxl_acpi','cxl_mem']:
            if not loaded(name):
                params = ['capcxl_rch_uid=2','capcxl_vh_uid=3'] if name=='cxl_acpi' else []
                run('load-'+name,['insmod',modules[name],*params])
        for name,value in [('capcxl_rch_uid','2'),('capcxl_vh_uid','3'),('rch_hpa_size','0'),
                           ('rch_force_ram_hpa_base','0'),('rch_parent_uid','-1')]:
            require(read(Path('/sys/module/cxl_acpi/parameters')/name) == value,
                    'Unexpected CXL topology override: '+name)
        # Preserve the global fence: this prototype never permits direct DAX
        # or kmem access to the physical selector aperture.
        save('dax-fence-intent.json',dict(previous=read(dax/'drivers_autoprobe'),leave_disabled=True))
        (dax/'drivers_autoprobe').write_text('0\n')
        require(read(dax/'drivers_autoprobe') == '0', 'DAX autoprobe fence failed')
        run('load-control',['insmod',modules['capcxl_memory'],'enable_memory=0','trace_probe=1'])
        require((pf/'driver').resolve().name == 'capcxl_memory', 'Control probe failed')
        ceu('disarmed')
        run('unload-control',['rmmod','capcxl_memory'])
        old_probe = read(cxl/'drivers_autoprobe')
        (cxl/'drivers_autoprobe').write_text('0\n')
        try:
            run('load-memory',['insmod',modules['capcxl_memory'],'enable_memory=1','trace_probe=1'])
            mems = list((cxl/'devices').glob('mem*'))
            require(len(mems) == 1, 'Expected exactly one memory device')
        finally:
            (cxl/'drivers_autoprobe').write_text(old_probe+'\n')
        (cxl/'drivers/cxl_mem/bind').write_text(mems[0].name+'\n')
        regions = list((cxl/'devices').glob('region*'))
        require(len(regions) == 1 and read(regions[0]/'commit') == '1' and
                int(read(regions[0]/'resource'),0) == p['hpa'] and
                int(read(regions[0]/'size'),0) == 2**35, 'Wrong committed region')
        run('settle',['udevadm','settle','--timeout=30'])
        require(read(dax/'drivers_autoprobe') == '0' and
                all(not (x/'driver').exists() for x in (dax/'devices').glob('*')), 'DAX fence changed')
        # No device_dax binding or direct memory test occurs in this path.
        run('object-init',[driver/'capcxl-memory-ctl',BDF,'object-init',out/'object-init.jsonl'],400)
        run('base-grant',[driver/'capcxl-memory-ctl',BDF,'grant',p['hpa'],2**35,out/'base-grant.jsonl'])
        ceu('paused')
        run('load-windows',['insmod',modules['capcxl_windows']])
        test = run('native-window-test',[driver/'test-capcxl-windows','/dev/capcxl-windows'],180)
        rows = [json.loads(x.removeprefix('WINDOW_DRIVER_RESULT ')) for x in test.splitlines()
                if x.startswith('WINDOW_DRIVER_RESULT ')]
        require(len(rows) == 1 and rows[0]['passed'] and rows[0]['lam_key_transport'] is False,
                'Native test did not establish the intended contract')
        memory_test = run('native-window-memory-test',
            [driver/'test-capcxl-windows-memory','/dev/capcxl-windows'],480)
        require('WINDOW_MEMORY_PASS windows=16 rounds=2 retired_page=1 full_payload_extent=1' in memory_test,
                'Sparse native address/data test failed')
        after = aer(); save('aer-after.json',after)
        new_log = kernel_log_delta(before_log,run('dmesg-after',['dmesg','--time-format','raw']))
        (out/'new-dmesg.log').write_text(new_log)
        require(after == before and not re.search(r'Hardware Error|Machine check|Uncorrected|'
            r'Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',new_log,re.I),
            'New hardware/kernel errors')
        require(read(dax/'drivers_autoprobe') == '0' and
                all(not (x/'driver').exists() for x in (dax/'devices').glob('*')), 'Unexpected raw DAX mapping')
        save('result.json',dict(passed=True,native_cxl_hardware=True,boot_id=boot,profile=p,
            ceu=ceu('ready'),test=rows[0],dax_autoprobe_left_disabled=True,
            scope='Native CPU UC loads/stores through kernel-authorized address windows; '
                  'LAM is masked, full keys use privileged MMIO. No malicious-kernel protection.'))
        print('CAPCXL_NATIVE_WINDOWS_PASS',flush=True)
    except BaseException as error:
        save('failure.json',dict(passed=False,boot_id=boot,error=str(error),
            recovery='DAX stays fenced. Do not externally pause a live window driver; inspect its mappings first.'))
        raise


if __name__ == '__main__':
    main()
