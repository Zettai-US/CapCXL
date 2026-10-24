#!/usr/bin/env python3
"""Build and test small malloc objects: native windows or KVM CPU-LAM/RAM model."""
import argparse
import fcntl
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
from capcxl_kernel_log import kernel_log_delta

ROOT=Path(__file__).resolve().parents[1]
MUTATIONS={
    'ignore-local-tag':('if (pointer(a)==p) return a;','return a;','local handle substitution denied'),
    'omit-destroy':('if(record_owner(a) && ioctl(g.control,CAPCXL_PID_DESTROY,&u)) return -1;',
                    '(void)u; if(0) return -1;','expected mapping fault'),
    'omit-zero':('memset((void *)allocation_raw(&a),0,allocation_mapped(&a));','/* deliberately omit initialization */','calloc zero'),
}
SOURCES=['sw/runtime/capcxl_shared_malloc.c','sw/runtime/capcxl_shared_malloc.h',
         'sw/runtime/test_capcxl_shared_malloc.c','sw/driver/capcxl_pid_windows.c',
         'sw/driver/capcxl_pid_windows_test.c','sw/driver/capcxl_pid_windows_uapi.h',
         'sw/driver/capcxl_policy.h','sw/runtime/capcxl_shared_record.h']


def require(ok,message):
    if not ok: raise RuntimeError(message)


