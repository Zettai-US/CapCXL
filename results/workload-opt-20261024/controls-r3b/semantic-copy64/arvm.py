#!/usr/bin/env python3
"""Two processes exercising actual Damer Store/DSec, without LLM generation."""
import argparse,json,os,shutil,tempfile,time
from pathlib import Path
import arvm_arena as arena
from store import Store
from dsec import DSec,SandboxStore
p=argparse.ArgumentParser();p.add_argument('--kind',choices=['read','search','append','mixed'],required=True);p.add_argument('--capacity',type=int,required=True);p.add_argument('--steps',type=int,required=True);p.add_argument('--dsec',type=int,choices=[0,1],default=1);a=p.parse_args()
assert a.capacity in (4096,65536,1048576) and 10<=a.steps<=1000
lib=arena.lib;lib.bs_open(2*a.capacity+65536)
tmp=Path(tempfile.mkdtemp(prefix='capcxl-lam-arvm-',dir='/dev/shm'));root=tmp/'store';payload=tmp/'payload'
s=Store.create(root,payload,capacity=a.capacity,node=0,lock_node=0,require_cxl=False)
s.seed('corpus',('capability authority and shared state\n'*(a.capacity//40))[:a.capacity-128]);s.seed('ledger','')
specs={f'agent-{i}':dict(grants={'read':['corpus','ledger'],'append':['ledger']}) for i in range(2)}
d=DSec.initialize(s,specs)
for role in specs: d.admit(role)
s.close();lib.bs_prepare();child=os.fork()
if child:lib.bs_parent(child,3);role=0
else:lib.bs_child();role=1
s=(SandboxStore if a.dsec else Store)(root,f'agent-{role}',trace_kind='native-lam-cxl-sharing')
try:
 s.access('corpus');lib.bs_barrier();lib.bs_copy_reset();start=time.monotonic_ns();checksum=0
 for i in range(a.steps):
  if a.kind=='append' or (a.kind=='mixed' and i%5==0):
   s.access('ledger','append',text='');checksum+=1
  elif a.kind=='search':
   r=s.access('corpus',query='capability');assert 'capability' in r['text'];checksum+=len(r['text'])
  else:
   r=s.access('corpus');assert r['text'].startswith('capability');checksum+=len(r['text'])
 lib.bs_record(a.steps,time.monotonic_ns()-start,checksum);lib.bs_copy_report(b'arvm',(3 if arena.opt_mode()==2 else 2)*a.capacity if arena.opt_mode() else 0,0);lib.bs_barrier()
finally:s.close()
s=Store(root,f'verifier-{role}')
try:
 contents=s.access('ledger',return_limit=a.capacity)['text'].splitlines()
 expected={f'agent-{r}:{i}' for r in range(2) for i in range(a.steps) if a.kind=='append' or (a.kind=='mixed' and i%5==0)}
 assert set(contents)==expected and len(contents)==len(expected)
 with DSec(s).registry() as state:assert not state['pins']
finally:s.close()
lib.bs_finish(b'arvm',json.dumps(dict(kind=a.kind,capacity=a.capacity,steps=a.steps,dsec=a.dsec)).encode())
shutil.rmtree(tmp)
