import os,hashlib,json,subprocess,time
from pathlib import Path
root=Path('/root/capcxl-shared-hw-20261015');os.chdir(root)
manifest=json.loads((root/'sources.json').read_text())
assert hashlib.sha256((root/'shared-validation-sources.tar.gz').read_bytes()).hexdigest()==manifest['tar_sha256']

for name,digest in manifest['sources'].items():assert hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,name
out=root/'preparation';assert out.is_dir()
bin_dir=root/'bin';alloc=root/'allocator';assert (alloc/'bin').is_dir()
records=json.loads((out/'progress.json').read_text())
def run(name,args,env=None,allowed=(0,)):
 start=time.monotonic()
 with (out/(name+'.log')).open('w') as log:
  r=subprocess.run(list(map(str,args)),stdout=log,stderr=subprocess.STDOUT,env=env,timeout=600)
 record=dict(name=name,command=list(map(str,args)),exit_code=r.returncode,seconds=time.monotonic()-start)
 records.append(record);(out/'progress.json').write_text(json.dumps(records,indent=2)+'\n')
 print(name,r.returncode,flush=True);assert r.returncode in allowed,name
run('cmake-configure-v2',['/usr/bin/cmake','-S',root/'sw/workloads/tigon','-B',root/'build/tigon','-DCMAKE_POLICY_VERSION_MINIMUM=3.5','-DCMAKE_C_COMPILER=/usr/bin/clang-15','-DCMAKE_CXX_COMPILER=/usr/bin/clang++-15','-DCAPCXL_ALLOCATOR_ROOT='+str(alloc)])
run('cmake-build',['/usr/bin/cmake','--build',root/'build/tigon','--target','bench_ycsb','-j2'])
run('plan-hybrid',['python3',root/'sw/workloads/run_shared_hardware.py','--binary',bin_dir/'hybrid-shared','--output',root/'plans/hybrid','--plan-only'])
run('plan-tigon',['python3',root/'sw/workloads/run_shared_tigon_hardware.py','--binary',root/'build/tigon/bench_ycsb','--output',root/'plans/tigon','--plan-only'])
report=dict(preparation_passed=True,hardware_tested=False,hardware_payload_accessed=False,driver_or_image_changed=False,boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),kernel=os.uname().release,binaries={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [*bin_dir.iterdir(),root/'build/tigon/bench_ycsb']},steps=records)
(out/'result.json').write_text(json.dumps(report,indent=2)+'\n');print('HOST_PREPARATION_PASS',flush=True)
