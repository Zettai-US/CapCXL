import os,hashlib,json,subprocess,time
from pathlib import Path
root=Path('/root/capcxl-shared-hw-20261015');os.chdir(root)
manifest=json.loads((root/'sources.json').read_text())
assert hashlib.sha256((root/'shared-validation-sources.tar.gz').read_bytes()).hexdigest()==manifest['tar_sha256']
subprocess.run(['tar','-xzf','shared-validation-sources.tar.gz'],check=True)
for name,digest in manifest['sources'].items():assert hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,name
out=root/'preparation';out.mkdir(exist_ok=False)
bin_dir=root/'bin';bin_dir.mkdir();alloc=root/'allocator';(alloc/'bin').mkdir()
records=[]
def run(name,args,env=None,allowed=(0,)):
 start=time.monotonic()
 with (out/(name+'.log')).open('w') as log:
  r=subprocess.run(list(map(str,args)),stdout=log,stderr=subprocess.STDOUT,env=env,timeout=600)
 record=dict(name=name,command=list(map(str,args)),exit_code=r.returncode,seconds=time.monotonic()-start)
 records.append(record);(out/'progress.json').write_text(json.dumps(records,indent=2)+'\n')
 print(name,r.returncode,flush=True);assert r.returncode in allowed,name
run('readonly-preflight',['python3',root/'tools/probe_capcxl_hardware.py','--output',out/'hardware-preflight.json'],allowed=(0,2))
objects=[]
for name in ['shm_alloc','shm_cap','shm_ns']:
 obj=alloc/'bin'/(name+'.o');objects.append(obj)
 run(name,['gcc','-std=c11','-D_GNU_SOURCE','-O2','-pthread','-I'+str(alloc/'upstream/include'),'-I'+str(alloc/'upstream/src'),'-c',alloc/'upstream/src'/(name+'.c'),'-o',obj])
for name in ['tigon_fused_object_test','tigon_permission_cache_test']:
 binary=bin_dir/name
 run('build-'+name,['g++','-std=c++14','-O2','-pthread','-I'+str(root/'sw/workloads/tigon/dependencies/cxlalloc'),'-I'+str(alloc/'upstream/include'),root/'sw/workloads'/(name+'.cpp'),root/'sw/workloads/tigon_cxlalloc.cpp',*objects,'-o',binary])
 for entries in [0,4,16384]:
  shm='/capcxl-prep-'+str(os.getpid())+'-'+str(entries)
  env=dict(os.environ,CAPCXL_BACKEND='dram',CAPCXL_APP_CHECK='1',CAPCXL_PERM_CACHE_ENTRIES=str(entries),CAPCXL_DIR_CAPACITY='4096',CAPCXL_SHM_NAME=shm)
  try:run(name+'-'+str(entries),[binary],env)
  finally:Path('/dev/shm'+shm).unlink(missing_ok=True)
run('build-hybrid',['g++','-std=c++17','-O2','-Wall','-Wextra','-Werror','-pthread',root/'sw/workloads/hybrid_shared.cpp','-o',bin_dir/'hybrid-shared'])
run('hybrid-dram-smoke',[bin_dir/'hybrid-shared','--objects','4096','--processes','2','--operations','20000','--placement','tier','--dram-percent','50'])
row=json.loads((out/'hybrid-dram-smoke.log').read_text());assert row['passed'] and not row['hardware'] and row['version_sum']==row['writes']
run('cmake-configure',['/usr/bin/cmake','-S',root/'sw/workloads/tigon','-B',root/'build/tigon','-DCMAKE_C_COMPILER=/usr/bin/clang-15','-DCMAKE_CXX_COMPILER=/usr/bin/clang++-15','-DCAPCXL_ALLOCATOR_ROOT='+str(alloc)])
run('cmake-build',['/usr/bin/cmake','--build',root/'build/tigon','--target','bench_ycsb','-j2'])
run('plan-hybrid',['python3',root/'sw/workloads/run_shared_hardware.py','--binary',bin_dir/'hybrid-shared','--output',root/'plans/hybrid','--plan-only'])
run('plan-tigon',['python3',root/'sw/workloads/run_shared_tigon_hardware.py','--binary',root/'build/tigon/bench_ycsb','--output',root/'plans/tigon','--plan-only'])
report=dict(preparation_passed=True,hardware_tested=False,hardware_payload_accessed=False,driver_or_image_changed=False,boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),kernel=os.uname().release,binaries={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [*bin_dir.iterdir(),root/'build/tigon/bench_ycsb']},steps=records)
(out/'result.json').write_text(json.dumps(report,indent=2)+'\n');print('HOST_PREPARATION_PASS',flush=True)
