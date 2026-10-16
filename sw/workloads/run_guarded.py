#!/usr/bin/env python3
"""Exclusive accepted native-CXL workload execution with hardware error audit."""
import argparse,fcntl,hashlib,json,os,re,signal,subprocess,sys,time
from pathlib import Path
sys.path.append(str(Path(__file__).resolve().parents[2]/'tools'))
from capcxl_kernel_log import kernel_log_delta
from capcxl_hardware_profile import load_profile
p=argparse.ArgumentParser();p.add_argument('--out',type=Path,required=True);p.add_argument('--backend',choices=['dax','dram'],required=True);p.add_argument('--threads',type=int,default=1);p.add_argument('--app-check',choices=['0','1'],default='1');p.add_argument('--timeout',type=int,default=1200);p.add_argument('--native-acceptance',type=Path,default=Path('/root/capcxl-ddr-20261011/evidence/spd-s10-cold-ceu-accept/result.json'));p.add_argument('--profile',type=Path);p.add_argument('command',nargs=argparse.REMAINDER);a=p.parse_args()
assert a.threads in (1,2,4,8) and a.command
out=a.out;out.mkdir(parents=True,exist_ok=False)
def save(name,x):(out/name).write_text(json.dumps(x,indent=2)+'\n')
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip()
accepted=json.loads(a.native_acceptance.read_text())
profile=load_profile(a.profile);size=profile.get('payload_bytes',profile['capacity_bytes'])
scope='object_directory' if profile.get('abi',2)==3 else 'context_range'
assert accepted.get('profile',load_profile())==profile
assert accepted['passed'] and accepted['image']['boot_id']==boot and accepted['correctness_capacity_bytes']==size
assert accepted['image']['rbf_sha256']==profile['rbf_sha256']
dev=Path('/dev/dax0.0');dax=Path('/sys/bus/dax/devices/dax0.0')
assert int((dax/'size').read_text(),0)==size and (dax/'driver').resolve().name=='device_dax'
assert int((dax/'align').read_text(),0)==2**21 and (dax/'memmap_on_memory').read_text().strip()=='0'
assert not Path('/sys/module/kmem').exists()
hpa=int((dax/'resource').read_text(),0)
assert hpa==profile['hpa']
for line in Path('/proc/iomem').read_text().splitlines():
 m=re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM$',line)
 if m:
  lo,hi=map(lambda x:int(x,16),m.groups());assert not(lo<hpa+size and hi>=hpa)
assert subprocess.run(['fuser',str(dev)],capture_output=True).returncode==1
lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
dlock=open(dev,'rb',buffering=0);fcntl.flock(dlock,fcntl.LOCK_EX|fcntl.LOCK_NB)
def ceu():
 x=json.loads(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check').read_text());assert x['state']=='ready' and x['hpa']==hpa and x['bytes']==size and x['sat_live']==1 and x['scope']==scope and x['abi']==profile.get('abi',2)
 if x['abi']==3: assert x['raw_bytes']==profile['capacity_bytes'] and x['hdm_bytes']==profile['capacity_bytes'] and x['object_status']==6
 return x
def aer():return {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
before=aer();assert all('/sys/bus/pci/devices/0000:3b:00.0/aer_dev_'+s in before for s in ('correctable','nonfatal','fatal'))
log=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
env=dict(os.environ,CAPCXL_BACKEND=a.backend,CAPCXL_APP_CHECK=a.app_check,CAPCXL_ARENA_STATE=str(out.resolve()/'arena-allocation.json'),OMP_NUM_THREADS=str(a.threads),OMP_PROC_BIND='true',OMP_PLACES='cores')
argv=['numactl','--physcpubind='+('2' if a.threads==1 else f'2-{a.threads+1}'),'--membind=0',*a.command]
save('before.json',dict(boot=boot,ceu=ceu(),aer=before,image=accepted['image'],command=argv,backend=a.backend,threads=a.threads,executable_sha256=hashlib.sha256(Path(a.command[0]).read_bytes()).hexdigest()))
start=time.monotonic();proc=subprocess.Popen(argv,env=env,stdout=(out/'stdout').open('w'),stderr=(out/'stderr').open('w'),start_new_session=True)
try:rc=proc.wait(a.timeout)
except subprocess.TimeoutExpired:os.killpg(proc.pid,signal.SIGKILL);proc.wait();rc=-999
after=aer();afterlog=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
newlog=kernel_log_delta(log,afterlog)
ok=rc==0 and boot==Path('/proc/sys/kernel/random/boot_id').read_text().strip() and before==after and not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|CXL.*error|WARNING:|BUG:|Oops:',newlog,re.I)
(out/'new-dmesg.log').write_text(newlog)
save('result.json',dict(passed=ok,exit_code=rc,seconds=time.monotonic()-start,ceu=ceu(),aer_unchanged=before==after,boot_unchanged=boot==Path('/proc/sys/kernel/random/boot_id').read_text().strip()))
print(json.dumps(dict(out=str(out),passed=ok,exit_code=rc)))
raise SystemExit(0 if ok else 1)
