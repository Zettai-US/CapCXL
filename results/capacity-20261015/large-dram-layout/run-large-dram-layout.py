from pathlib import Path
import sys,json,subprocess,time
base=Path('/root/capcxl-capacity-20261015')
sys.path.insert(0,str(base/'source/sw/workloads'))
from plan_shared_capacity import maximum,layout
out=base/'large-dram-layout';out.mkdir(exist_ok=False)
results=[]
for payload in (1024,4096,16384):
 target=maximum(2**35,payload,50,4,True)
 objects=target['objects'];expected=layout(objects,payload,50,4,True,4096)
 argv=['numactl','--membind=0','--physcpubind=2-5',str(base/f'workload-bin/hybrid-{payload}'),'--objects',str(objects),'--processes','4','--operations','20000','--placement','tier','--canonical-layout','compact','--dram-percent','50','--read-percent','50','--hot-percent','90']
 (out/f'{payload}-intent.json').write_text(json.dumps(dict(argv=argv,target_dax_capacity_bytes=2**35,expected=expected,hardware=False),indent=2)+'\n')
 start=time.monotonic()
 with (out/f'{payload}.stdout').open('w') as so,(out/f'{payload}.stderr').open('w') as se:
  r=subprocess.run(argv,stdout=so,stderr=se,timeout=1200)
 assert r.returncode==0,(payload,r.returncode)
 row=json.loads((out/f'{payload}.stdout').read_text())
 assert row['passed'] and not row['hardware'] and row['version_sum']==row['writes']
 for k,v in expected.items():
  if k in row:assert row[k]==v,(k,row[k],v)
 assert row['aggregate_dram_bytes']<=row['dram_budget_bytes']
 results.append(dict(payload_bytes=payload,objects=objects,logical_payload_bytes=row['logical_payload_bytes'],metadata_overhead_fraction=row['capacity_overhead_bytes']/row['logical_payload_bytes'],seconds=time.monotonic()-start,passed=True))
 (out/'progress.json').write_text(json.dumps(results,indent=2)+'\n')
 print(json.dumps(results[-1]),flush=True)
(out/'result.json').write_text(json.dumps(dict(passed=True,hardware=False,scope='Large-count software layout and permission correctness; POSIX DRAM only; no CXL performance evidence',cases=results),indent=2)+'\n')
