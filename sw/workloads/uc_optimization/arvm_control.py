#!/usr/bin/env python3
"""Exercise per-operation policy/checksum checks after a warmed read, DRAM only."""
import argparse,json,os,sys,tempfile,shutil
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--suite',type=Path,required=True);p.add_argument('--case',choices=['revoke','corrupt','overflow','conflict'],required=True);a=p.parse_args()
assert os.environ['CAPCXL_BENCH_BACKEND']=='dram'
sys.path.insert(0,str(a.suite/'sources/damer/workloads/agent_sharing'))
import arvm_arena as arena
from store import Store
from dsec import DSec,SandboxStore
arena.lib.bs_open(131072)
tmp=Path(tempfile.mkdtemp(prefix='capcxl-opt-control-',dir='/dev/shm'));root=tmp/'store';s=Store.create(root,tmp/'payload',capacity=4096,node=0,lock_node=0,require_cxl=False)
s.seed('corpus','capability integrity');s.seed('ledger','')
d=DSec.initialize(s,{'agent':dict(grants={'read':['corpus','ledger'],'write':['corpus'],'append':['ledger']})});d.admit('agent');s.close()
s=SandboxStore(root,'agent');original=s.access('corpus');assert original['text']=='capability integrity'
try:
 if a.case=='revoke':
  s.dsec.revoke('agent','corpus')
  try:s.access('corpus')
  except PermissionError:pass
  else:raise AssertionError('revoked snapshot remained readable')
 elif a.case=='corrupt':
  grant=s.backend.acquire('corpus','write',10)
  try:s._map('corpus')[0]^=1
  finally:s.backend.release(grant['token'])
  try:s.access('corpus')
  except RuntimeError as e:assert 'payload checksum mismatch' in str(e)
  else:raise AssertionError('corrupted payload accepted')
 elif a.case=='overflow':
  try:s.access('ledger','append',text='x'*4097)
  except ValueError as e:assert 'capacity exceeded' in str(e)
  else:raise AssertionError('oversized append accepted')
  assert s.access('ledger')['text']==''
 else:
  result=s.access('corpus','write',text='wrong',expected_version=99)
  assert result['error']=='version_conflict' and s.access('corpus')['text']==original['text']
 with s.dsec.registry() as state:assert not state['pins']
 print('ARVM_CONTROL_RESULT '+json.dumps(dict(passed=True,case=a.case,variant=os.environ['CAPCXL_WORKLOAD_OPT'],native_cxl_hardware=False)))
finally:s.close();shutil.rmtree(tmp)
