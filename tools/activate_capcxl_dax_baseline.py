#!/usr/bin/env python3
"""Enter raw WB DAX only from a freshly accepted, idle full-ablation lab image.

Destructively validates the first 64 MiB. No flash or reboot. Return to UC
protection by cold boot, never by changing policy beneath WB cache lines.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from capcxl_kernel_log import kernel_log_delta

BDF='0000:3b:00.0';PAYLOAD=33317453824;KERNEL='6.18.0-rc5-capcxl-lam-20261017'
def require(ok,message):
    if not ok:raise RuntimeError(message)
def read(p):return Path(p).read_text().strip()
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['protected-acceptance','lab-controller','memory-test','output']:
        p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    require(os.geteuid()==0 and os.uname().release==KERNEL,'Exact root/LAM kernel required')
    boot=read('/proc/sys/kernel/random/boot_id');old=json.loads((a.protected_acceptance/'result.json').read_text())
    modules=json.loads((a.protected_acceptance/'modules.json').read_text())
    image=json.loads((a.protected_acceptance/'image.json').read_text())
    require(old['passed'] and old['native_cxl_hardware'] and old['boot_id']==boot,'Fresh protected acceptance required')
    require(image['boot_id']==boot and image['current_image_verified'] and image['flash_sha256_verified'],'Fresh image attestation required')
    require(read('/sys/class/dmi/id/board_serial')=='WM263S002951','Wrong host')
    lock=open('/run/lock/capcxl-'+BDF+'.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    env=dict(os.environ,CAPCXL_POLICY_LOCK_FD=str(lock.fileno()))
    def save(n,v):(out/n).write_text(json.dumps(v,indent=2)+'\n')
    def run(label,args,timeout=60):
        argv=list(map(str,args));save(label+'-intent.json',dict(argv=argv,boot_id=boot))
        with (out/(label+'.stdout')).open('w') as so,(out/(label+'.stderr')).open('w') as se:
            proc=subprocess.run(argv,env=env,pass_fds=(lock.fileno(),),stdout=so,stderr=se,timeout=timeout)
        require(proc.returncode==0,label+' failed');require(read('/proc/sys/kernel/random/boot_id')==boot,'Boot changed')
        print(label,'PASS',flush=True);return (out/(label+'.stdout')).read_text()
    pf=Path('/sys/bus/pci/devices')/BDF;dax=Path('/sys/bus/dax')
    require(read('/sys/module/capcxl_pid_windows/refcnt')=='0','Live native window users')
    require(read(dax/'drivers_autoprobe')=='0' and not list((dax/'devices').glob('*')),'DAX must not exist yet')
    require(not any(Path('/sys/module',n).exists() for n in ['kmem','device_dax','dax_cxl','capcxl_windows','capcxl_pid_windows_test','capcxl_windows_test']),'Unexpected mapping module')
    require(json.loads(read(pf/'ceu_check'))==old['ceu'] and old['ceu']['state']=='ready','Protected state changed')
    for name,m in modules.items():
        require(sha(m['path'])==m['sha256'] and read(Path('/sys/module',name,'srcversion'))==m['srcversion'],'Loaded module drift '+name)
    # Verify the full-ablation bit and all policy banks BEFORE unloading or
    # changing anything. The production S21/old CEU-only image cannot pass.
    initial=json.loads(run('inspect-protected',[a.lab_controller,BDF,'inspect',out/'inspect-protected.jsonl']))
    require(not initial['raw_dax'] and not initial['paused'],'Unexpected starting mode')
    daxmods={}
    for name in ['device_dax','dax_cxl']:
        path=Path(run('module-path-'+name,['modinfo','-n',name]).strip())
        require(run('module-kernel-'+name,['modinfo','-F','vermagic',path]).split()[0]==KERNEL,'DAX kernel mismatch')
        require(set(filter(None,run('module-deps-'+name,['modinfo','-F','depends',path]).strip().split(',')))<={'cxl_core'},'Unexpected DAX dependencies')
        version=run('module-version-'+name,['modinfo','-F','srcversion',path]).strip();require(version,'Missing DAX source version')
        daxmods[name]=dict(path=str(path),sha256=sha(path),srcversion=version)
    def aer():return {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
    before_aer=aer();before_log=run('dmesg-before',['dmesg','--time-format','raw']);save('aer-before.json',before_aer)
    save('executables.json',dict(controller_sha256=sha(a.lab_controller),memory_test_sha256=sha(a.memory_test),activator_sha256=sha(__file__)))
    save('image.json',image);save('profile.json',old['profile'])
    try:
        run('unload-windows',['rmmod','capcxl_pid_windows'])
        raw=json.loads(run('enable-raw-dax',[a.lab_controller,BDF,'on',out/'enable-raw-dax.jsonl']))
        require(raw['raw_dax'] and not raw['paused'] and raw['hpa']==old['ceu']['hpa'],'Raw mode failed')
        for name in ['device_dax','dax_cxl']:
            run('load-'+name,['modprobe',name])
            require(read(Path('/sys/module',name,'srcversion'))==daxmods[name]['srcversion'],'Loaded DAX differs')
        run('settle-dax',['udevadm','settle','--timeout=30'])
        devices=list((dax/'devices').glob('*'));require(len(devices)==1 and devices[0].name=='dax0.0','Unexpected DAX devices')
        d=devices[0]
        require(read(dax/'drivers_autoprobe')=='0' and not (d/'driver').exists(),'DAX bound early')
        require(int(read(d/'resource'),0)==raw['hpa'] and int(read(d/'size'),0)==2**35,'DAX raw geometry mismatch')
        require(int(read(d/'align'),0)==2**21,'Unexpected DAX alignment')
        save('payload-resize-intent.json',dict(hpa=raw['hpa'],hdm_bytes=2**35,payload_bytes=PAYLOAD))
        (d/'size').write_text(str(PAYLOAD)+'\n');(d/'memmap_on_memory').write_text('0\n')
        require(int(read(d/'size'),0)==PAYLOAD and int(read(d/'resource'),0)==raw['hpa'] and read(d/'memmap_on_memory')=='0','DAX payload extent failed')
        require(not Path('/sys/module/kmem').exists(),'kmem must remain absent')
        save('bind-intent.json',dict(device=d.name,cache_type='WB',return_to_protection_requires_cold_boot=True))
        (dax/'drivers/device_dax/new_id').write_text(d.name+'\n')
        if not (d/'driver').exists():(dax/'drivers/device_dax/bind').write_text(d.name+'\n')
        require((d/'driver').resolve().name=='device_dax','DAX binding failed')
        run('settle-node',['udevadm','settle','--timeout=30'])
        require(subprocess.run(['fuser','/dev/dax0.0'],capture_output=True).returncode==1,'DAX occupied')
        counts=json.loads(run('inspect-before-memory',[a.lab_controller,BDF,'inspect',out/'inspect-before-memory.jsonl']))['object_counters']
        for size,threads in [(128,1),(2<<20,2),(64<<20,2)]:
            text=run('memory-'+str(size),[a.memory_test,'/dev/dax0.0',size,threads,4,out/f'memory-{size}.jsonl'],300)
            require(f'MEMORY_TEST_PASS bytes={size} threads={threads} passes=4' in text,'Memory oracle missing')
            status=json.loads(run('inspect-'+str(size),[a.lab_controller,BDF,'inspect',out/f'inspect-{size}.jsonl']))
            require(status['raw_dax'] and not status['paused'] and status['object_counters']==counts,'Raw data traffic consulted directory')
            require(aer()==before_aer,'AER changed')
        final_log=run('dmesg-after',['dmesg','--time-format','raw']);delta=kernel_log_delta(before_log,final_log)
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I),'Kernel/hardware error')
        modules.pop('capcxl_pid_windows');modules.update(daxmods);save('modules.json',modules);save('aer-after.json',aer())
        ceu=json.loads(read(pf/'ceu_check'));require(ceu['state']=='invalid' and ceu['sat_live']==0,'Raw state must not report protected-ready')
        save('result.json',dict(passed=True,native_cxl_hardware=True,boot_id=boot,full_protection_bypass=True,
            ceu=ceu,profile=old['profile'],raw_state=status,cache_type='WB',validated_bytes=64<<20,
            full_capacity_sweep=False,return_to_protection_requires_cold_boot=True))
        print('FULL_BYPASS_DAX_ACCEPTANCE_PASS',flush=True)
    except BaseException as e:
        save('failure.json',dict(passed=False,boot_id=boot,error=str(e),
            recovery='Do not restore UC policy or pause a possibly live WB mapping; inspect state and cold boot.'));raise

if __name__=='__main__':main()
