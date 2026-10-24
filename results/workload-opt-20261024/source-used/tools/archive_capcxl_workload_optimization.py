#!/usr/bin/env python3
"""Seal a completed native cohort without changing the running card."""
import argparse, fcntl, hashlib, json, os, tarfile
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--root',type=Path,required=True);a=p.parse_args();r=a.root
load=lambda p:json.loads(p.read_text())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
status=load(r/'formal/result.json');assert status['passed'] and status['jobs']==840
identity=load(r/'formal/identity.json');suite=r/'suite-r3'
with open('/run/lock/capcxl-0000:3b:00.0.lock','a') as lock:
 fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
 for manifest in ['source-sha256.json','binary-sha256.json']:
  for name,h in load(suite/manifest).items():assert sha(suite/name)==h,name
 final=dict(boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),kernel=os.uname().release,
  ceu=load(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check')),
  window_refcnt=int(Path('/sys/module/capcxl_pid_windows/refcnt').read_text()),
  dax_autoprobe=Path('/sys/bus/dax/drivers_autoprobe').read_text().strip(),
  bound_dax=[p.name for p in Path('/sys/bus/dax/devices').glob('*') if (p/'driver').exists()],
  source_manifest_verified=True,binary_manifest_verified=True,
  module_srcversions={n:Path('/sys/module',n,'srcversion').read_text().strip() for n in identity['modules']},
  module_sha256={n:sha(Path(m['path'])) for n,m in identity['modules'].items()})
 assert final['boot_id']==identity['boot_id'] and final['ceu']==identity['ceu']
 assert final['window_refcnt']==0 and final['dax_autoprobe']=='0' and not final['bound_dax']
 for n,m in identity['modules'].items():assert final['module_srcversions'][n]==m['srcversion'] and final['module_sha256'][n]==m['sha256']
 (r/'final-state.json').write_text(json.dumps(final,indent=2)+'\n')
 paths=set()
 for manifest in ['source-sha256.json','binary-sha256.json']:
  paths.update(load(suite/manifest));paths.add(manifest)
 paths.update(['parent-source-sha256.json','parent-binary-sha256.json','optimization-build.json'])
 with tarfile.open(r/'suite-evidence.tar.gz','w:gz') as tar:
  for name in sorted(paths):tar.add(suite/name,arcname=name,recursive=False)
print('WORKLOAD_OPT_ARCHIVE_PASS')
