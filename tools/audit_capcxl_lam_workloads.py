#!/usr/bin/env python3
"""Verify the archived native LAM workload cohort and independently replay ratios."""
import csv,hashlib,json,statistics as st
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'results/lam-workloads-20261022'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 def read(n):return json.loads((OUT/n).read_text())
 listed={}
 for line in (OUT/'SHA256SUMS').read_text().splitlines():
  h,name=line.split('  ',1);assert name not in listed
  assert (OUT/name).resolve().is_relative_to(OUT) and sha(OUT/name)==h,name
  listed[name]=h
 actual={str(p.relative_to(OUT)) for p in OUT.rglob('*') if p.is_file() and str(p.relative_to(OUT)) not in {'SHA256SUMS','audit.json'}}
 assert actual==set(listed)
 source_map=read('source-used/repository-map.json')
 # Repository paths are provenance, not a requirement that future fixes keep
 # the working tree identical. SHA256SUMS pins every archived source copy.
 for name,path in source_map.items():
  assert (OUT/'source-used'/name).is_file() and (ROOT/path).resolve().is_relative_to(ROOT),path
 sources=read('matrix/source-sha256.json')
 for name in sources:
  if name.startswith(('harness/','runtime/','driver/')):
   assert sha(OUT/'source-used'/name)==sources[name],name
 identity=read('matrix/identity.json');status=read('matrix/result.json');final=read('final-state.json')
 reference=ROOT/'results/shared-lam-native-20261022/activation'
 assert identity['activation_sha256']==sha(reference/'result.json')
 assert identity['modules']==json.loads((reference/'modules.json').read_text())
 assert identity['boot_id']==status['boot_id']==final['boot_id']
 assert final['kernel']==identity['kernel']=='6.18.0-rc5-capcxl-lam-20261017'
 assert identity['ceu']==final['ceu']==status['ceu'] and final['window_refcnt']==0
 assert final['source_manifest_verified'] and final['binary_manifest_verified']
 assert final['source_files']==len(sources)
 assert all(final['module_srcversions'][n]==m['srcversion'] for n,m in identity['modules'].items())
 assert final['dax_autoprobe']=='0' and not final['bound_dax']
 assert read('matrix/aer-before.json')==read('matrix/aer-after.json')
 rows=read('matrix/results.json');report=read('analysis/report.json');analysis=read('analysis/audit.json')
 assert status['passed'] and report['passed'] and analysis['passed']
 assert status['jobs']==report['jobs']==analysis['jobs']==len(rows)==800
 assert status['configurations']==report['configurations']==40 and status['repetitions']==5
 grouped={}
 for x in rows:
  job=x['job'];r=x['result'];key=(job['family'],job['label'],job['rep'],job['mode']);assert key not in grouped
  raw=[json.loads(s.removeprefix('LAM_WORKLOAD_RESULT ')) for s in (OUT/'matrix'/(x['label']+'.log')).read_text().splitlines() if s.startswith('LAM_WORKLOAD_RESULT ')]
  assert raw==[r] and r['passed'];grouped[key]=r
 with (OUT/'analysis/paired-ratios.csv').open() as f:pairs=list(csv.DictReader(f))
 assert len(pairs)==200
 for x in pairs:
  key=x['family'],x['configuration'],int(x['rep'])
  times={m:grouped[key+(m,)]['wall_ns'] for m in ['dram-off','dram-on','cxl-off','cxl-on']}
  expected={'lam_cxl_pct':100*(times['cxl-on']/times['cxl-off']-1),'lam_dram_pct':100*(times['dram-on']/times['dram-off']-1),'cxl_dram_lam_ratio':times['cxl-on']/times['dram-on']}
  for metric,value in expected.items():assert abs(float(x[metric])-value)<1e-12
 for item in report['configurations_detail']:
  samples=[x for x in pairs if x['family']==item['family'] and x['configuration']==item['configuration']];assert len(samples)==5
  for metric in ['lam_cxl_pct','lam_dram_pct','cxl_dram_lam_ratio']:
   values=[float(x[metric]) for x in samples];assert item[metric]['median']==st.median(values) and item[metric]['min']==min(values) and item[metric]['max']==max(values)
 negatives=read('negative/result.json');assert negatives['passed'] and len(negatives['mutations'])==5
 names={'pgas':'pgas.c','gapbs':'graph.cpp','memcached':'memcached.c','tigon':'tigon.cpp','arvm':'arvm.py'}
 assert {x['name'] for x in negatives['mutations']}==set(names)
 for x in negatives['mutations']:
  text=(OUT/'negative'/(x['name']+'.log')).read_text();assert x['detected'] and x['exit_code']!=0 and x['oracle'] in text and 'LAM_WORKLOAD_RESULT ' not in text
  assert x['backend']=='dram' and not x['native_cxl_hardware'] and sha(OUT/'negative'/names[x['name']])==x['source_sha256']
 for name,h in report['source_evidence_sha256'].items():assert sha(OUT/'matrix'/name)==h
 for name,count in [('dram-smoke',5),('native-smoke',15),('dram-all',40)]:
  prefix='validation/'+name+'/'
  check=read(prefix+'result.json');samples=read(prefix+'results.json')
  assert check['passed'] and check['jobs']==len(samples)==count and check['boot_id']==identity['boot_id']
  for x in samples:
   assert x['result']['passed'] and x['window_refcnt_after']==0 and x['aer_unchanged']
   text=(OUT/prefix/(x['label']+'.log')).read_text()
   raw=[json.loads(s.removeprefix('LAM_WORKLOAD_RESULT ')) for s in text.splitlines() if s.startswith('LAM_WORKLOAD_RESULT ')]
   assert raw==[x['result']]
 result=dict(passed=True,accepted_jobs=800,configurations=40,modes=4,repetitions=5,cxl_jobs=400,real_process_instances=1600,positive_preflight_jobs_excluded_from_measurements=60,semantic_mutations_detected=5,boot_id=identity['boot_id'],all_paired_ratios_recomputed=True,archive_files=len(listed),scope=report['scope'])
 (OUT/'audit.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
if __name__=='__main__':main()
