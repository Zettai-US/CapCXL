#!/usr/bin/env python3
"""Recompute four-family matched native optimization results from sealed evidence."""
import argparse, csv, gzip, hashlib, itertools, json, re, statistics as st, tarfile, sys
# Replaying a frozen patcher must never mutate its sealed evidence directory.
sys.dont_write_bytecode=True
from pathlib import Path
from capcxl_kernel_log import kernel_log_delta
ROOT=Path(__file__).resolve().parents[1]
FAMILIES=['libpgas','memcached-pgas','tigon','arvm']
MODES=['dram-on','cxl-on']; VARIANTS=['baseline','copy64','locality']
ERROR=re.compile(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',re.I)
sha=lambda b:hashlib.sha256(b).hexdigest()
read=lambda p:json.loads(p.read_text())
tagged=lambda text,prefix:[json.loads(s[len(prefix):]) for s in text.splitlines() if s.startswith(prefix)]
def stats(values):return dict(samples=values,median=st.median(values),minimum=min(values),maximum=max(values))
def archive(path):
 with tarfile.open(path) as t:return {m.name.removeprefix('./'):t.extractfile(m).read() for m in t.getmembers() if m.isfile()}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--evidence',type=Path,default=ROOT/'results/workload-opt-20261024');p.add_argument('--output',type=Path,default=ROOT/'papereval/workload-optimization');a=p.parse_args();src=a.evidence;out=a.output
 load=lambda n:read(src/n)
 listed={}
 for line in (src/'SHA256SUMS').read_text().splitlines():
  h,n=line.split('  ',1);assert n not in listed and (src/n).resolve().is_relative_to(src.resolve());assert sha((src/n).read_bytes())==h,n;listed[n]=h
 assert set(listed)=={str(p.relative_to(src)) for p in src.rglob('*') if p.is_file() and p.name!='SHA256SUMS'}
 files=archive(src/'suite-evidence.tar.gz');parent=archive(ROOT/'results/allocator-gapbs-20261024/suite-evidence.tar.gz')
 sman=json.loads(files['source-sha256.json']);bman=json.loads(files['binary-sha256.json'])
 for name,h in {**sman,**bman}.items():assert sha(files[name])==h,name
 for manifest in ['source-sha256.json','binary-sha256.json']:
  assert json.loads(files['parent-'+manifest])==json.loads(parent[manifest])
 # Source changes are reproducible strict patches to a fixed parent; do not
 # mistake local runtime compaction or unrelated upstream drift for this arm.
 import tempfile, importlib.util
 patcher=src/'source-used/sw/workloads/uc_optimization/patch_sources.py'
 spec=importlib.util.spec_from_file_location('verified_patch',patcher);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
 with tempfile.TemporaryDirectory() as directory:
  root=Path(directory)
  for name,data in parent.items():
   assert (root/name).resolve().is_relative_to(root)
   (root/name).parent.mkdir(parents=True,exist_ok=True);(root/name).write_bytes(data)
  module.patch_suite(root)
  for name in ['harness/pgas.c','harness/memcached.c','harness/tigon.cpp','harness/arvm.py','harness/arvm_arena.py','sources/splash/src/libpgas/src/pgas.c','sources/splash/src/memcached-cxl-pgas/src/memcached_interceptor.c','sources/tigon/protocol/TwoPL/TwoPLHelper.h','sources/damer/workloads/agent_sharing/store.py']:
   assert (root/name).read_bytes()==files[name],name
 for name in ['copy.c','copy.h','test_copy.c','patch_sources.py']:
  assert files['harness/'+name]==(src/'source-used/sw/workloads/uc_optimization'/name).read_bytes()
 for name in ['runtime/capcxl_shared_malloc.c','runtime/capcxl_shared_malloc.h','runtime/capcxl_shared_record.h','bin/libcapcxl_shared_malloc.so','harness/arena.c']:
  assert files[name]==parent[name],name
 assert files['reproduction/build_capcxl_workload_optimization.py']==(src/'source-used/tools/build_capcxl_workload_optimization.py').read_bytes()
 controls=load('controls-r3b/result.json');assert controls['passed'] and not controls['native_cxl_hardware']
 assert len(controls['controls'])==21
 for name,h in controls['source_sha256'].items():assert sha((src/'source-used'/name).read_bytes())==h,name
 seen=set()
 for c in controls['controls']:
  v,n=c['variant'],c['name'];assert (v,n) not in seen;seen.add((v,n));assert c['passed'] and c['returncode']==0
  text=(src/'controls-r3b'/(v+'-'+n+'.log')).read_text()
  prefix='COPY_BOUNDARY_RESULT ' if n=='boundary' else 'PGAS_CONTROL_RESULT ' if n=='pgas-permissions' else 'MEMCACHED_CONTROL_RESULT ' if n=='memcached-permissions' else 'ARVM_CONTROL_RESULT '
  rows=tagged(text,prefix);assert len(rows)==1 and rows[0]['passed'];r=rows[0]
  if n=='boundary':assert r['cases']==2560 and r['directions']==2 and r['variant']==VARIANTS.index(v)
  elif n.endswith('permissions'):assert r['denial_cases']==4 and not r['native_cxl_hardware'] and r['variant']==VARIANTS.index(v)
  else:assert r['case']==n.removeprefix('arvm-') and r['variant']==v and not r['native_cxl_hardware']
 assert seen==set(itertools.product(VARIANTS,['boundary','pgas-permissions','memcached-permissions','arvm-revoke','arvm-corrupt','arvm-overflow','arvm-conflict']))
 for variant in ['copy64','locality']:
  base=src/'controls-r3b'/('semantic-'+variant);negative=read(base/'result.json');assert negative['passed'] and len(negative['mutations'])==5
  assert {m['name'] for m in negative['mutations']}=={'pgas','memcached','tigon','gapbs','arvm'}
  for m in negative['mutations']:
   assert m['detected'] and m['exit_code']!=0 and not m['native_cxl_hardware'] and m['backend']=='dram'
   text=(base/(m['name']+'.log')).read_text();assert m['oracle'] in text and 'LAM_WORKLOAD_RESULT ' not in text
 assert [(m['name'],m['returncode']) for m in controls['extra_mutants']]==[('wrong-directory',1),('omit-tail',-6),('overrun',-11)]
 assert 'read-only trace checksum' in (src/'controls-r3b/wrong-directory.log').read_text()
 final_rows=None
 for cohort,count in [('smoke-r3',22),('formal',840)]:
  status=load(cohort+'/result.json');identity=load(cohort+'/identity.json');rows=load(cohort+'/results.json');plan=load(cohort+'/plan.json')
  assert status['passed'] and status['jobs']==len(rows)==len(plan)==count and status['modes']==MODES and status['variants']==VARIANTS, 'matrix cardinality'
  assert status['repetitions']==(1 if count==22 else 5) and status['configurations']==(4 if count==22 else 30)
  assert load(cohort+'/source-sha256.json')==sman and load(cohort+'/binary-sha256.json')==bman
  assert load(cohort+'/aer-before.json')==load(cohort+'/aer-after.json')
  activation=ROOT/'results/shared-lam-native-20261022/activation';accepted=read(activation/'result.json')
  assert identity['activation_sha256']==sha((activation/'result.json').read_bytes())
  assert identity['modules']==read(activation/'modules.json')
  assert identity['ceu']==status['ceu']==accepted['ceu'] and identity['boot_id']==status['boot_id']==accepted['boot_id']
  assert identity['kernel']=='6.18.0-rc5-capcxl-lam-20261017' and identity['cpu_pair']==[8,10]
  assert identity['runner_sha256']==sha((src/'source-used/tools/run_capcxl_workload_optimization.py').read_bytes())
  seen=set();logs={};previous=identity['initial_dmesg_sha256'];geometry={};configurations={};checksums={}
  for index,x in enumerate(rows):
   job,r=x['job'],x['result'];family=job['family'];variant=job['variant'];config=r['config'];backend=job['mode'].split('-')[0]
   key=family,job['label'],job['mode'],variant,job['rep'];assert key not in seen;seen.add(key)
   assert x['index']==index and job==plan[index]
   text=(src/cohort/(x['label']+'.log')).read_text();assert tagged(text,'LAM_WORKLOAD_RESULT ')==[r], 'raw result differs'
   metrics=x['optimization_metrics'];assert tagged(text,'WORKLOAD_OPT_RESULT ')==metrics and len(metrics)==2 and {m['role'] for m in metrics}=={0,1}
   assert r['passed'] and r['family']==family and r['backend']==backend and r['lam_enabled'] and r['owner_tagged'] and r['recipient_tagged']
   assert r['owner_pid']!=r['recipient_pid'] and r['different_va'] and not r['per_load_tag_transport'] and not r['untrusted_os_enforcement']
   assert r['pregrant_denied']==r['revoked_fault']==(backend=='cxl'), 'native grant/revoke coverage'
   assert len(r['workers'])==2 and r['operations']==sum(w['operations'] for w in r['workers'])
   assert r['wall_ns']>=max(w['ns'] for w in r['workers'])>0
   if cohort=='formal':
    label=job['label']
    if family=='libpgas':
     op,n=re.fullmatch(r'(get|put)([0-9]+)',label).groups();n=int(n)
     assert config==dict(operation=op,objects=1024,object_bytes=n,ops_per_process=16384)
     assert job['args'][1:]==['1024',str(n),'16384',op] and r['operations']==32768
    elif family in ['tigon','memcached-pgas']:
     n,pct=map(int,re.fullmatch(r'k([0-9]+)-r([0-9]+)',label).groups())
     assert config['keys']==n and config['read_pct']==pct and config['ops_per_process']==4096 and r['operations']==8192
     assert job['args'][-3:]==[str(n),str(pct),'4096']
     if family=='tigon':assert config['value_bytes']==1010 and config['protocol']=='Tigon_CCHashTable_TwoPLHelper'
     else:assert config['write_operation']=='INCR' and config['initial_value_bytes']==20
    else:
     kind,n=re.fullmatch(r'(read|search|append|mixed)([0-9]+)',label).groups();n=int(n)
     assert config==dict(kind=kind,capacity=n,steps=100,dsec=1) and r['operations']==200
     assert job['args']==['--kind',kind,'--capacity',str(n),'--steps','100']
   ck=family,job['label'];assert configurations.setdefault(ck,config)==config
   footprint={k:r[k] for k in ['arena_bytes','used_bytes','control_bytes']};assert geometry.setdefault(ck,footprint)==footprint
   for m in metrics:
    assert m['variant']==variant and m['family']==family
    expected=config['keys']*8 if family=='tigon' and variant=='locality' else config['capacity']*({'baseline':0,'copy64':2,'locality':3}[variant]) if family=='arvm' else 0
    assert m['private_element_bytes']==expected
    assert 0<=m['prepare_ns']<r['workers'][m['role']]['ns']
    if variant=='baseline' or (variant=='locality' and family in ['memcached-pgas','tigon']):assert m['explicit_read_words']==m['explicit_write_words']==0
    expected_gets=(config['ops_per_process']//100*config['read_pct']+min(config['ops_per_process']%100,config['read_pct'])) if family=='memcached-pgas' and variant=='locality' else 0
    assert m['response_reuses']==expected_gets,(key,m['response_reuses'],expected_gets)
   # Mixed reader checksums depend on legal interleavings, so compare only
   # immutable/read-only traces; the binary independently checks final updates.
   if family in ['libpgas','arvm'] or config.get('read_pct')==100:
    for role,w in enumerate(r['workers']):assert checksums.setdefault((*ck,role),w['checksum'])==w['checksum'],(key,w)
   assert x['aer_unchanged'] and x['window_refcnt_after']==0 and x['before_log_sha256']==previous
   for h in [previous,x['after_log_sha256']]:
    if h not in logs:
     data=gzip.decompress((src/cohort/'kernel-logs'/(h+'.txt.gz')).read_bytes());assert sha(data)==h;logs[h]=data.decode()
   delta=kernel_log_delta(logs[previous],logs[x['after_log_sha256']]);assert delta==x['kernel_delta'] and not ERROR.search(delta);previous=x['after_log_sha256']
  if cohort=='formal':
   labels={'libpgas':[op+str(n) for n in [64,512,4096] for op in ['get','put']],**{f:[f'k{n}-r{pct}' for n in [64,512] for pct in [100,95,50,0]] for f in ['memcached-pgas','tigon']},'arvm':[kind+str(n) for n in [4096,65536] for kind in ['read','search','append','mixed']]}
   assert seen=={(f,label,mode,v,rep) for f in FAMILIES for label in labels[f] for mode in MODES for v in (VARIANTS[:2] if f=='libpgas' else VARIANTS) for rep in range(5)}
   final_rows=rows
 final=load('final-state.json');assert final['boot_id']==identity['boot_id'] and final['ceu']==identity['ceu'] and final['kernel']==identity['kernel']
 assert final['window_refcnt']==0 and final['dax_autoprobe']=='0' and not final['bound_dax'] and final['source_manifest_verified'] and final['binary_manifest_verified']
 for n,m in identity['modules'].items():assert final['module_srcversions'][n]==m['srcversion'] and final['module_sha256'][n]==m['sha256']
 grouped={(x['job']['family'],x['job']['label'],x['job']['mode'],x['job']['variant'],x['job']['rep']):x for x in final_rows}
 pairs=[];reports=[];tier=[]
 for f in FAMILIES:
  for label in labels[f]:
   variants=VARIANTS[:2] if f=='libpgas' else VARIANTS
   for mode in MODES:
    for v in variants[1:]:
     ps=[]
     for rep in range(5):
      base=grouped[f,label,mode,'baseline',rep]['result'];x=grouped[f,label,mode,v,rep];opt=x['result']
      row=dict(family=f,configuration=label,mode=mode,variant=v,rep=rep,baseline_ms=base['wall_ns']/1e6,optimized_ms=opt['wall_ns']/1e6,speedup=base['wall_ns']/opt['wall_ns'])
      pairs.append(row);ps.append(row)
     reports.append(dict(family=f,configuration=label,mode=mode,variant=v,config=opt['config'],speedup=stats([r['speedup'] for r in ps]),baseline_ms=stats([r['baseline_ms'] for r in ps]),optimized_ms=stats([r['optimized_ms'] for r in ps]),private_element_bytes_per_process=x['optimization_metrics'][0]['private_element_bytes'],used_bytes=opt['used_bytes'],arena_bytes=opt['arena_bytes'],control_bytes=opt['control_bytes']))
   for v in variants:
    tier.append(dict(family=f,configuration=label,variant=v,cxl_dram_slowdown=stats([grouped[f,label,'cxl-on',v,rep]['result']['wall_ns']/grouped[f,label,'dram-on',v,rep]['result']['wall_ns'] for rep in range(5)])))
 ranges={}
 for f in FAMILIES:
  ranges[f]={}
  for v in (VARIANTS[1:2] if f=='libpgas' else VARIANTS[1:]):
   medians=[r['speedup']['median'] for r in reports if r['family']==f and r['variant']==v and r['mode']=='cxl-on']
   ranges[f][v]=dict(configurations=len(medians),minimum=min(medians),maximum=max(medians))
 report=dict(passed=True,jobs=840,native_cxl_jobs=420,configurations=30,repetitions=5,modes=MODES,variants=VARIANTS,controls=21,semantic_mutations=10,extra_mutations=3,accepted_preflight_jobs_excluded=22,boot_id=identity['boot_id'],cxl_speedup_ranges=ranges,comparisons=reports,tier_comparisons=tier,
  scope='Fresh 32 B-runtime baseline; two processes; LAM on; UC CXL vs cached DRAM. Memcached denied-transfer fix common to every arm. Payload/locking/checks retained; no isolated CEU, CXL wire-coalescing, hostile-OS, physical-multi-host or total-memory-budget claim.',
  counter_scope='Only wrapped copy calls and explicit helper word accesses are counted. Direct hashlib, index, lock and other accesses are not totalled; these counters are not CXL wire requests or total device traffic.',
  memory_accounting='Tigon locality: exact private key-directory elements (8 B/key/process), fill timed. arVM: conservative extra temporary element bound 2*capacity for copy64 and 3*capacity for locality, excluding Python/container headers and pre-existing state; not measured RSS. Memcached reuses an existing GET buffer. All retain 2.63 MiB fixture control state.',
  statistics='Median of five same-repetition baseline/variant ratios; all samples and observed min/max, no confidence interval or significance claim. Shared host, variable frequency; cases shuffled and arm order rotated.',
  exclusions=['r2 pilot and its controls, r3 22-job preflight','controls-r3 test-harness setup failed when trying to widen already narrowed permissions; repaired controls-r3b uses separate objects','GAPBS mutation is a legacy control, not new GAPBS performance'],
  evidence_sha256={n:sha((src/n).read_bytes()) for n in ['SHA256SUMS','suite-evidence.tar.gz','formal/results.json','controls-r3b/result.json']})
 out.mkdir(parents=True,exist_ok=True);(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
 with (out/'paired.csv').open('w',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(pairs[0]));w.writeheader();w.writerows(pairs)
 print(json.dumps({k:report[k] for k in ['passed','jobs','native_cxl_jobs','controls','cxl_speedup_ranges']},indent=2))
if __name__=='__main__':main()
