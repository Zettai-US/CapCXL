#!/usr/bin/env python3
"""Run explicit real-DAX/DRAM application comparisons; never reboot or flash."""
import argparse,hashlib,json,os,platform,random,re,subprocess,sys,time
from pathlib import Path
sys.path.append(str(Path(__file__).resolve().parents[2]/'tools'))
import capcxl_kernel_log
import capcxl_hardware_profile
p=argparse.ArgumentParser();p.add_argument('--root',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--reps',type=int,default=7);p.add_argument('--families',nargs='+',default=['graph','pgas','memcached','arvm','tigon']);p.add_argument('--resume',action='store_true');p.add_argument('--native-acceptance',type=Path);p.add_argument('--profile',type=Path);a=p.parse_args()
r=a.root.resolve();o=a.output.resolve();o.mkdir(parents=True,exist_ok=a.resume);assert 5<=a.reps<=15
guard=Path(__file__).resolve().with_name('run_guarded.py')
cases=[]
def add(name,family,backend,threads,cmd,**extra):cases.append(dict(name=name,family=family,backend=backend,threads=threads,cmd=list(map(str,cmd)),**extra))
for backend in ['dax','dram']:
 if 'graph' in a.families:
  for n in [4096,65536,524288]:
   for alg in ['bfs','pr','sssp','cc','tc']:
    for t in ([1] if alg in ['sssp','cc'] else [1,4]):add(f'{backend}-graph-{alg}-n{n}-t{t}','graph',backend,t,[r/'graph-bench',r/'node.conf',n,8,a.reps,alg])
 if 'pgas' in a.families:
  for b in [64,4096,32768]:
   for op in ['get','put','atomic']:
    if op=='atomic' and b!=64:continue
    add(f'{backend}-pgas-{op}-b{b}','pgas',backend,1,[r/'pgas-bench',r/'node.conf',b,a.reps,op])
 if 'pgas-update' in a.families:
  for b in [64,4096,32768]:add(f'{backend}-pgas-put-change-b{b}','pgas',backend,1,[r/'pgas-bench-update',r/'node.conf',b,a.reps,'put-change'])
 if 'memcached' in a.families:
  for b,keys in [(128,4096),(4096,4096),(32768,8192)]:
   for pct in [100,95,50,0]:add(f'{backend}-mc-b{b}-r{pct}','memcached',backend,1,[r/'memcached-bench',r/'node.conf',keys,b,pct,10000,a.reps])
 if 'arvm' in a.families:
  for cap in [4096,65536,1048576]:
   for kind in ['read','search','append','mixed']:
    for w in [1,2,4]:
     name=f'{backend}-arvm-{kind}-b{cap}-w{w}'
     add(name,'arvm',backend,4,['/usr/bin/python3',r/'sources/damer/workloads/agent_sharing/arvm_bench.py','--output',o/(name+'-data'),'--workers',w,'--capacity',cap,'--steps',50,'--reps',a.reps,'--kind',kind])
 if 'tigon' in a.families:
  for keys in [4096,65536]:
   for pct in [100,95,50,0]:
    for workers in [1,4]:
     for rep in range(a.reps):
      for j in range(2):
       mode=(rep+j)%2;name=f'{backend}-tigon-rmw-k{keys}-r{pct}-w{workers}-rep{rep}-m{mode}'
       add(name,'tigon',backend,8,[r/'build/tigon-final/bench_ycsb','--logtostderr=1','--id=0','--servers=127.0.0.1:19812',f'--threads={workers}','--io=1','--partition_num=1','--protocol=TwoPLPasha','--query=rmw',f'--keys={keys}',f'--read_write_ratio={pct}','--read_only_ratio=0','--cross_ratio=0','--cxl_backend=dax','--cxl_memory_resource=/dev/dax0.0','--pre_migrate=All','--enable_scc=1','--scc_mechanism=NoOP','--migration_policy=Eagerly','--use_cxl_transport=1','--time_to_run=7','--time_to_warmup=2','--cpu_affinity=0'],app_check=mode,rep=rep,keys=keys,read_pct=pct,workers=workers)
# Alternate modes are already paired within each graph/API/agent process.
# Keep Tigon's matched repetitions adjacent; randomize groups, not individual modes.
groups={}
for c in cases:groups.setdefault(re.sub(r'-m[01]$','',c['name']),[]).append(c)
order=list(groups.values());random.Random(9917).shuffle(order);cases=[c for g in order for c in g]
manifest=dict(reps=a.reps,cases=cases,hardware_switch=False,reboot=False,binary_sha256={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in [r/'graph-bench',r/'pgas-bench',r/'pgas-bench-update',r/'memcached-bench',r/'build/tigon-final/bench_ycsb'] if p.exists()})
if a.native_acceptance:manifest['native_acceptance']=dict(path=str(a.native_acceptance.resolve()),sha256=hashlib.sha256(a.native_acceptance.read_bytes()).hexdigest())
if a.profile:manifest['profile']=dict(path=str(a.profile.resolve()),sha256=hashlib.sha256(a.profile.read_bytes()).hexdigest())
if a.resume:assert json.loads((o/'manifest.json').read_text())==manifest
else:(o/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
runtime=r/'sources/damer/workloads/agent_sharing'
frozen={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in [*runtime.glob('*.py'),runtime/'build/libdamer_cxl_lock.so',guard,Path(capcxl_kernel_log.__file__),Path(capcxl_hardware_profile.__file__),Path(__file__)]}
if a.resume:assert json.loads((o/'runtime-sha256.json').read_text())==frozen
else:
 (o/'runtime-sha256.json').write_text(json.dumps(frozen,indent=2)+'\n')
 (o/'environment.json').write_text(json.dumps(dict(utc_start=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),kernel=platform.release(),boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),cpuinfo=Path('/proc/cpuinfo').read_text().split('\n\n')[0],governors={str(p):p.read_text().strip() for p in Path('/sys/devices/system/cpu').glob('cpu[2-9]/cpufreq/scaling_governor')}),indent=2)+'\n')
