#!/usr/bin/env python3
"""DRAM-only warmed graph permission tests; never issue invalid native CXL requests."""
import argparse,json,os,subprocess,hashlib
from pathlib import Path

def main():
 p=argparse.ArgumentParser();p.add_argument('--suite',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 suite=a.suite.resolve();out=a.output.resolve();out.mkdir(exist_ok=False);rows=[]
 for mode in ['baseline','snapshot','index-cache']:
  for mutation in ['revoke-index','deny-neighbors','revoke-neighbors']:
   env=dict(os.environ,CAPCXL_BENCH_BACKEND='dram',CAPCXL_BENCH_LAM='off',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',CAPCXL_APP_CHECK='1',CAPCXL_GRAPH_MODE=mode,CAPCXL_GRAPH_NEGATIVE=mutation,LD_LIBRARY_PATH=str(suite/'bin'),OMP_NUM_THREADS='1')
   name=mode+'-'+mutation;argv=['numactl','--membind=0',str(suite/'bin/gapbs'),str(suite/'harness/node.conf'),'256','bfs']
   with (out/(name+'.log')).open('w') as log:
    result=subprocess.run(argv,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=20)
   text=(out/(name+'.log')).read_text();passed=result.returncode==-6 and 'GAPBS_NEGATIVE_ARMED '+mutation in text and 'GAPBS_NEGATIVE_MISSED' not in text
   rows.append(dict(mode=mode,mutation=mutation,argv=argv,returncode=result.returncode,passed=passed));print(name,passed,flush=True)
 report=dict(passed=all(r['passed'] for r in rows),cases=rows,native_hardware=False,binary_sha256=hashlib.sha256((suite/'bin/gapbs').read_bytes()).hexdigest(),checker_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
 (out/'result.json').write_text(json.dumps(report,indent=2)+'\n')
 if not report['passed']:raise SystemExit(1)
if __name__=='__main__':main()
