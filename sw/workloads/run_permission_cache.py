#!/usr/bin/env python3
"""Matched Tigon permission-cache experiments on the unchanged accepted image."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import random
import re
import subprocess
import sys

p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--root',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
p.add_argument('--repeats',type=int,default=7)
p.add_argument('--native-acceptance',type=Path,required=True)
p.add_argument('--profile',type=Path)
p.add_argument('--resume',action='store_true')
p.add_argument('--large-only',action='store_true')
p.add_argument('--cache-entries',type=int,nargs='+',default=[64,16384])
a=p.parse_args();assert 5<=a.repeats<=15
assert len(set(a.cache_entries))==len(a.cache_entries) and all(0<n<=65536 and not n&(n-1) for n in a.cache_entries)
root=a.root.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=a.resume)
guard=root/'run_guarded.py';binary=root/'build/bench_ycsb'
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def save(path,value):path.write_text(json.dumps(value,indent=2)+'\n')
modes=[('off',0,0),('uncached',1,0)]+[(f'cache{n}',1,n) for n in a.cache_entries]
groups=[(tier,keys,workers,rep) for tier in ('dram','dax')
        for keys,workers in ([(65536,4)] if a.large_only else [(4096,1),(65536,4)]) for rep in range(a.repeats)]
random.Random(27183).shuffle(groups)
cases=[]
for tier,keys,workers,rep in groups:
 for shift in range(len(modes)):
  mode,checking,entries=modes[(rep+shift)%len(modes)]
  cases.append(dict(name=f'{tier}-k{keys}-w{workers}-r{rep}-{mode}',backend=tier,
                    keys=keys,workers=workers,rep=rep,mode=mode,app_check=checking,entries=entries))
sources={str(path):sha(path) for path in (binary,guard,root/'capcxl_kernel_log.py',root/'capcxl_hardware_profile.py',
            root/'tigon_cxlalloc.cpp',Path(__file__).resolve(),a.native_acceptance.resolve())}
if a.profile:sources[str(a.profile.resolve())]=sha(a.profile)
profile_args=['--profile',str(a.profile.resolve())] if a.profile else []
manifest=dict(cases=cases,repeats=a.repeats,sha256=sources,kernel=os.uname().release,
    boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),read_pct=95,
    threads_bound=list(range(2,10)),nominal_seconds=7,warmup_seconds=2,
    frequency_fixed=False,counters_scope='entire process including initialization/warmup',
    cache_storage='8-way page-indexed object descriptors; 32 bytes/entry plus one replacement byte/set; allocated per checking thread only',
    semantics='all on modes retain shared lock; positive descriptors invalidate on every adapter mutation; fork disables cache')
if a.resume:assert json.loads((out/'manifest.json').read_text())==manifest
else:save(out/'manifest.json',manifest)
rows=[]
for number,case in enumerate(cases,1):
 dest=out/case['name']
 if a.resume and (dest/'row.json').exists():
  assert json.loads((dest/'result.json').read_text())['passed']
  rows.append(json.loads((dest/'row.json').read_text()));continue
 args=[str(binary),'--logtostderr=1','--id=0','--servers=127.0.0.1:19812',
       f"--threads={case['workers']}",'--io=1','--partition_num=1','--protocol=TwoPLPasha',
       '--query=rmw',f"--keys={case['keys']}",'--read_write_ratio=95','--read_only_ratio=0',
       '--cross_ratio=0','--cxl_backend=dax','--cxl_memory_resource=/dev/dax0.0',
       '--pre_migrate=All','--enable_scc=1','--scc_mechanism=NoOP','--migration_policy=Eagerly',
       '--use_cxl_transport=1','--time_to_run=7','--time_to_warmup=2','--cpu_affinity=0']
 command=[sys.executable,str(guard),'--out',str(dest),'--backend',case['backend'],
          '--threads','8','--app-check',str(case['app_check']),
          '--native-acceptance',str(a.native_acceptance.resolve()),*profile_args,*args]
 env=dict(os.environ,CAPCXL_PERM_CACHE_ENTRIES=str(case['entries']))
 print(f"{number}/{len(cases)} {case['name']}",flush=True)
 result=subprocess.run(command,env=env,capture_output=True,text=True)
 (out/(case['name']+'-guard.log')).write_text(result.stdout+result.stderr)
 assert result.returncode==0,(case,result.stderr)
 log=(dest/'stderr').read_text()
 assert 'CAPCXL_YCSB_CONTENT_PASS' in log
 stats=json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})',log)[-1])
 throughput=float(re.findall(r'average commit: ([0-9.e+]+)',log)[-1])
 assert throughput>0 and stats['app_check']==case['app_check']
 assert stats['permission_cache_entries']==case['entries']
 if case['entries']:assert stats['permission_cache_hits']>0 and stats['permission_cache_process_local']
 if case['app_check']:assert stats['permission_cache_misses']>0
 row=dict(case,throughput=throughput,ns_per_commit=1e9/throughput,verified=True,stats=stats)
 save(dest/'row.json',row);rows.append(row)
 save(out/'measurements.json',rows)
 save(out/'progress.json',dict(completed=number,total=len(cases)))
assert sources=={name:sha(Path(name)) for name in sources}
save(out/'DONE.json',dict(passed=True,jobs=len(cases),samples=len(rows)))