def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--mode',choices=['native','kvm'],required=True)
    ap.add_argument('--output',type=Path,required=True)
    ap.add_argument('--activation',type=Path)
    ap.add_argument('--kernel',type=Path)
    ap.add_argument('--kernel-build',type=Path)
    ap.add_argument('--lam',choices=['off','required'],default='off')
    ap.add_argument('--repeats',type=int,default=3)
    ap.add_argument('--mutation',choices=MUTATIONS)
    a=ap.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    require(1<=a.repeats<=10,'Invalid repeats')
    require(not a.mutation or a.mode=='kvm','Mutations may never access native CXL')
    def save(name,value): (out/name).write_text(json.dumps(value,indent=2)+'\n')
    commands=[]
    def run(label,argv,**kwargs):
        argv=list(map(str,argv));commands.append(dict(label=label,argv=argv));save('commands.json',commands)
        with (out/(label+'.log')).open('w') as log:
            r=subprocess.run(argv,stdout=log,stderr=subprocess.STDOUT,timeout=240,**kwargs)
        require(r.returncode==0,label+' failed; see saved log')
    source=out/'source'
    for name in SOURCES:
        p=source/name;p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/name,p)
    baseline={n:sha(source/n) for n in SOURCES}
    if a.mutation:
        p=source/SOURCES[0];text=p.read_text();old,new,_=MUTATIONS[a.mutation]
        require(text.count(old)==1,'Mutation site changed');p.write_text(text.replace(old,new))
    save('source-sha256.json',dict(baseline=baseline,tested={n:sha(source/n) for n in SOURCES}))
    binary=out/'test-capcxl-shared-malloc';library=out/'libcapcxl_shared_malloc.so'
    run('build-library',['cc','-O2','-g','-std=c11','-Wall','-Wextra','-Werror','-fPIC','-shared',
        source/SOURCES[0],'-o',library,'-pthread'])
    run('build-test',['cc','-O2','-g','-std=c11','-Wall','-Wextra','-Werror','-fno-builtin',
        source/'sw/runtime/test_capcxl_shared_malloc.c','-L'+str(out),'-lcapcxl_shared_malloc',
        '-Wl,-rpath,$ORIGIN','-o',binary,'-pthread'])
    artifacts={p.name:sha(p) for p in [binary,library]};save('artifact-sha256.json',artifacts)

    def parse(text,model,lam):
        rows=[json.loads(x[len('SHARED_MALLOC_RESULT '):]) for x in text.splitlines()
              if x.startswith('SHARED_MALLOC_RESULT ')]
        require(len(rows)==1,'Missing/duplicate acceptance result');r=rows[0]
        require(r['passed'] and r['model']==model and r['native_cxl_hardware']==(not model) and
                r['lam_enabled']==lam and r['size_cases']==16 and r['grants']==32 and r['withdrawals']==16 and
                r['owner_pid']!=r['recipient_pid'] and r['hardware_granule_bytes']==4096 and
                not r['per_load_tag_transport'] and not r['untrusted_os_enforcement'],'Wrong acceptance scope')
        require(r['cross_tag_alias_checks']==(1024 if lam else 0),'LAM alias boundary not checked')
        return r

    if a.mode=='native':
        require(a.activation and os.geteuid()==0,'Native activation/root required')
        original=json.loads((a.activation/'result.json').read_text())
        boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip()
        require(original['passed'] and original['native_cxl_hardware'] and original['boot_id']==boot,'Current-boot activation required')
        lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        modules=json.loads((a.activation/'modules.json').read_text())
        for name,m in modules.items():
            require(sha(m['path'])==m['sha256'] and Path('/sys/module',name,'srcversion').read_text().strip()==m['srcversion'],'Module changed: '+name)
        require(not any(Path('/sys/module',n).exists() for n in ['capcxl_pid_windows_test','capcxl_windows','kmem']),'Conflicting module')
        require(Path('/sys/module/capcxl_pid_windows/refcnt').read_text().strip()=='0','Live window users exist')
        def state():
            require(Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot,'Boot changed')
            require(Path('/sys/bus/dax/drivers_autoprobe').read_text().strip()=='0' and
                    not any((p/'driver').exists() for p in Path('/sys/bus/dax/devices').glob('*')),'Raw DAX enabled')
            ceu=json.loads(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check').read_text())
            require(ceu==original['ceu'] and ceu['state']=='ready','CEU changed');return ceu
        def aer(): return {str(p):p.read_text().strip() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        before_aer=aer();before_log=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
        save('native-identity.json',dict(boot_id=boot,kernel=os.uname().release,ceu=state(),modules=modules,activation=str(a.activation)))
        save('aer-before.json',before_aer);(out/'dmesg-before.log').write_text(before_log)
        rows=[]
        for i in range(a.repeats):
            state();label='native-%02d'%i
            run(label,[binary,'/dev/capcxl-windows',a.lam],env=dict(os.environ,CAPCXL_MALLOC_LOCK_FD=str(lock.fileno())),pass_fds=(lock.fileno(),))
            rows.append(parse((out/(label+'.log')).read_text(),False,a.lam=='required'));state()
        after_aer=aer();after_log=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
        save('aer-after.json',after_aer);(out/'dmesg-after.log').write_text(after_log)
        delta=kernel_log_delta(before_log,after_log);(out/'new-dmesg.log').write_text(delta)
        require(before_aer==after_aer and not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I),'Native hardware/kernel error')
        require(Path('/sys/module/capcxl_pid_windows/refcnt').read_text().strip()=='0','Grants or mappings leaked')
        save('result.json',dict(passed=True,native_cxl_hardware=True,lam_enabled=a.lam=='required',boot_id=boot,runs=rows,ceu=state()))
    else:
        require(a.kernel and a.kernel_build,'KVM kernel and matching build required')
        driver=source/'sw/driver';(driver/'Makefile').write_text('obj-m += capcxl_pid_windows.o capcxl_pid_windows_test.o\n')
        run('build-modules',['make','-C',a.kernel_build.resolve(),'M='+str(driver),'-j4','modules'])
        # PID 1's loader runs before /proc is mounted, so $ORIGIN resolution
        # cannot rely on /proc/self/exe. Put the DSO in a default loader path.
        files={'init':binary,'lib/x86_64-linux-gnu/libcapcxl_shared_malloc.so':library,
               'capcxl_pid_windows_test.ko':driver/'capcxl_pid_windows_test.ko'}
        dependencies=subprocess.check_output(['ldd',str(binary)],text=True);(out/'ldd.log').write_text(dependencies)
        for path in re.findall(r'(?:=>\s+)?(/[^\s]+)',dependencies):
            if Path(path).name!='libcapcxl_shared_malloc.so': files[path.lstrip('/')]=Path(path)
        directories=set()
        for name in files:
            directories.update(str(p) for p in Path(name).parents if str(p)!='.')
        entries=[(n,None,0o40755) for n in sorted(directories,key=lambda x:(x.count('/'),x))]
        entries += [(n,p,0o100755) for n,p in files.items()]+[('TRAILER!!!',None,0)]
        buf=bytearray()
        for i,(name,path,mode) in enumerate(entries):
            data=path.read_bytes() if path else b'';n=name.encode()+b'\0'
            fields=[i+1,mode,0,0,1,0,len(data),0,0,0,0,len(n),0]
            buf+=b'070701'+b''.join(('%08x'%v).encode() for v in fields)+n
            buf+=b'\0'*((-len(buf))%4);buf+=data;buf+=b'\0'*((-len(buf))%4)
        initrd=out/'initrd.cpio.gz';initrd.write_bytes(gzip.compress(bytes(buf),mtime=0))
        artifacts.update(kernel=sha(a.kernel),initrd=sha(initrd),test_module=sha(driver/'capcxl_pid_windows_test.ko'),
                         production_module=sha(driver/'capcxl_pid_windows.ko'))
        save('artifact-sha256.json',artifacts)
        sockpath=out/'qmp.sock'
        argv=['qemu-system-x86_64','-accel','kvm','-cpu','host,+lam','-smp','4','-m','512M',
              '-kernel',str(a.kernel.resolve()),'-initrd',str(initrd),'-append','console=ttyS0 loglevel=6 panic=-1',
              '-nographic','-no-reboot','-nic','none','-qmp','unix:'+str(sockpath)+',server=on,wait=off','-S']
        save('kvm-intent.json',dict(argv=argv,host_kernel=os.uname().release,mutation=a.mutation))
        with (out/'console.log').open('w') as log:
            proc=subprocess.Popen(argv,stdout=log,stderr=subprocess.STDOUT)
            try:
                deadline=time.monotonic()+15
                while not sockpath.exists():
                    require(proc.poll() is None and time.monotonic()<deadline,'QEMU startup failed');time.sleep(.1)
                with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as qmp:
                    qmp.settimeout(10);qmp.connect(str(sockpath));stream=qmp.makefile('rwb',buffering=0)
                    greeting=json.loads(stream.readline())
                    def command(name):
                        stream.write(json.dumps(dict(execute=name)).encode()+b'\r\n')
                        while True:
                            reply=json.loads(stream.readline())
                            if 'event' not in reply:return reply
                    require(command('qmp_capabilities')=={'return':{}},'QMP capabilities')
                    kvm=command('query-kvm')['return'];require(kvm['enabled'] and kvm['present'],'KVM not enabled')
                    save('kvm.json',dict(greeting=greeting,kvm=kvm));command('cont')
                deadline=time.monotonic()+120
                while proc.poll() is None:
                    text=(out/'console.log').read_text()
                    if 'SHARED_MALLOC_FAIL ' in text: break
                    require(time.monotonic()<deadline,'KVM test timeout');time.sleep(.2)
                text=(out/'console.log').read_text()
                if a.mutation:
                    oracle=MUTATIONS[a.mutation][2]
                    require('SHARED_MALLOC_FAIL ' in text and oracle in text and 'SHARED_MALLOC_RESULT ' not in text,'Wrong mutant outcome')
                    save('result.json',dict(passed=True,native_cxl_hardware=False,mutation=a.mutation,oracle=oracle))
                else:
                    require(proc.poll()==0 and 'SHARED_MALLOC_GUEST_EXIT 0' in text,'KVM test failed')
                    save('result.json',dict(passed=True,native_cxl_hardware=False,lam_enabled=True,test=parse(text,True,True),kvm=kvm))
            finally:
                if proc.poll() is None:
                    proc.terminate()
                    try:proc.wait(timeout=10)
                    except subprocess.TimeoutExpired:proc.kill();proc.wait()
                sockpath.unlink(missing_ok=True)
    require(baseline=={n:sha(ROOT/n) for n in SOURCES},'Sources changed during test')
    print('SHARED_MALLOC_ACCEPTED',a.mode,a.mutation or 'positive',flush=True)


if __name__=='__main__': main()
