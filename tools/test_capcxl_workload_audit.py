#!/usr/bin/env python3
"""Ensure the offline audit rejects resealed semantic evidence corruption."""
import hashlib,json,shutil,subprocess,tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1];src=root/'results/workload-opt-20261024';audit=root/'tools/audit_capcxl_workload_optimization.py';rows=[]
for case in ['missing-cell','changed-time','missing-native-revoke']:
 with tempfile.TemporaryDirectory(prefix='capcxl-audit-mutation-') as tmp:
  target=Path(tmp)/'evidence';shutil.copytree(src,target);p=target/'formal/results.json';data=json.loads(p.read_text())
  if case=='missing-cell':data.pop()
  elif case=='changed-time':data[0]['result']['wall_ns']+=1
  else:
   x=next(x for x in data if x['job']['mode']=='cxl-on');x['result']['revoked_fault']=False
   log=target/'formal'/(x['label']+'.log');lines=log.read_text().splitlines()
   lines=[('LAM_WORKLOAD_RESULT '+json.dumps(x['result'])) if line.startswith('LAM_WORKLOAD_RESULT ') else line for line in lines];log.write_text('\n'.join(lines)+'\n')
  p.write_text(json.dumps(data,indent=2)+'\n')
  files=sorted(f for f in target.rglob('*') if f.is_file() and f.name!='SHA256SUMS')
  (target/'SHA256SUMS').write_text(''.join(hashlib.sha256(f.read_bytes()).hexdigest()+'  '+str(f.relative_to(target))+'\n' for f in files))
  r=subprocess.run(['python3',str(audit),'--evidence',str(target),'--output',str(Path(tmp)/'out')],capture_output=True,text=True)
  expected={'missing-cell':'matrix cardinality','changed-time':'raw result differs','missing-native-revoke':'native grant/revoke coverage'}[case]
  assert r.returncode!=0 and 'AssertionError: '+expected in r.stderr,(case,r.stdout,r.stderr)
  rows.append(dict(case=case,detected=True,returncode=r.returncode,stderr=r.stderr))
(root/'papereval/workload-optimization/audit-tests.json').write_text(json.dumps(dict(passed=True,checker_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),auditor_sha256=hashlib.sha256(audit.read_bytes()).hexdigest(),mutations=rows,native_hardware_accessed=False),indent=2)+'\n')
print('Independent auditor rejected all three resealed evidence mutations.')
