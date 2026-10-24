#!/usr/bin/env python3
"""Matched copy/locality experiments; unchanged native UC grants and application locks."""
import argparse,fcntl,gzip,hashlib,json,os,random,re,subprocess,time
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from capcxl_kernel_log import kernel_log_delta
p=argparse.ArgumentParser();p.add_argument('--suite',type=Path,required=True);p.add_argument('--activation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--smoke',action='store_true');p.add_argument('--reps',type=int,default=5);p.add_argument('--variants',default='baseline,copy64,locality');p.add_argument('--modes',default='dram-on,cxl-on');a=p.parse_args()
r=a.suite.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
sha=lambda b:hashlib.sha256(b).hexdigest()
def save(name,value): (out/name).write_text(json.dumps(value,indent=2)+'\n')
def require(ok,msg):
 if not ok:raise RuntimeError(msg)
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip();activation=json.loads((a.activation/'result.json').read_text());modules=json.loads((a.activation/'modules.json').read_text())
require(os.geteuid()==0 and os.uname().release=='6.18.0-rc5-capcxl-lam-20261017','Exact root/kernel required')
require(activation['passed'] and activation['native_cxl_hardware'] and activation['boot_id']==boot,'Current accepted activation required')
lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
for name,m in modules.items():require(sha(Path(m['path']).read_bytes())==m['sha256'] and Path('/sys/module',name,'srcversion').read_text().strip()==m['srcversion'],'module drift '+name)
for manifest in ['source-sha256.json','binary-sha256.json']:
 values=json.loads((r/manifest).read_text())
 for name,h in values.items():require(sha((r/name).read_bytes())==h,'suite file drift '+name)
 save(manifest,values)
