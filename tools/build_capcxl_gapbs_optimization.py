#!/usr/bin/env python3
"""Build matched native GAPBS controls from a hash-verified accepted suite."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--baseline-suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 base=a.baseline_suite.resolve();out=a.output.resolve()
 for manifest in ['source-sha256.json','binary-sha256.json']:
  for n,h in json.loads((base/manifest).read_text()).items():assert sha(base/n)==h,n
 shutil.copytree(base,out)
 (out/'baseline-source-sha256.json').write_bytes((base/'source-sha256.json').read_bytes())
 (out/'baseline-binary-sha256.json').write_bytes((base/'binary-sha256.json').read_bytes())
 (out/'baseline-runtime').mkdir();(out/'baseline-bin').mkdir()
 old=(base/'runtime/capcxl_shared_malloc.c').read_text()
 assert 'struct capcxl_pid_window window;' in old and 'capcxl_shared_record_bytes' not in old
 (out/'baseline-runtime/capcxl_shared_malloc.c').write_text(old+'\n/* Diagnostic only; allocation/access behavior is unchanged. */\nsize_t capcxl_shared_record_bytes(void) { return sizeof(struct allocation); }\n')
 shutil.copy2(base/'runtime/capcxl_shared_malloc.h',out/'baseline-runtime/capcxl_shared_malloc.h')
 for n in ['capcxl_shared_malloc.c','capcxl_shared_malloc.h','capcxl_shared_record.h']:
  shutil.copy2(ROOT/'sw/runtime'/n,out/'runtime'/n)
 for n in ['graph.cpp','graph_optimization.py']:
  shutil.copy2(ROOT/'sw/workloads/lam_shared'/n,out/'harness'/n)
 sys.path.insert(0,str(out/'harness'))
 from graph_optimization import patch_graph
 patch_graph(out/'sources/splash/src/gapbs-cxl-pgas/include/pgas_graph.h')
 (out/'reproduction').mkdir(exist_ok=True)
 shutil.copy2(__file__,out/'reproduction/build_capcxl_gapbs_optimization.py')
 commands=[]
 def run(argv):
  commands.append(list(map(str,argv)));subprocess.run(commands[-1],check=True)
 for source,dest in [('baseline-runtime','baseline-bin'),('runtime','bin')]:
  run(['cc','-std=c11','-O2','-g','-fPIC','-shared','-Wall','-Wextra','-Werror',out/source/'capcxl_shared_malloc.c','-pthread','-o',out/dest/'libcapcxl_shared_malloc.so'])
 pg=out/'sources/splash/src/libpgas';h=out/'harness';binary=out/'bin'
 run(['g++','-std=c++17','-O2','-g','-fopenmp','-I'+str(h),'-I'+str(pg/'include'),'-I'+str(out/'sources/splash/src/gapbs-cxl-pgas/include'),h/'graph.cpp',binary/'pgas_adapter.o',*['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']],out/'build/pgas/libpgas.a','-L'+str(binary),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-pthread','-lrt','-o',binary/'gapbs'])
 sources={str(p.relative_to(out)):sha(p) for d in ['harness','sources','runtime','driver','baseline-runtime','reproduction'] for p in (out/d).rglob('*') if p.is_file() and '.git' not in p.parts and '__pycache__' not in p.parts and 'build' not in p.relative_to(out/d).parts}
 artifacts={str(p.relative_to(out)):sha(p) for d in ['bin','baseline-bin'] for p in (out/d).iterdir() if p.is_file()}
 (out/'source-sha256.json').write_text(json.dumps(sources,indent=2)+'\n')
 (out/'binary-sha256.json').write_text(json.dumps(artifacts,indent=2)+'\n')
 (out/'optimization-build.json').write_text(json.dumps(dict(commands=commands,baseline_suite=str(base),baseline_source_manifest_sha256=sha(base/'source-sha256.json'),native_hardware_executed=False,variants=['baseline104','compact32','snapshot32','index-cache32']),indent=2)+'\n')
 print('GAPBS_OPTIMIZATION_BUILD_PASS',flush=True)
if __name__=='__main__':main()
