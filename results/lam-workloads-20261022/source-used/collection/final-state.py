import fcntl,hashlib,json,os,time
from pathlib import Path
r=Path('/root/capcxl-lam-workloads-20261022')
status=json.loads((r/'matrix/result.json').read_text())
assert status['passed'] and status['jobs']==800
lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
identity=json.loads((r/'matrix/identity.json').read_text())
counts={}
for kind in ['source','binary']:
 manifest=json.loads((r/(kind+'-sha256.json')).read_text())
 for name,h in manifest.items():assert hashlib.sha256((r/name).read_bytes()).hexdigest()==h,name
 counts[kind]=len(manifest)
versions={n:Path('/sys/module',n,'srcversion').read_text().strip() for n in identity['modules']}
for n,m in identity['modules'].items():
 assert versions[n]==m['srcversion'] and hashlib.sha256(Path(m['path']).read_bytes()).hexdigest()==m['sha256']
result=dict(time_utc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),kernel=os.uname().release,
 boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),
 ceu=json.loads(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check').read_text()),
 window_refcnt=int(Path('/sys/module/capcxl_pid_windows/refcnt').read_text()),
 dax_autoprobe=Path('/sys/bus/dax/drivers_autoprobe').read_text().strip(),
 bound_dax=[p.name for p in Path('/sys/bus/dax/devices').glob('*') if (p/'driver').exists()],
 module_srcversions=versions,source_manifest_verified=True,binary_manifest_verified=True,
 source_files=counts['source'],binary_files=counts['binary'])
assert result['boot_id']==identity['boot_id'] and result['ceu']==identity['ceu']
assert result['window_refcnt']==0 and not result['bound_dax'] and result['dax_autoprobe']=='0'
assert {str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}==json.loads((r/'matrix/aer-after.json').read_text())
(r/'final-state.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
