#!/usr/bin/env python3
"""Five semantic corruptions, DRAM only. Compilation failures never count."""
import argparse,hashlib,json,os,signal,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();r=a.suite.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
h=r/'harness';pg=r/'sources/splash/src/libpgas';t=r/'sources/tigon';mc=r/'sources/splash/src/memcached-cxl-pgas'
def build(name,argv):
 with (out/(name+'-build.log')).open('w') as log:subprocess.run(list(map(str,argv)),stdout=log,stderr=subprocess.STDOUT,check=True)
link=['-L'+str(r/'bin'),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,'+str(r/'bin'),'-pthread'];inc=['-I'+str(h),'-I'+str(pg/'include')];wrap=['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']]
mutants=[('pgas','pgas.c','bs_require(!pgas_put(&ctx,objects[k],buf,bytes),"put");','/* deliberately omit timed PUT */;','shared payload bytes',[r/'harness/node.conf',64,64,512,'put']),('memcached','memcached.c','.delta=1','.delta=0','both-process increment total',[r/'harness/node.conf',32,50,200]),('tigon','tigon.cpp','fill(value,n+1)','fill(value,n)','shared YCSB final state',[32,50,200]),('gapbs','graph.cpp','graph.BuildFromEdgeList(edges,n,false);','auto broken=edges;broken.resize(1);graph.BuildFromEdgeList(broken,n,false);','VALIDATION_FAILED',[r/'harness/node.conf',256,'bfs']),('arvm','arvm.py',"text=f'agent-{role}:{i}\\n'","text=''",'AssertionError',['--kind','mixed','--capacity',4096,'--steps',20])]
results=[]
for name,file,old,new,oracle,args in mutants:
 source=(h/file).read_text();assert source.count(old)==1;(out/file).write_text(source.replace(old,new));exe=out/name
 if name in ['pgas','memcached']:
  extra=[] if name=='pgas' else ['-I'+str(mc/'include'),mc/'src/memcached_interceptor.c']
  build(name,['cc','-O2','-std=gnu11',*inc,out/file,*extra,r/'bin/pgas_adapter.o',*wrap,r/'build/pgas/libpgas.a',*link,'-lrt','-o',exe]);argv=[str(exe)]
 elif name=='gapbs':
  build(name,['g++','-O2','-std=c++17','-fopenmp',*inc,'-I'+str(r/'sources/splash/src/gapbs-cxl-pgas/include'),out/file,r/'bin/pgas_adapter.o',*wrap,r/'build/pgas/libpgas.a',*link,'-lrt','-o',exe]);argv=[str(exe)]
 elif name=='tigon':
  build(name,['g++','-O2','-std=c++17','-I'+str(h),'-I'+str(t),'-I'+str(t/'dependencies/cxlalloc'),out/file,*link,'-lglog','-lgflags','-o',exe]);argv=[str(exe)]
 else:argv=['python3',str(out/file)]
 env=dict(os.environ,CAPCXL_BENCH_BACKEND='dram',CAPCXL_BENCH_LAM='off',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',CAPCXL_APP_CHECK='1',CAPCXL_BENCH_LIBRARY=str(r/'bin/liblam_arena.so'),PYTHONPATH=str(r/'sources/damer/workloads/agent_sharing'),LD_LIBRARY_PATH=str(r/'bin'),OMP_NUM_THREADS='1')
 with (out/(name+'.log')).open('w') as log:
  proc=subprocess.Popen([*argv,*map(str,args)],env=env,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
  try:code=proc.wait(timeout=20)
  except subprocess.TimeoutExpired:os.killpg(proc.pid,signal.SIGKILL);proc.wait();raise
 text=(out/(name+'.log')).read_text();assert code!=0 and oracle in text and 'LAM_WORKLOAD_RESULT ' not in text,(name,code,text)
 results.append(dict(name=name,detected=True,oracle=oracle,exit_code=code,source_sha256=hashlib.sha256((out/file).read_bytes()).hexdigest(),backend='dram',native_cxl_hardware=False));print(name,'DETECTED',flush=True)
(out/'result.json').write_text(json.dumps(dict(passed=True,mutations=results),indent=2)+'\n')