results=[]
for index,c in enumerate(cases):
 if a.resume and (o/c['name']/'rows.json').exists():
  rows=json.loads((o/c['name']/'rows.json').read_text());assert json.loads((o/c['name']/'result.json').read_text())['passed'];results.extend(rows);continue
 print(f'{index+1}/{len(cases)} {c["name"]}',flush=True)
 acceptance=['--native-acceptance',str(a.native_acceptance.resolve())] if a.native_acceptance else []
 if a.profile:acceptance+=['--profile',str(a.profile.resolve())]
 cmd=['python3',str(guard),'--out',str(o/c['name']),'--backend',c['backend'],'--threads',str(c['threads']),'--app-check',str(c.get('app_check',1)),*acceptance,*c['cmd']]
 run=subprocess.run(cmd,capture_output=True,text=True);(o/(c['name']+'-guard.log')).write_text(run.stdout+run.stderr)
 if run.returncode:raise RuntimeError('Failed case '+c['name'])
 stdout=(o/c['name']/'stdout').read_text();stderr=(o/c['name']/'stderr').read_text()
 if c['family']=='tigon':
  assert 'CAPCXL_YCSB_CONTENT_PASS' in stderr
  stats=json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})',stderr)[-1]);throughput=float(re.findall(r'average commit: ([0-9.e+]+)',stderr)[-1]);assert throughput>0 and stats['scc_reads']>0 and stats['request_reads']+stats['request_writes']>0
  rows=[dict(family='tigon-ycsb',ns=1e9/throughput,throughput=throughput,app_check=c['app_check'],rep=c['rep'],keys=c['keys'],read_pct=c['read_pct'],workers=c['workers'],verified=True,**{k:v for k,v in stats.items() if k!='app_check'})]
 else:
  rows=[json.loads(line[7:]) for line in stdout.splitlines() if line.startswith('RESULT ')]
  assert len(rows)==2*a.reps and all(x['verified'] and x['ns']>0 for x in rows)
  for rep in range(a.reps):
   pair=[x for x in rows if x['rep']==rep];assert len(pair)==2 and pair[0]['checksum']==pair[1]['checksum']
 for row in rows:row.update(backend=c['backend'],case=c['name']);results.append(row)
 (o/c['name']/'rows.json').write_text(json.dumps(rows)+'\n')
 with (o/'measurements.jsonl').open('w') as f:
  for row in results:f.write(json.dumps(row)+'\n')
 (o/'progress.json').write_text(json.dumps(dict(completed=index+1,total=len(cases),measurements=len(results),last=c['name']))+'\n')
assert frozen=={p:hashlib.sha256(Path(p).read_bytes()).hexdigest() for p in frozen}
(o/'DONE.json').write_text(json.dumps(dict(passed=True,cases=len(cases),measurements=len(results)))+'\n')
