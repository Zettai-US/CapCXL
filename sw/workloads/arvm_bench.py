#!/usr/bin/env python3
"""Run arVM's real sharing API with deterministic concurrent agent traces.

LLM generation is excluded. Full DSec admission/pin checks vs raw Store access,
with the identical native SpinLock and payload path in both cases.
"""
import argparse,json,multiprocessing as mp,os,shutil,tempfile,time,uuid
from pathlib import Path
from store import Store
from dsec import DSec,SandboxStore

def worker(root,role,mode,kind,steps,barrier,queue):
 s=(SandboxStore if mode else Store)(root,role,trace_kind='capcxl-deterministic-agent')
 try:
  s.access('corpus');barrier.wait(60);samples=[];appends=0
  for i in range(steps):
   start=time.monotonic_ns()
   if kind=='append' or (kind=='mixed' and i%5==0):
    s.access('ledger','append',text=f'{role}:{i}\n');appends+=1
   elif kind=='search':
    r=s.access('corpus',query='capability');assert 'capability' in r['text']
   else:r=s.access('corpus');assert r['text'].startswith('capability')
   samples.append(time.monotonic_ns()-start)
  queue.put(dict(role=role,ns=sum(samples),samples=samples,appends=appends));barrier.wait(60)
 finally:s.close()

def run(root,mode,kind,workers,capacity,steps):
 payload=Path('/dev/shm')/('capcxl-arvm-'+uuid.uuid4().hex)
 s=Store.create(root,payload,capacity=capacity)
 processes=[]
 try:
  text=('capability authority and shared state\n'*(capacity//40))[:capacity-128]
  s.seed('corpus',text);s.seed('ledger','')
  specs={f'agent-{i}':dict(grants={'read':['corpus','ledger'],'append':['ledger']}) for i in range(workers)}
  d=DSec.initialize(s,specs)
  for role in specs:d.admit(role)
  ctx=mp.get_context('spawn');barrier=ctx.Barrier(workers+1);queue=ctx.Queue()
  for role in specs:
   p=ctx.Process(target=worker,args=(root,role,mode,kind,steps,barrier,queue));p.start();processes.append(p)
  start=time.monotonic_ns();barrier.wait(60);rows=[queue.get(timeout=120) for p in processes];barrier.wait(60);elapsed=time.monotonic_ns()-start
  for p in processes:p.join(10);assert p.exitcode==0
  contents=s.access('ledger',return_limit=65536)['text'].splitlines()
  expected={f'agent-{w}:{i}' for w in range(workers) for i in range(steps) if kind=='append' or (kind=='mixed' and i%5==0)}
  assert set(contents)==expected and len(contents)==len(expected)
  with d.registry() as state:assert not state['pins']
  for role in specs:d.finish(role,True)
  samples=sorted(t for row in rows for t in row['samples'])
  return dict(family='damer-arvm',workload=kind,workers=workers,capacity=capacity,operations=len(samples),app_check=mode,
              ns=sum(samples),mean_ns=sum(samples)/len(samples),p50_ns=samples[len(samples)//2],p95_ns=samples[int(len(samples)*.95)],
              concurrent_wall_ns=elapsed,checksum=len(contents),verified=True,samples_ns=samples)
 finally:
  for p in processes:
   if p.is_alive():p.terminate()
   p.join()
  s.close();shutil.rmtree(payload)

def main():
 p=argparse.ArgumentParser();p.add_argument('--output',type=Path,required=True);p.add_argument('--workers',type=int,default=1);p.add_argument('--capacity',type=int,default=4096);p.add_argument('--steps',type=int,default=50);p.add_argument('--reps',type=int,default=7);p.add_argument('--kind',choices=['read','search','append','mixed'],required=True);a=p.parse_args()
 a.output.mkdir(parents=True,exist_ok=False)
 assert a.workers in (1,2,4) and a.capacity in (4096,65536,1048576) and 10<=a.steps<=100
 for rep in range(a.reps):
  for j in range(2):
   mode=(rep+j)%2;row=run(a.output/f'r{rep}-m{mode}',mode,a.kind,a.workers,a.capacity,a.steps);row['rep']=rep
   (a.output/f'r{rep}-m{mode}.json').write_text(json.dumps(row)+'\n')
   row.pop('samples_ns');print('RESULT '+json.dumps(row),flush=True)
if __name__=='__main__':main()
