from pathlib import Path
import subprocess,json,os,time
base=Path('/root/capcxl-capacity-20261015');shm='/capcxl-capacity32-contract-'+str(os.getpid())
start=time.monotonic()
try:
 with (base/'tigon-capacity32-dram.stdout').open('w') as so,(base/'tigon-capacity32-dram.stderr').open('w') as se:
  r=subprocess.run(['numactl','--membind=0','--physcpubind=2',str(base/'workload-bin/tigon-capacity-test')],env=dict(os.environ,CAPCXL_BACKEND='dram',CAPCXL_APP_CHECK='1',CAPCXL_DIR_CAPACITY='4096',CAPCXL_SHM_NAME=shm,CAPCXL_ARENA_BYTES=str(2**35)),stdout=so,stderr=se,timeout=600)
 text=(base/'tigon-capacity32-dram.stdout').read_text()
 assert r.returncode==0 and 'allocated_payload_bytes=33285996544 objects=31' in text,(r.returncode,text)
 (base/'tigon-capacity32-dram.json').write_text(json.dumps(dict(passed=True,hardware=False,seconds=time.monotonic()-start,mapped_bytes=2**35,allocated_payload_bytes=31*2**30,objects=31,per_object_bytes=2**30,scope='Actual allocator/capability high offsets and independently written first/last words; ordinary POSIX DRAM, not physical CXL'),indent=2)+'\n')
 print(text,flush=True)
finally:Path('/dev/shm'+shm).unlink(missing_ok=True)
