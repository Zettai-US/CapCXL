#!/usr/bin/env python3
"""Build isolated, hash-pinned Tigon row-shadow suite from an accepted suite."""
import argparse,hashlib,json,shutil,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--baseline-suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();src=a.baseline_suite.resolve();out=a.output.resolve()
 for n in ['source-sha256.json','binary-sha256.json']:
  for f,h in json.loads((src/n).read_text()).items():
   if sha(src/f)!=h:raise ValueError('Baseline suite drift: '+f)
 shutil.copytree(src,out,ignore=shutil.ignore_patterns('__pycache__'))
 shutil.copy2(ROOT/'sw/workloads/lam_shared/tigon.cpp',out/'harness/tigon.cpp')
 cmd=['g++','-std=c++17','-O2','-g','-I'+str(out/'harness'),'-I'+str(out/'sources/tigon'),
      '-I'+str(out/'sources/tigon/dependencies/cxlalloc'),str(out/'harness/tigon.cpp'),
      '-L'+str(out/'bin'),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN',
      '-lglog','-lgflags','-pthread','-o',str(out/'bin/tigon')]
 subprocess.run(cmd,check=True)
 for n,f in [('source-sha256.json','harness/tigon.cpp'),('binary-sha256.json','bin/tigon')]:
  file=out/n;d=json.loads(file.read_text());d[f]=sha(out/f);file.write_text(json.dumps(d,indent=2)+'\n')
 manifest=dict(passed=True,baseline_suite=str(src),baseline_source_manifest_sha256=sha(src/'source-sha256.json'),
               baseline_binary_manifest_sha256=sha(src/'binary-sha256.json'),source_sha256=sha(out/'harness/tigon.cpp'),
               binary_sha256=sha(out/'bin/tigon'),compile_argv=cmd,hardware_executed=False)
 (out/'tigon-shadow-build.json').write_text(json.dumps(manifest,indent=2)+'\n')
 print('TIGON_SHADOW_BUILD_PASS',out)
if __name__=='__main__':main()
