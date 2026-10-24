#!/usr/bin/env python3
"""Guard-page, permission, integrity and update controls; all on DRAM/model."""
import argparse,hashlib,json,os,signal,subprocess,resource
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
resource.setrlimit(resource.RLIMIT_CORE,(0,0))
p=argparse.ArgumentParser();p.add_argument('--suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();r=a.suite.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
h=r/'harness';pg=r/'sources/splash/src/libpgas';tests=ROOT/'sw/workloads/uc_optimization';rows=[]
commands=[]
def build(name,args):
 commands.append(list(map(str,args)))
 with (out/(name+'-build.log')).open('w') as f:subprocess.run(commands[-1],stdout=f,stderr=subprocess.STDOUT,check=True)
link=['-L'+str(r/'bin'),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,'+str(r/'bin'),'-pthread','-lrt'];wrap=['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']]
build('pgas-control',['cc','-O2','-std=c11','-I'+str(h),'-I'+str(pg/'include'),tests/'pgas_control.c',r/'bin/pgas_adapter.o',*wrap,r/'build/pgas/libpgas.a',*link,'-o',out/'pgas-control'])
mc=r/'sources/splash/src/memcached-cxl-pgas'
build('memcached-control',['cc','-O2','-std=c11','-I'+str(h),'-I'+str(pg/'include'),'-I'+str(mc/'include'),tests/'memcached_control.c',mc/'src/memcached_interceptor.c',r/'bin/pgas_adapter.o',*wrap,r/'build/pgas/libpgas.a',*link,'-o',out/'memcached-control'])
for variant in ['baseline','copy64','locality']:
 env=dict(os.environ,CAPCXL_BENCH_BACKEND='dram',CAPCXL_BENCH_LAM='off',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',CAPCXL_WORKLOAD_OPT=variant,CAPCXL_APP_CHECK='1',CAPCXL_BENCH_LIBRARY=str(r/'bin/liblam_arena.so'),LD_LIBRARY_PATH=str(r/'bin'),OMP_NUM_THREADS='1')
 cases=[('boundary',[r/'bin/test_copy'],'COPY_BOUNDARY_RESULT'),('pgas-permissions',[out/'pgas-control',h/'node.conf'],'PGAS_CONTROL_RESULT')]
 cases.append(('memcached-permissions',[out/'memcached-control',h/'node.conf'],'MEMCACHED_CONTROL_RESULT'))
 cases += [('arvm-'+c,['python3',tests/'arvm_control.py','--suite',r,'--case',c],'ARVM_CONTROL_RESULT') for c in ['revoke','corrupt','overflow','conflict']]
 for name,args,marker in cases:
  argv=list(map(str,args))
  with (out/(variant+'-'+name+'.log')).open('w') as f:proc=subprocess.run(argv,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=45)
  text=(out/(variant+'-'+name+'.log')).read_text();assert proc.returncode==0 and marker in text,(variant,name,proc.returncode)
  rows.append(dict(variant=variant,name=name,argv=argv,passed=True,returncode=proc.returncode));print(variant,name,'PASS',flush=True)
# The established dropped-update controls must continue to detect corruption
# under both optimized modes, including Tigon's cached immutable directory.
for variant in ['copy64','locality']:
 env=dict(os.environ,CAPCXL_WORKLOAD_OPT=variant)
 target=out/('semantic-'+variant)
 with (out/('semantic-'+variant+'.log')).open('w') as f:
  proc=subprocess.run(['python3',str(h/'negative.py'),'--suite',str(r),'--output',str(target)],env=env,stdout=f,stderr=subprocess.STDOUT,timeout=180)
 assert proc.returncode==0 and json.loads((target/'result.json').read_text())['passed'],variant
# A valid but wrong cached row must fail the read-only trace oracle.
t=r/'sources/tigon';source=(h/'tigon.cpp').read_text();old=':(char*)bs_base()+directory[k]';assert source.count(old)==1
(out/'wrong-directory.cpp').write_text(source.replace(old,':(char*)bs_base()+directory[0]'))
build('wrong-directory',['g++','-O2','-std=c++17','-I'+str(h),'-I'+str(t),'-I'+str(t/'dependencies/cxlalloc'),out/'wrong-directory.cpp',*link,'-lglog','-lgflags','-o',out/'wrong-directory'])
env=dict(os.environ,CAPCXL_WORKLOAD_OPT='locality',CAPCXL_BENCH_BACKEND='dram',CAPCXL_BENCH_LAM='off',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',LD_LIBRARY_PATH=str(r/'bin'))
with (out/'wrong-directory.log').open('w') as f:result=subprocess.run([str(out/'wrong-directory'),'32','100','200'],env=env,stdout=f,stderr=subprocess.STDOUT,timeout=30)
text=(out/'wrong-directory.log').read_text();assert result.returncode and 'read-only trace checksum' in text and 'LAM_WORKLOAD_RESULT ' not in text
extra=[dict(name='wrong-directory',oracle='read-only trace checksum',returncode=result.returncode)]
for name,old,new in [('omit-tail','while(n--)*d++=*s++;','/* deliberately omit the tail */'),('overrun','while(n>=8)','while(n)')]:
 text=(h/'copy.c').read_text();assert text.count(old)==2;mutant=out/(name+'.c');mutant.write_text(text.replace(old,new))
 build(name,['cc','-O2','-std=c11','-I'+str(h),mutant,h/'test_copy.c','-o',out/name])
 with (out/(name+'.log')).open('w') as f:result=subprocess.run([str(out/name)],env=dict(env,CAPCXL_WORKLOAD_OPT='copy64'),stdout=f,stderr=subprocess.STDOUT,timeout=20)
 assert result.returncode==(-6 if name=='omit-tail' else -11),name
 assert 'COPY_BOUNDARY_RESULT ' not in (out/(name+'.log')).read_text()
 extra.append(dict(name=name,oracle='assertion' if name=='omit-tail' else 'guard-page SIGSEGV',returncode=result.returncode))
(out/'commands.json').write_text(json.dumps(commands,indent=2)+'\n')
(out/'result.json').write_text(json.dumps(dict(passed=True,controls=rows,semantic_modes=['copy64','locality'],extra_mutants=extra,native_cxl_hardware=False,source_sha256={str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in tests.glob('*') if p.is_file()}),indent=2)+'\n')
