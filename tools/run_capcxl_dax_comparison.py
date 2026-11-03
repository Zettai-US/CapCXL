#!/usr/bin/env python3
"""Measure one accepted hardware arm; no automatic flash, reboot or mode switch.

Run protected and DAX arms on the same reviewed lab image. S21 --pilot validates
only the protected software path and cannot establish a full-stack ratio.
"""
import argparse
import fcntl
import gzip
import hashlib
import json
import os
from pathlib import Path
import random
import re
import subprocess
import time
from capcxl_kernel_log import kernel_log_delta

BDF='0000:3b:00.0'
def require(ok,message):
    if not ok:raise RuntimeError(message)
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def read(p):return Path(p).read_text().strip()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['suite','activation','output']:p.add_argument('--'+n,type=Path,required=True)
    p.add_argument('--mode',choices=['protected','dax'],required=True)
    p.add_argument('--lab-controller',type=Path)
    p.add_argument('--pilot',action='store_true')
    p.add_argument('--smoke',action='store_true')
    p.add_argument('--application-ablation',action='store_true',help='Paired application checks on/off on protected S21; never an unprotected DAX comparison')
    p.add_argument('--tigon-shadow-scan',action='store_true',help='Protected Tigon 0/50/100 percent shared DRAM shadow scan')
    p.add_argument('--reps',type=int,default=7)
    a=p.parse_args();r=a.suite.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    require(not a.application_ablation or (a.mode=='protected' and a.pilot),'Application ablation requires protected --pilot')
    require(not a.tigon_shadow_scan or (a.mode=='protected' and a.pilot and not a.application_ablation and not a.smoke),
            'Tigon shadow scan requires non-smoke protected --pilot')
    protected=a.mode=='protected';require(not a.pilot or protected,'Pilot is protected-only')
    require(1<=a.reps<=31,'repetitions');require(a.pilot or a.lab_controller,'Exact lab controller required')
    require(not os.environ.get('LD_PRELOAD'),'Unexpected preload instrumentation')
    require(os.geteuid()==0 and os.uname().release=='6.18.0-rc5-capcxl-lam-20261017','Exact root/LAM kernel required')
    boot=read('/proc/sys/kernel/random/boot_id');accept=json.loads((a.activation/'result.json').read_text())
    modules=json.loads((a.activation/'modules.json').read_text());image=json.loads((a.activation/'image.json').read_text())
    require(accept['passed'] and accept['native_cxl_hardware'] and accept['boot_id']==boot,'Fresh hardware acceptance required')
    require(image['boot_id']==boot and image['current_image_verified'] and image['flash_sha256_verified'],'Current image attestation required')
    if not protected:require(accept.get('full_protection_bypass') is True,'Raw-DAX hardware acceptance required')
    lock=open('/run/lock/capcxl-'+BDF+'.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    def save(n,v):(out/n).write_text(json.dumps(v,indent=2)+'\n')
    for name,m in modules.items():
        require(sha(m['path'])==m['sha256'] and read(Path('/sys/module',name,'srcversion'))==m['srcversion'],'Module drift '+name)
    for manifest in ['source-sha256.json','binary-sha256.json']:
        values=json.loads((r/manifest).read_text())
        for n,h in values.items():require(sha(r/n)==h,'Suite drift '+n)
        save(manifest,values)
    pf=Path('/sys/bus/pci/devices')/BDF;dax=Path('/sys/bus/dax')
    state_seq=0
    def state():
        nonlocal state_seq
        require(read('/proc/sys/kernel/random/boot_id')==boot,'Boot changed')
        require(read('/sys/class/dmi/id/board_serial')=='WM263S002951','Wrong host')
        require({n:read(pf/n) for n in ['vendor','device','revision','class']}==dict(vendor='0x8086',device='0x0ddb',revision='0x03',**{'class':'0x050210'}),'PCI identity changed')
        require(not any(Path('/sys/module',n).exists() for n in ['kmem','capcxl_windows','capcxl_pid_windows_test','capcxl_windows_test']),'Conflicting mapping driver')
        require(read(dax/'drivers_autoprobe')=='0','DAX must be explicitly bound, never autoprobing')
        ceu=json.loads(read(pf/'ceu_check'))
        if protected:
            require(read('/sys/module/capcxl_pid_windows/refcnt')=='0','Live window users')
            require(not any((p/'driver').exists() for p in (dax/'devices').glob('*')),'Raw DAX active')
            require(ceu==accept['ceu'] and ceu['state']=='ready','Protected policy drift')
        else:
            require(not Path('/sys/module/capcxl_pid_windows').exists(),'Window driver active')
            bound=[p for p in (dax/'devices').glob('*') if (p/'driver').exists()]
            require(len(bound)==1 and bound[0].name=='dax0.0' and (bound[0]/'driver').resolve().name=='device_dax','Wrong DAX binding')
            require(int(read(bound[0]/'size'),0)==33317453824 and int(read(bound[0]/'resource'),0)==ceu['hpa'],'DAX payload geometry changed')
            require(ceu['state']=='invalid' and ceu['sat_live']==0,'Baseline must not masquerade as protected-ready')
        if a.pilot:return ceu
        state_seq+=1
        env=dict(os.environ,CAPCXL_POLICY_LOCK_FD=str(lock.fileno()))
        lab=json.loads(subprocess.check_output([str(a.lab_controller.resolve()),BDF,'inspect',str(out/f'lab-state-{state_seq:04}.jsonl')],env=env,pass_fds=(lock.fileno(),),text=True,timeout=30))
        require(lab['raw_dax']==(not protected) and not lab['paused'],'Hardware arm mismatch')
        require(lab['hpa']==ceu['hpa'] and lab['payload_bytes']==33317453824,'Payload mismatch')
        return lab
    def aer():return {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
    def log_snapshot(text):
        h=hashlib.sha256(text.encode()).hexdigest();d=out/'kernel-logs';d.mkdir(exist_ok=True)
        if not (d/(h+'.gz')).exists():(d/(h+'.gz')).write_bytes(gzip.compress(text.encode(),mtime=0))
        return h
    initial=state();aer0=aer();require(str(pf/'aer_dev_fatal') in aer0,'AER unavailable')
    previous_log=subprocess.check_output(['dmesg','--time-format','raw'],text=True);previous_hash=log_snapshot(previous_log)
    save('aer-before.json',aer0)
    save('identity.json',dict(boot_id=boot,kernel=os.uname().release,mode=a.mode,pilot=a.pilot,image=image,modules=modules,
        activation_sha256=sha(a.activation/'result.json'),source_manifest_sha256=sha(r/'source-sha256.json'),
        binary_manifest_sha256=sha(r/'binary-sha256.json'),runner_sha256=sha(__file__),
        controller_sha256=sha(a.lab_controller) if a.lab_controller else None,
        application_ablation=a.application_ablation,
        tigon_shadow_scan=a.tigon_shadow_scan,
        application_ablation_scope='PGAS runtime check toggle; arVM DSec versus Store including registry/pin synchronization; Tigon unchanged negative control',
        cache_type='UC' if protected else 'WB',application_checks='paired_runtime_toggle' if a.application_ablation else ('enabled' if protected else 'compiled_out_PGAS'),
        app_native_locks_retained=True,DSec_retained_in_both_arms=not a.application_ablation,
        per_load_tag_transport=False,untrusted_os_enforcement=False,
        cpus=[8,10],numa_memory_node=0,lscpu=subprocess.check_output(['lscpu'],text=True),
        cmdline=read('/proc/cmdline'),governors={p.parent.name:read(p) for p in Path('/sys/devices/system/cpu/cpufreq').glob('policy*/scaling_governor')},
        initial_state=initial,started_utc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())))
    conf=out/'node.conf';conf.write_text('local_node_id=0\nnum_nodes=1\nnode0=127.0.0.1:19712:0:1073741824\n')
    configs=[]
    def add(f,b,args,label):configs.append(dict(family=f,binary=b,args=list(map(str,args)),label=label))
    for n in ([64] if a.smoke else [64,512,4096]):
        for op in ['get','put']:add('libpgas','pgas',[conf,64 if a.smoke else 1024,n,512 if a.smoke else 16384,op],op+str(n))
    for f,b in [('memcached-pgas','memcached'),('tigon','tigon')]:
        for pct in ([50] if a.smoke else [100,95,50,0]):
            add(f,b,([conf] if b=='memcached' else [])+[32 if a.smoke else 512,pct,200 if a.smoke else 4096],str(pct))
    for alg in ['bfs','sssp','cc','pr','tc']:add('gapbs','gapbs',[conf,256 if a.smoke else 4096,alg],alg)
    for kind in (['mixed'] if a.smoke else ['read','search','append','mixed']):
        add('arvm',None,['--kind',kind,'--capacity',4096 if a.smoke else 65536,'--steps',20 if a.smoke else 100],kind)
    plan=[];rng=random.Random(9917)
    for rep in range(1 if a.smoke else a.reps):
        order=[c for c in configs if not a.tigon_shadow_scan or c['family']=='tigon'];rng.shuffle(order)
        for c in order:
            if a.tigon_shadow_scan:
                arms=[0,50,100];rng.shuffle(arms)
                plan.extend(dict(rep=rep,app_check=1,shadow_pct=pct,**c) for pct in arms)
                continue
            arms=[0,1] if a.application_ablation else [int(protected)]
            rng.shuffle(arms)
            plan.extend(dict(rep=rep,app_check=arm,**c) for arm in arms)
    save('plan.json',plan);results=[]
    try:
        for index,job in enumerate(plan):
            before=state();family=job['family'];binary=job['binary'];label=f'{index:04}-{family}-{job["label"]}-r{job["rep"]}-checks{job["app_check"]}'
            if a.tigon_shadow_scan:label+=f'-shadow{job["shadow_pct"]}'
            directory='bin' if protected else 'raw-bin'
            argv=[str(r/directory/binary)] if binary else ['python3',str(r/'sources/damer/workloads/agent_sharing/lam_bench.py')]
            argv=['numactl','--membind=0',*argv,*job['args']]
            if a.application_ablation and family=='arvm':argv += ['--dsec',str(job['app_check'])]
            env=dict(os.environ,CAPCXL_BENCH_BACKEND='cxl' if protected else 'dax',CAPCXL_BENCH_LAM='on' if protected else 'off',
                CAPCXL_APP_CHECK=str(job['app_check']),CAPCXL_DAX_DEVICE='/dev/dax0.0',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',
                CAPCXL_MALLOC_LOCK_FD=str(lock.fileno()),CAPCXL_BENCH_LIBRARY=str(r/directory/'liblam_arena.so'),LD_LIBRARY_PATH=str(r/directory),
                CAPCXL_WORKLOAD_OPT='baseline',CAPCXL_GRAPH_MODE='baseline',
                CAPCXL_TIGON_SHADOW_PCT=str(job.get('shadow_pct',0)),OMP_NUM_THREADS='1')
            save('active-job.json',dict(index=index,job=job,argv=argv))
            with (out/(label+'.log')).open('w') as log:
                result=subprocess.run(argv,env=env,pass_fds=(lock.fileno(),),stdout=log,stderr=subprocess.STDOUT,timeout=240)
            text=(out/(label+'.log')).read_text();require(result.returncode==0,'Workload failed '+label)
            rows=[json.loads(s.removeprefix('LAM_WORKLOAD_RESULT ')) for s in text.splitlines() if s.startswith('LAM_WORKLOAD_RESULT ')]
            require(len(rows)==1,'Missing/duplicate result');row=rows[0]
            require(row['passed'] and row['family']==family and row['backend']==env['CAPCXL_BENCH_BACKEND'] and row['lam_enabled']==protected,'Wrong measurement arm')
            require(not row['file_fixture'] and row['cache_type']==('UC' if protected else 'WB'),'Synthetic or wrong-cache sample')
            require(row['owner_pid']!=row['recipient_pid'] and row['different_va'] and row['pregrant_denied']==protected and row['revoked_fault']==protected,'Sharing/revocation coverage')
            require(row['wall_ns']>0 and row['operations']==sum(w['operations'] for w in row['workers']),'Invalid timing/operation count')
            if a.tigon_shadow_scan:
                require(row['config']['shadow_pct']==job['shadow_pct'] and
                        row['config']['shadow_bytes']<=2**20 and row['used_bytes']>0,'Wrong shadow arm or capacity')
            after=state()
            if not protected:require(after['object_counters']==before['object_counters'],'Baseline consulted object directory')
            require(aer()==aer0,'AER counters changed')
            current=subprocess.check_output(['dmesg','--time-format','raw'],text=True);delta=kernel_log_delta(previous_log,current)
            require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I),'Kernel/hardware error')
            current_hash=log_snapshot(current)
            results.append(dict(job=job,result=row,before=before,after=after,log=label+'.log',log_sha256=sha(out/(label+'.log')),
                before_kernel_log_sha256=previous_hash,after_kernel_log_sha256=current_hash,kernel_delta=delta,aer_unchanged=True))
            save('results.json',results);previous_log=current;previous_hash=current_hash
            print('HARDWARE_PASS',index+1,len(plan),label,round(row['wall_ns']/1e6,3),'ms',flush=True)
        save('result.json',dict(passed=True,native_cxl_hardware=True,boot_id=boot,mode=a.mode,pilot=a.pilot,smoke=a.smoke,
            application_ablation=a.application_ablation,tigon_shadow_scan=a.tigon_shadow_scan,
            hardware_protection_retained=protected,
            jobs=len(results),repetitions=1 if a.smoke else a.reps,full_comparison_complete=False,
            note=('Shared-DRAM Tigon shadow scan: compare 0/50/100% within this accepted S21 arm; CXL originals remain protected, DRAM hits bypass endpoint requests.' if a.tigon_shadow_scan else
                  'Application/DSec ablation only; Tigon unchanged control; hardware remains protected. Not unprotected DAX.' if a.application_ablation else
                  'A single arm is not an overhead measurement; pair with the matching accepted arm.')))
    except BaseException as e:
        save('failure.json',dict(passed=False,error=str(e),boot_id=boot,completed_jobs=len(results)));raise

if __name__=='__main__':main()
