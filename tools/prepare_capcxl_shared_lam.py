#!/usr/bin/env python3
"""Stage kernel-6.18 PID/malloc deployment; never reboot, flash or load modules."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT=Path(__file__).resolve().parents[1]
KERNEL='6.18.0-rc5-capcxl-lam-20261017'


def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--base',type=Path,required=True,help='Previously verified 6.18 deployment directory')
    ap.add_argument('--base-manifest',type=Path,required=True)
    ap.add_argument('--kvm',type=Path,required=True,help='Successful current malloc/LAM KVM evidence')
    ap.add_argument('--profile',type=Path,required=True)
    ap.add_argument('--output',type=Path,required=True)
    a=ap.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    original=json.loads(a.base_manifest.read_text())['files']
    test=json.loads((a.kvm/'result.json').read_text())
    assert test['passed'] and test['lam_enabled'] and not test['native_cxl_hardware']
    artifacts=json.loads((a.kvm/'artifact-sha256.json').read_text())
    files=['stage/cxl/core/cxl_core.ko']+['stage/cxl/'+n+'.ko' for n in ['cxl_port','cxl_pmem','cxl_acpi','cxl_mem']]
    files+=['stage/driver/capcxl_memory.ko','stage/driver/capcxl-memory-ctl']
    for name in files:
        source=a.base/name;assert sha(source)==original[name]['sha256'],name
        dest=out/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
    source=a.kvm/'source/sw/driver/capcxl_pid_windows.ko'
    assert sha(source)==artifacts['production_module']
    shutil.copy2(source,out/'stage/driver/capcxl_pid_windows.ko')
    for n in ['test-capcxl-shared-malloc','libcapcxl_shared_malloc.so']:
        assert sha(a.kvm/n)==artifacts[n];shutil.copy2(a.kvm/n,out/'stage/driver'/n)
    subprocess.run(['cc','-O2','-Wall','-Wextra','-Werror',str(ROOT/'sw/driver/test_capcxl_pid_windows.c'),
                    '-o',str(out/'stage/driver/test-capcxl-pid-windows')],check=True)
    modules={}
    for p in (out/'stage').rglob('*.ko'):
        version=subprocess.check_output(['modinfo','-F','vermagic',str(p)],text=True).strip()
        assert version.split()[0]==KERNEL
        modules[str(p.relative_to(out))]=dict(sha256=sha(p),vermagic=version)
    # Generate an explicit variant of the already tested activation sequence.
    # Exact replacement guards make source drift a preparation failure.
    s=(ROOT/'tools/activate_capcxl_pid_windows.py').read_text()
    old="KERNEL = '7.0.0-38-generic'";assert s.count(old)==1;s=s.replace(old,'KERNEL = '+repr(KERNEL))
    old="p = profile(a.profile)";assert s.count(old)==1
    s=s.replace(old,"require('CONFIG_ADDRESS_MASKING=y' in read('/boot/config-'+KERNEL), 'LAM kernel required')\n    "+old)
    old="[('capcxl_rch_uid','2'),('capcxl_vh_uid','3')]";assert s.count(old)==1
    s=s.replace(old,"[('capcxl_rch_uid','2'),('capcxl_vh_uid','3'),('rch_hpa_size','0'),('rch_force_ram_hpa_base','0'),('rch_parent_uid','-1')]")
    s=s.replace('kernel-7 two-PID prototype','kernel-6.18 two-PID prototype')
    s=s.replace('This exact 7.0 build depends on einj and fwctl.','The reviewed kernel-6.18 base build depends on einj.')
    (out/'activate.py').write_text(s)
    s=(ROOT/'tools/capture_capcxl_pid_image.py').read_text()
    old="r['kernel']=='7.0.0-38-generic'";assert s.count(old)==1
    s=s.replace(old,"r['kernel']=="+repr(KERNEL)).replace('kernel-7 PID prototype','kernel-6.18 PID prototype')
    (out/'capture-image.py').write_text(s)
    shutil.copy2(ROOT/'tools/capcxl_kernel_log.py',out/'capcxl_kernel_log.py')
    shutil.copy2(a.profile,out/'profile.json')
    bootfiles={n:sha('/boot/'+n) for n in ['vmlinuz-'+KERNEL,'initrd.img-'+KERNEL,'config-'+KERNEL]}
    config=Path('/boot/config-'+KERNEL).read_text();assert 'CONFIG_ADDRESS_MASKING=y' in config
    result=dict(prepared=True,loaded=False,rebooted=False,flashed=False,
                combined_native_lam_cxl_accepted=False,kernel=KERNEL,boot_files=bootfiles,modules=modules,
                base_manifest_sha256=sha(a.base_manifest),kvm_result_sha256=sha(a.kvm/'result.json'),
                files={str(p.relative_to(out)):sha(p) for p in out.rglob('*') if p.is_file()})
    (out/'prepared.json').write_text(json.dumps(result,indent=2)+'\n')
    print('LAM_DEPLOYMENT_PREPARED; no hardware or boot state changed')


if __name__=='__main__': main()
