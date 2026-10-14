#!/usr/bin/env python3
"""Independently reconcile storage, trace counts, budgets and RTL evidence."""
import hashlib,itertools,json,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'results/shared-20261014'
USED={}
def read(name):
 p=ROOT/name;USED[str(p.relative_to(ROOT))]=hashlib.sha256(p.read_bytes()).hexdigest();return json.loads(p.read_text())
def raw(p):
 USED[str(p.relative_to(ROOT))]=hashlib.sha256(p.read_bytes()).hexdigest();return p.read_text()
def rng(s):
 s^=(s<<13)&((1<<64)-1);s^=s>>7;s^=(s<<17)&((1<<64)-1);return s

def main():
 root=OUT/'validated-v2';report=read(str((root/'report.json').relative_to(ROOT)))
 assert report['passed'] and not report['hardware']
 for path,sha in report['source_sha256'].items():
  assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest()==sha,path
  assert hashlib.sha256((root/'sources'/path).read_bytes()).hexdigest()==sha,path
 for path,sha in report['allocator_source_sha256'].items():
  assert hashlib.sha256((root/'sources/allocator'/path).read_bytes()).hexdigest()==sha,path
 tests=read(str((root/'allocator-tests.json').relative_to(ROOT)))
 assert tests['passed'] and len(tests['cases'])==9 and sum(x['negative_control'] for x in tests['cases'])==3
 for t in tests['cases']:
  log=raw(root/(t['name']+'.log'))
  assert t['passed']
  if not t['negative_control']:assert 'PASS' in log
  else:assert t['exit_code']==-6 and 'TIGON_FUSED_OBJECT_PASS' not in log
 layout=read(str((root/'layout.json').relative_to(ROOT)))
 assert layout==dict(block_header_bytes=56,directory_entry_bytes=96,region_header_bytes=200)
 tigon=read(str((root/'tigon/measurements.json').relative_to(ROOT)))
 assert len(tigon)==8
 index={(r['keys'],r['fused'],r['compact_directory']):r for r in tigon};assert len(index)==8
 for r in tigon:
  log=raw(root/'tigon'/(r['name']+'.log'));assert 'CAPCXL_YCSB_CONTENT_PASS' in log
  for key,marker in [('stats','CAPCXL_TIGON'),('storage','CAPCXL_TIGON_STORAGE')]:assert json.loads(re.findall(marker+r' (\{[^\n]+\})',log)[-1])==r[key]
  s=r['storage'];assert not r['hardware'] and r['content_verified'] and s['directory_live']==s['blocks']==r['stats']['objects']
  assert s['reserved_header_directory_bytes']==200+96*s['directory_capacity']
  assert s['map_value_bytes_lower_bound']==56*s['blocks']
  assert s['heap_used_bytes']-s['requested_live_bytes']>=56*s['blocks']
  assert s['pairs']==(r['keys']+1 if r['fused'] else 0)
 savings=[]
 for keys in [4096,65536]:
  sep=index[keys,0,0]['storage'];fused=index[keys,1,0]['storage']
  assert sep['blocks']-fused['blocks']==fused['pairs']
  assert sep['heap_used_bytes']-fused['heap_used_bytes']==48*fused['pairs']
  assert fused['requested_live_bytes']-sep['requested_live_bytes']==8*fused['pairs']
  for f in [0,1]:
   small=index[keys,f,1]['storage'];large=index[keys,f,0]['storage']
   for field in ['blocks','pairs','heap_used_bytes','requested_live_bytes']:assert small[field]==large[field]
  savings.append(dict(keys=keys,blocks_before=sep['blocks'],blocks_after=fused['blocks'],pairs=fused['pairs'],heap_bytes_saved=48*fused['pairs'],live_allocation_reduction_pct=100*(1-fused['blocks']/sep['blocks']),directory_bytes_saved_when_both_compact=index[keys,0,1]['storage']['reserved_header_directory_bytes']-index[keys,1,1]['storage']['reserved_header_directory_bytes']))
 hybrid=read(str((root/'hybrid/measurements.json').relative_to(ROOT)))
 expected=set(itertools.product(['cache','tier'],[1,2,4,8],[100,95,50],[0,90],[0,25,50]))
 assert len(hybrid)==len(expected)==144
 actual={(r['placement'],r['processes'],r['read_percent'],r['hot_percent'],r['dram_percent']) for r in hybrid};assert actual==expected
 trace={}
 for procs,readpct,hotpct in itertools.product([1,2,4,8],[100,95,50],[0,90]):
  ids=[];writes=0
  for p in range(procs):
   seed=0x123456780+p+1
   for _ in range(20000):
    seed=rng(seed);hot=seed%100<hotpct;seed=rng(seed);key=seed%(4096//16 if hot else 4096)
    seed=rng(seed);writes+=seed%100>=readpct;ids.append(key)
  trace[procs,readpct,hotpct]=(writes,ids)
 for r in hybrid:
  log=raw(root/'hybrid'/(r['name']+'.log'));measured=json.loads(log.split('\n',1)[1]);assert all(r[k]==v for k,v in measured.items())
  assert r['passed'] and not r['hardware'] and r['canonical_backend']=='local-posix-dram'
  assert r['cross_process_oracle'] and r['independent_mappings'] and r['cold_start'] and not r['initial_placement_timed']
  p=r['processes'];budget=4096*1024*r['dram_percent']//100;control=4096+(p+1)*65536
  assert r['control_scratch_budget_bytes']==control and r['dram_budget_bytes']==budget
  available=max(0,budget-control)
  private=available//p//4096*4096 if r['placement']=='cache' else 0
  shared=available//4096*4096 if r['placement']=='tier' else 0
  assert r['shared_hot_mapped_bytes']==shared and r['shared_hot_objects']==shared//1088
  assert r['cache_mapped_bytes_per_process']==private and r['cache_slots_per_process']==private//1088
  used=control+private*p+shared;assert r['aggregate_dram_bytes']==used and used<=4096*1024//2
  if r['dram_percent']:assert used<=budget
  writes,ids=trace[p,r['read_percent'],r['hot_percent']]
  assert r['writes']==writes==r['version_sum'] and r['reads']+writes==len(ids)
  assert r['tier_operations']==sum(k<r['shared_hot_objects'] for k in ids)
  assert r['cache_hits']+r['payload_fills']==(r['reads'] if private else 0)
 mutant=read(str((root/'hybrid-mutant.json').relative_to(ROOT)));assert mutant['detected']
 assert 'stale or torn payload' in raw(root/'hybrid-mutant.log')
 rtl=[]
 for simulator in ['verilator','vcs']:
  d=OUT/'rtl'/simulator;doc=read(str((d/'report.json').relative_to(ROOT)))
  assert doc['passed'] and len(doc['cases'])==6
  for n,sha in doc['source_sha256'].items():assert hashlib.sha256((ROOT/n).read_bytes()).hexdigest()==sha,n
  for c in doc['cases']:
   log=raw(d/c['name']/'run.log');assert c['passed']
   assert hashlib.sha256((d/c['name']/'capcxl_auth_batch.sv').read_bytes()).hexdigest()==c['candidate_sha256']
   if c['negative_control']:assert 'WRONG_DECISION_OR_OWNER' in log and 'AUTH_BATCH_PASS' not in log
   else:
    summary=dict((k,int(v)) for k,v in re.findall(r'(\w+)=(\d+)',[l for l in log.splitlines() if l.startswith('AUTH_BATCH_PASS')][0]))
    assert summary['accepted']==616 and summary['completed']==615 and summary['reset_discard']==1 and summary['denied']==440
    for line in log.splitlines():
     if line.startswith('AUTH_BATCH_METRIC'):
      metric=dict(re.findall(r'(\w+)=(\w+)',line));rtl.append(dict(simulator=simulator,name=metric['name'],depth=int(metric['depth']),queries=int(metric['queries']),cycles=int(metric['cycles'])))
 v=[{k:v for k,v in r.items() if k!='simulator'} for r in rtl if r['simulator']=='verilator']
 c=[{k:v for k,v in r.items() if k!='simulator'} for r in rtl if r['simulator']=='vcs'];assert v==c
 final=dict(passed=True,assessment='Share with caveats',hardware_measured=False,target_slowdown_verified=False,baseline_commit=report['baseline_commit'],storage=savings,rtl=rtl,hybrid_cases=144,software_positive_tests=6,software_mutations_detected=3,hybrid_mutations_detected=1,rtl_mutations_detected_per_simulator=3,source_sha256=USED,
  caveats=['Local POSIX canonical data are DRAM-backed: budgets model future DAX operation, not local physical DRAM saving.','Hybrid kernel is checksum/read and pattern/write, not a Tigon or physical multi-host benchmark.','Each participant reserves 64 KiB scratch; budget excludes pre-existing runtime/OS RSS.','Co-allocation has per-object shared rights; it does not reduce the fixed hardware SAT.','RTL batches authorization only and is not wired to the board; no packet coalescing, Fmax, CDC or throughput signoff.','All failures, grant-boundary fallback and nonadjacent cycle regressions are retained.'])
 (OUT/'audit.json').write_text(json.dumps(final,indent=2)+'\n');print('SHARED_AUDIT_PASS',len(hybrid),len(tigon),len(rtl))
if __name__=='__main__':main()
