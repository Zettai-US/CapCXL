from pathlib import Path
import sys,json
from importlib import import_module
root,sandbox,out,sim=(Path(sys.argv[1]).resolve(),Path(sys.argv[2]).resolve(),Path(sys.argv[3]).resolve(),sys.argv[4])
sys.path.insert(0,str(root/'tools'))
bench=import_module('bench_capcxl_core');core=import_module('check_capcxl_core_correctness');csr=import_module('check_capcxl_csr_fabric')
for module in [bench,core,csr]:module.ROOT=sandbox
for name,options in [('native',['--native-memory','--capacity-gib','32','--object-directory','--mapping-windows']),('legacy',[])]:
 sys.argv=['check_capcxl_csr_fabric.py','--simulator',sim,'--build-dir',str(out/name),'--pipeline-config-read',*options]
 assert csr.main()==0,name
print('CANDIDATE_CSR_PASS',sim,flush=True)
