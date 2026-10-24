#!/usr/bin/env python3
"""Build four matched workload paths from a hash-verified native baseline suite."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--baseline-suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();base=a.baseline_suite.resolve();out=a.output.resolve()
 for name in ['source-sha256.json','binary-sha256.json']:
  for n,h in json.loads((base/name).read_text()).items():assert sha(base/n)==h,n
 shutil.copytree(base,out)
 for name in ['source-sha256.json','binary-sha256.json']:shutil.copy2(base/name,out/('parent-'+name))
 h=out/'harness';pg=out/'sources/splash/src/libpgas';t=out/'sources/tigon';ar=out/'sources/damer/workloads/agent_sharing';b=out/'bin'
 for f in (ROOT/'sw/workloads/uc_optimization').glob('*'):
  if f.is_file():shutil.copy2(f,h/f.name)
 sys.path.insert(0,str(h));from patch_sources import patch_suite
 patch_suite(out)
 shutil.copy2(h/'arvm.py',ar/'lam_bench.py');shutil.copy2(h/'arvm_arena.py',ar/'arvm_arena.py')
 commands=[]
 def run(args):commands.append(list(map(str,args)));subprocess.run(commands[-1],check=True)
 run(['cc','-std=c11','-O2','-g','-fPIC','-shared','-Wall','-Wextra','-Wno-misleading-indentation','-I'+str(out/'runtime'),h/'arena.c',h/'copy.c','-L'+str(b),'-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-pthread','-ldl','-o',b/'liblam_arena.so'])
 run(['cmake','-S',pg,'-B',out/'build/pgas-opt','-DPGAS_BUILD_TESTS=OFF','-DPGAS_BUILD_EXAMPLES=OFF','-DPGAS_BUILD_SHARED=OFF','-DCMAKE_BUILD_TYPE=Release','-DCMAKE_C_FLAGS=-I'+str(h)])
 run(['cmake','--build',out/'build/pgas-opt','--target','pgas_static','-j4'])
 # Keep the established archive path usable by the semantic test builder.
 shutil.copy2(out/'build/pgas-opt/libpgas.a',out/'build/pgas/libpgas.a')
 inc=['-I'+str(h),'-I'+str(pg/'include')];link=[out/'build/pgas/libpgas.a','-L'+str(b),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-pthread','-lrt'];wrap=['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']]
 for name in ['pgas','memcached']:
  mc=out/'sources/splash/src/memcached-cxl-pgas';extra=[] if name=='pgas' else ['-I'+str(mc/'include'),mc/'src/memcached_interceptor.c']
  run(['cc','-std=gnu11','-O2','-g',*inc,h/(name+'.c'),*extra,b/'pgas_adapter.o',*wrap,*link,'-o',b/name])
 run(['g++','-std=c++17','-O2','-g','-I'+str(h),'-I'+str(t),'-I'+str(t/'dependencies/cxlalloc'),h/'tigon.cpp','-L'+str(b),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-lglog','-lgflags','-pthread','-o',b/'tigon'])
 run(['cc','-std=c11','-O2','-g','-Wall','-Wextra','-Werror',h/'test_copy.c',h/'copy.c','-o',b/'test_copy'])
 shutil.copy2(__file__,out/'reproduction/build_capcxl_workload_optimization.py')
 sources={str(p.relative_to(out)):sha(p) for d in ['harness','sources','runtime','driver','reproduction'] for p in (out/d).rglob('*') if p.is_file() and '.git' not in p.parts and '__pycache__' not in p.parts and 'build' not in p.relative_to(out/d).parts}
 artifacts={str(p.relative_to(out)):sha(p) for p in b.iterdir() if p.is_file()};artifacts.update({str(p.relative_to(out)):sha(p) for p in [ar/'build/libdamer_cxl_lock.so',ar/'build/provenance.json',out/'build/pgas/libpgas.a']})
 for name,data in [('source-sha256.json',sources),('binary-sha256.json',artifacts),('optimization-build.json',dict(commands=commands,parent_suite=str(base),parent_source_manifest_sha256=sha(base/'source-sha256.json'),parent_binary_manifest_sha256=sha(base/'binary-sha256.json'),native_hardware_executed=False))]:(out/name).write_text(json.dumps(data,indent=2)+'\n')
 print('WORKLOAD_OPT_BUILD_PASS',flush=True)
if __name__=='__main__':main()
