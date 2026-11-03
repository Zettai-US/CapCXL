#!/usr/bin/env python3
"""Matched-host DRAM control for the protected Tigon row-shadow fixture."""
import hashlib,json,os,random,subprocess,time
from pathlib import Path
r=Path('/root/capcxl-dax-comparison-20261103');s=r/'tigon-shadow-suite';out=r/'tigon-shadow-dram';out.mkdir(exist_ok=False)
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip();sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
for name in ['source-sha256.json','binary-sha256.json']:
 for f,d in json.loads((s/name).read_text()).items():assert sha(s/f)==d,f
plan=[(rep,pct) for rep in range(7) for pct in random.Random(9917+rep).sample([0,50,95,100],4)]
(out/'plan.json').write_text(json.dumps(plan,indent=2)+'\n');rows=[]
for i,(rep,pct) in enumerate(plan):
 env=dict(os.environ,CAPCXL_BENCH_BACKEND='dram',CAPCXL_BENCH_LAM='off',CAPCXL_APP_CHECK='1',CAPCXL_TIGON_SHADOW_PCT='0',CAPCXL_BENCH_CPU0='8',CAPCXL_BENCH_CPU1='10',CAPCXL_BENCH_LIBRARY=str(s/'bin/liblam_arena.so'),LD_LIBRARY_PATH=str(s/'bin'),OMP_NUM_THREADS='1')
 p=out/f'{i:03}-r{rep}-p{pct}.log';argv=['numactl','--membind=0',str(s/'bin/tigon'),'512',str(pct),'4096']
 with p.open('w') as f:proc=subprocess.run(argv,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=90)
 lines=[json.loads(t.removeprefix('LAM_WORKLOAD_RESULT ')) for t in p.read_text().splitlines() if t.startswith('LAM_WORKLOAD_RESULT ')]
 assert proc.returncode==0 and len(lines)==1,(p,proc.returncode,p.read_text()[-500:])
 v=lines[0];assert v['passed'] and v['backend']=='dram' and not v['lam_enabled'] and v['config']['shadow_pct']==0 and v['pregrant_denied']==False and v['revoked_fault']==False
 assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot
 rows.append(dict(rep=rep,read_pct=pct,wall_ns=v['wall_ns'],result=v,log=p.name,sha256=sha(p)))
 print('DRAM_PASS',i+1,len(plan),pct,round(v['wall_ns']/1e6,3),flush=True)
(out/'result.json').write_text(json.dumps(dict(passed=True,hardware_measurement=False,boot_id=boot,source_sha256=sha(s/'source-sha256.json'),binary_sha256=sha(s/'binary-sha256.json'),rows=rows),indent=2)+'\n')