def state():
 require(Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot,'boot changed')
 require(Path('/sys/module/capcxl_pid_windows/refcnt').read_text().strip()=='0','live window users')
 require(Path('/sys/bus/dax/drivers_autoprobe').read_text().strip()=='0' and not any((x/'driver').exists() for x in Path('/sys/bus/dax/devices').glob('*')),'raw DAX enabled')
 require(not any(Path('/sys/module',n).exists() for n in ['kmem','capcxl_windows','capcxl_pid_windows_test']),'unexpected driver')
 ceu=json.loads(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check').read_text());require(ceu==activation['ceu'] and ceu['state']=='ready','CEU changed')
 return ceu
def aer():return {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
def snapshot(text):
 h=sha(text.encode());path=out/'kernel-logs'/(h+'.txt.gz');path.parent.mkdir(exist_ok=True)
 if not path.exists():path.write_bytes(gzip.compress(text.encode(),mtime=0))
 return h
state();baseline_aer=aer();save('aer-before.json',baseline_aer)
lastlog=subprocess.check_output(['dmesg','--time-format','raw'],text=True);before_h=snapshot(lastlog)
save('identity.json',dict(boot_id=boot,kernel=os.uname().release,ceu=activation['ceu'],modules=modules,activation=str(a.activation),activation_sha256=sha((a.activation/'result.json').read_bytes()),runner_sha256=sha(Path(__file__).read_bytes()),cpu_pair=[8,10],numa_memory_node=0,cmdline=Path('/proc/cmdline').read_text(),governors={p.parent.name:p.read_text().strip() for p in Path('/sys/devices/system/cpu/cpufreq').glob('policy*/scaling_governor')},lscpu=subprocess.check_output(['lscpu'],text=True),initial_dmesg_sha256=before_h,started_utc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())))
conf=r/'harness/node.conf';conf.write_text('local_node_id=0\nnum_nodes=1\nnode0=127.0.0.1:19712:0:1073741824\n')
configs=[]
def add(family,args,label):configs.append(dict(family=family,args=list(map(str,args)),label=label))
if a.smoke:
 add('libpgas',[conf,64,64,512,'put'],'put64')
 add('memcached-pgas',[conf,32,50,200],'mixed32')
 add('tigon',[32,50,200],'mixed32')
 add('arvm',['--kind','mixed','--capacity',4096,'--steps',20],'mixed4k')
else:
 for n in [64,512,4096]:
  for op in ['get','put']:add('libpgas',[conf,1024,n,16384,op],op+str(n))
 for family in ['memcached-pgas','tigon']:
  for n in [64,512]:
   for pct in [100,95,50,0]:add(family,[conf,n,pct,4096] if family=='memcached-pgas' else [n,pct,4096],f'k{n}-r{pct}')
 for n in [4096,65536]:
  for kind in ['read','search','append','mixed']:add('arvm',['--kind',kind,'--capacity',n,'--steps',100],kind+str(n))
variants=a.variants.split(',');require(set(variants)<={'baseline','copy64','locality'} and len(variants)==len(set(variants)) and bool(variants),'invalid variants')
modes=a.modes.split(',');require(set(modes)<={'dram-off','dram-on','cxl-off','cxl-on'} and len(modes)==len(set(modes)),'invalid modes');require(1<=a.reps<=9,'repetitions')
plan=[];rng=random.Random(9917)
for rep in range(1 if a.smoke else a.reps):
 groups=list(configs);rng.shuffle(groups)
 for config in groups:
  order=modes[rep%len(modes):]+modes[:rep%len(modes)]
  for mode in order:
   shift=(rep+configs.index(config))%len(variants)
   for variant in variants[shift:]+variants[:shift]:
    if variant!='locality' or config['family'] in ['tigon','arvm','memcached-pgas']:plan.append(dict(rep=rep,mode=mode,variant=variant,**config))
save('plan.json',plan);results=[]
try:
 for index,job in enumerate(plan):
  state();backend,lam=job['mode'].split('-');family=job['family'];variant=job['variant'];label=f'{index:04d}-{family}-{job["label"]}-{job["mode"]}-{variant}-r{job["rep"]}'
  binary={'libpgas':'pgas','memcached-pgas':'memcached','gapbs':'gapbs','tigon':'tigon'}.get(family)
  argv=[str(r/'bin'/binary)] if binary else ['python3',str(r/'sources/damer/workloads/agent_sharing/lam_bench.py')]
  argv=['numactl','--membind=0',*argv,*job['args']]
  env=dict(os.environ,CAPCXL_BENCH_BACKEND=backend,CAPCXL_BENCH_LAM=lam,CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',CAPCXL_MALLOC_LOCK_FD=str(lock.fileno()),CAPCXL_APP_CHECK='1',CAPCXL_BENCH_LIBRARY=str(r/'bin/liblam_arena.so'),OMP_NUM_THREADS='1',LD_LIBRARY_PATH=str(r/'bin'),CAPCXL_WORKLOAD_OPT=variant)
  save('active-job.json',dict(index=index,label=label,argv=argv,job=job));start=time.monotonic()
  with (out/(label+'.log')).open('w') as log:
   run=subprocess.run(argv,env=env,pass_fds=(lock.fileno(),),stdout=log,stderr=subprocess.STDOUT,timeout=180)
  text=(out/(label+'.log')).read_text();require(run.returncode==0,'job failed '+label)
  rows=[json.loads(x.removeprefix('LAM_WORKLOAD_RESULT ')) for x in text.splitlines() if x.startswith('LAM_WORKLOAD_RESULT ')]
  require(len(rows)==1,'missing/duplicate result '+label);row=rows[0]
  require(row['passed'] and row['family']==family and row['backend']==backend and row['lam_enabled']==(lam=='on'),'wrong result scope')
  require(row['owner_pid']!=row['recipient_pid'] and row['different_va'] and row['owner_tagged']==(lam=='on') and row['recipient_tagged']==(lam=='on'),'not two tagged processes')
  require(row['pregrant_denied']==(backend=='cxl') and row['revoked_fault']==(backend=='cxl'),'grant/revoke coverage')
  require(row['wall_ns']>0 and row['operations']==sum(w['operations'] for w in row['workers']) and all(w['ns']>0 for w in row['workers']),'bad measurement')
  metrics=[json.loads(x.removeprefix('WORKLOAD_OPT_RESULT ')) for x in text.splitlines() if x.startswith('WORKLOAD_OPT_RESULT ')]
  require(len(metrics)==2 and {m['role'] for m in metrics}=={0,1},'missing worker optimization metrics')
  for m in metrics:
   require(m['variant']==variant and m['family']==family,'wrong implementation')
   expected=(row['config']['keys']*8 if variant=='locality' else 0) if family=='tigon' else (row['config']['capacity']*(3 if variant=='locality' else 2) if variant!='baseline' else 0) if family=='arvm' else 0
   require(m['private_element_bytes']==expected,'unaccounted private bytes')
   require(m['copy_read_calls']+m['copy_write_calls']>0 or family=='arvm','missing copy path')
   require(variant!='baseline' or (m['explicit_read_words']==0 and m['explicit_write_words']==0),'baseline used explicit words')
   require(not (variant=='locality' and family in ['tigon','memcached-pgas']) or (m['explicit_read_words']==0 and m['explicit_write_words']==0),'locality changed small-record copy path')
  state();after=aer();require(after==baseline_aer,'AER changed')
  current=subprocess.check_output(['dmesg','--time-format','raw'],text=True);delta=kernel_log_delta(lastlog,current)
  require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I),'kernel/hardware error')
  after_h=snapshot(current)
  result=dict(index=index,label=label,job=job,seconds=time.monotonic()-start,result=row,optimization_metrics=metrics,before_log_sha256=before_h,after_log_sha256=after_h,kernel_delta=delta,aer_unchanged=True,window_refcnt_after=0)
  results.append(result);save('results.json',results);lastlog=current;before_h=after_h
  print(f'PASS {index+1}/{len(plan)} {label} {row["wall_ns"]/1e6:.3f} ms',flush=True)
 save('aer-after.json',aer());save('result.json',dict(passed=True,boot_id=boot,smoke=a.smoke,jobs=len(results),configurations=len(configs),repetitions=1 if a.smoke else a.reps,modes=modes,variants=variants,ceu=state(),finished_utc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())))
except BaseException as e:
 save('failure.json',dict(error=str(e),completed_jobs=len(results),boot_id=boot));raise
