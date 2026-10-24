from pathlib import Path
import json,hashlib,os,fcntl,time
root=Path('/root/capcxl-allocator-gapbs-20261024');suite=root/'suite'
read=lambda p:json.loads(p.read_text())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
result=read(root/'formal/result.json');identity=read(root/'formal/identity.json')
assert result['passed'] and result['jobs']==800
lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
for manifest in ['source-sha256.json','binary-sha256.json']:
 for name,digest in read(suite/manifest).items():assert sha(suite/name)==digest,name
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip();assert boot==identity['boot_id']
ceu=read(Path('/sys/bus/pci/devices/0000:3b:00.0/ceu_check'));assert ceu==result['ceu']
refs=int(Path('/sys/module/capcxl_pid_windows/refcnt').read_text());assert refs==0
versions={name:Path('/sys/module',name,'srcversion').read_text().strip() for name in identity['modules']}
for name,m in identity['modules'].items():assert versions[name]==m['srcversion'] and sha(Path(m['path']))==m['sha256']
auto=Path('/sys/bus/dax/drivers_autoprobe').read_text().strip();bound=[str(p) for p in Path('/sys/bus/dax/devices').glob('*') if (p/'driver').exists()];assert auto=='0' and not bound
aer={str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')};assert aer==read(root/'formal/aer-after.json')
state=dict(boot_id=boot,kernel=os.uname().release,ceu=ceu,window_refcnt=refs,module_srcversions=versions,dax_autoprobe=auto,bound_dax=bound,source_manifest_verified=True,binary_manifest_verified=True,source_files=len(read(suite/'source-sha256.json')),completed_utc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),loadavg=Path('/proc/loadavg').read_text().strip(),no_reboot_reload_or_flash=True)
(root/'final-state.json').write_text(json.dumps(state,indent=2)+'\n');print(json.dumps(state,indent=2))
