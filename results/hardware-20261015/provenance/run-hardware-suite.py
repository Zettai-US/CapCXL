"""Current-boot guarded workload validation. No driver changes or policy writes."""
import hashlib,json,os,subprocess,sys,time
from pathlib import Path
root=Path('/root/capcxl-shared-hw-20261015');out=root/'evidence/workloads';out.mkdir(exist_ok=False)
accept=root/'evidence/full-acceptance/result.json';record=json.loads(accept.read_text())
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip();assert record['passed'] and record['boot_id']==boot
manifest=dict(boot_id=boot,acceptance_sha256=hashlib.sha256(accept.read_bytes()).hexdigest(),program_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),phases=['allocator','paired-contracts','tigon-packing','hybrid-placement'])
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
steps=[]
def run(name,cmd,env=None):
 print('START',name,flush=True);start=time.monotonic()
 with (out/(name+'.log')).open('w') as log:r=subprocess.run(list(map(str,cmd)),env=env,stdout=log,stderr=subprocess.STDOUT)
 steps.append(dict(name=name,exit_code=r.returncode,seconds=time.monotonic()-start));(out/'progress.json').write_text(json.dumps(dict(steps=steps,complete=False),indent=2)+'\n')
 assert r.returncode==0,(name,r.returncode)
 assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot
 print('PASS',name,round(time.monotonic()-start,2),flush=True)
run('allocator',['python3',root/'tools/run_capcxl_allocator.py','--bin-dir','/root/capcxl-apps-20261012/bin','--native-acceptance',accept,'--output',out/'allocator','--repeats','7'])
contracts=[]
for name,marker in [('tigon_fused_object_test','TIGON_FUSED_OBJECT_PASS'),('tigon_permission_cache_test','PERMISSION_CACHE_TEST_PASS')]:
 for entries in [0,4,16384]:
  tag=name+'-'+str(entries);dest=out/tag
  env=dict(os.environ,CAPCXL_PERM_CACHE_ENTRIES=str(entries),CAPCXL_DIR_CAPACITY='4096')
  run(tag,['python3',root/'sw/workloads/run_guarded.py','--out',dest,'--backend','dax','--threads','1','--app-check','1','--native-acceptance',accept,root/'bin'/name],env)
  text=(dest/'stdout').read_text()+(dest/'stderr').read_text()
  # Both source tests terminate with an explicit PASS line.
  assert marker in text or (name=='tigon_permission_cache_test' and 'TIGON_PERMISSION_CACHE_PASS' in text),(tag,text[-1500:])
  contracts.append(dict(name=tag,passed=True,hardware=True))
(out/'contracts.json').write_text(json.dumps(contracts,indent=2)+'\n')
run('tigon',['python3',root/'sw/workloads/run_shared_tigon_hardware.py','--binary',root/'build/tigon/bench_ycsb','--native-acceptance',accept,'--output',out/'tigon','--repeats','7'])
run('hybrid',['python3',root/'sw/workloads/run_shared_hardware.py','--binary',root/'bin/hybrid-shared','--native-acceptance',accept,'--output',out/'hybrid','--repeats','7'])
(out/'DONE.json').write_text(json.dumps(dict(passed=True,boot_id=boot,steps=steps))+'\n');print('HARDWARE_WORKLOAD_SUITE_PASS',flush=True)
