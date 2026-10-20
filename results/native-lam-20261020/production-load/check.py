from pathlib import Path
import hashlib,json,os,subprocess,re
stage=Path('/root/capcxl-windows-20261020/stage')
out=Path('/root/capcxl-windows-20261020/production-load');out.mkdir(exist_ok=False)
boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip()
assert boot=='5cda0cad-b699-426c-9b4d-097e2347ec34'
assert os.uname().release=='6.18.0-rc5-capcxl-lam-20261017'
pf=Path('/sys/bus/pci/devices/0000:15:00.0')
def identity():return {n:(pf/n).read_text().strip() for n in ['vendor','device','class','revision','enable']}
expected=dict(vendor='0x12ba',device='0x0075',**{'class':'0x120000'},revision='0x01',enable='0')
assert identity()==expected and not (pf/'driver').exists()
assert not any((p/'vendor').read_text().strip()=='0x8086' and (p/'device').read_text().strip()=='0x0ddb' for p in Path('/sys/bus/pci/devices').iterdir())
assert not any(Path('/sys/module',n).exists() for n in ['einj','cxl_core','capcxl_memory','capcxl_windows'])
def run(name,argv,expected=0):
 r=subprocess.run(argv,text=True,capture_output=True,timeout=60)
 (out/(name+'.stdout')).write_text(r.stdout);(out/(name+'.stderr')).write_text(r.stderr)
 (out/(name+'.json')).write_text(json.dumps(dict(argv=argv,exit_code=r.returncode),indent=2)+'\n')
 assert r.returncode==expected,(name,r.returncode,r.stderr)
 return r.stdout
before=run('dmesg-before',['dmesg','--time-format','raw'])
paths={'einj':Path(run('einj-path',['modinfo','-n','einj']).strip()),'cxl_core':stage/'cxl/core/cxl_core.ko','capcxl_memory':stage/'driver/capcxl_memory.ko','capcxl_windows':stage/'driver/capcxl_windows.ko'}
for name,p in paths.items():assert run('vermagic-'+name,['modinfo','-F','vermagic',str(p)]).split()[0]==os.uname().release
try:
 run('load-einj',['modprobe','einj'])
 run('load-core',['insmod',str(paths['cxl_core'])])
 run('load-memory',['insmod',str(paths['capcxl_memory']),'enable_memory=0','trace_probe=1'])
 assert Path('/sys/module/capcxl_memory').exists()
 assert not [p for p in Path('/sys/bus/pci/drivers/capcxl_memory').iterdir() if re.fullmatch(r'[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]',p.name)]
 run('reject-factory',['insmod',str(paths['capcxl_windows']),'bdf=0000:15:00.0'],1)
 assert 'No such device' in (out/'reject-factory.stderr').read_text()
 assert not Path('/sys/module/capcxl_windows').exists()
finally:
 for name in ['capcxl_memory','cxl_core','einj']:
  if Path('/sys/module',name).exists():run('unload-'+name,['rmmod',name])
after=run('dmesg-after',['dmesg','--time-format','raw'])
assert after.startswith(before),'kernel log rotated'
new=after[len(before):];(out/'new-dmesg.log').write_text(new)
assert not re.search(r'BUG:|Oops:|WARNING:|general protection fault|Hardware Error|Machine check|Unknown symbol',new,re.I),new
assert identity()==expected and not (pf/'driver').exists()
assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot
report=dict(passed=True,scope='Production module dependency/load test on factory card; ABI-4 driver rejects factory identity before MMIO. No native CXL memory access.',boot_id=boot,kernel=os.uname().release,modules_sha256={n:hashlib.sha256(p.read_bytes()).hexdigest() for n,p in paths.items()},dependency='cxl_core requires einj; loading module performs no error injection',factory_identity=identity(),native_cxl_hardware_test=False,modules_unloaded=True)
(out/'result.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
