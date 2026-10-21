"""Gracefully power off the verified idle factory host, then cold-start the verified ABI-4 image."""
from pathlib import Path
from datetime import datetime,timezone
import json,subprocess,shlex,os,getpass,time,hashlib
base=Path('/root/CapCXL/build/board-20261020')
package=Path('/root/CapCXL/build/sof-20261020-windows-s21')
pre=json.loads((base/'preflash-s21/preflight.json').read_text())
flash=json.loads((base/'flash-s21/flash-verified.json').read_text())
assembly=json.loads((package/'assembly.json').read_text())
assert assembly['state']=='PACKAGED' and assembly['physical_timing_passed']
assert assembly['review_sha256']==hashlib.sha256((package/'acceptance-review.json').read_bytes()).hexdigest()
artifact=next(a for a in assembly['artifacts'] if a['file'].endswith('.rbf'))
assert Path(artifact['file']).name==flash['image'] and artifact['sha256']==flash['sha256']
assert flash['flash_sha256_verified'] and flash['selected_for_next_boot'] and flash['all_other_entries_unchanged']
sudo=getpass.getpass('shu sudo: ');password=getpass.getpass('Server BMC credential: ')
out=base/'coldboot-s21';out.mkdir()
journal=(out/'actions.jsonl').open('x',buffering=1)
def event(**kw):
    journal.write(json.dumps(dict(utc=datetime.now(timezone.utc).isoformat(),**kw))+'\n');journal.flush();os.fsync(journal.fileno())
def run(label,argv,timeout=60,**kw):
    event(state='INTENT',label=label,argv=argv)
    r=subprocess.run(argv,text=True,capture_output=True,timeout=timeout,**kw)
    (out/(label+'.stdout')).write_text(r.stdout);(out/(label+'.stderr')).write_text(r.stderr)
    event(state='RETURNED',label=label,exit_code=r.returncode)
    assert r.returncode==0,label
    print(label,'PASS',flush=True);return r.stdout
ssh=['ssh','-o','BatchMode=yes','-o','ConnectTimeout=10']
def card(label,*argv):
    return run(label,ssh+['shu',"sudo -S -p '' "+shlex.join(['docker','exec',pre['container'],*argv])],input=sudo+'\n')
def fpga(label,*argv):
    raw=card(label,'bw_bmc_fpga_load','--json','-i','USB',*argv)
    obj=json.JSONDecoder().raw_decode(raw[raw.index('{'):])[0];assert obj['status'];return obj['data']
cards=json.loads(card('card','bw_card_list','--json','-v','-i','USB'))
assert len(cards)==1 and cards[0]['serial_number']=='9100125' and cards[0]['card_status']['fpga_state']=='Configured Normal'
assert fpga('current','current')['current_image']==pre['current_image']
for label,name,digest in [('factory-hash',pre['current_image'],flash['factory_sha256']),('native-hash',flash['image'],flash['sha256'])]:
    assert card(label,'bw_bmc_fpga_load','-i','USB','hash',name).split()[:2]==[digest,name]
entries={e['name']:e for e in fpga('table','table')['table'] if e['name']!='<unused>'}
assert [e['name'] for e in entries.values() if e['priority']==0]==[flash['image']]
assert entries[pre['current_image']]['priority']==1
script=r'''from pathlib import Path
import os,json,subprocess,fcntl,hashlib,re
assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==EXPECTED_BOOT
assert os.uname().release=='6.18.0-rc5-capcxl-lam-20261017'
assert Path('/sys/class/dmi/id/board_serial').read_text().strip()=='WM263S002951'
env=dict(line.split('=',1) for line in subprocess.check_output(['grub-editenv','list'],text=True).splitlines() if '=' in line)
assert env.get('saved_entry')=='capcxl-lam-6.18-20261017' and not env.get('next_entry')
for name,expected in [('vmlinuz-6.18.0-rc5-capcxl-lam-20261017','8471556c1032b765a1efa08fa7883412c841188007734f53a669306b1bc9d0a4'),('initrd.img-6.18.0-rc5-capcxl-lam-20261017','b5f2c01a78be5f554097c776f0ff1906860b0f4bf6727263bb224669379f05ba')]:
 assert hashlib.sha256(Path('/boot',name).read_bytes()).hexdigest()==expected
lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a');fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
pf=Path('/sys/bus/pci/devices/0000:15:00.0')
assert (pf/'vendor').read_text().strip()=='0x12ba' and (pf/'device').read_text().strip()=='0x0075'
assert not (pf/'driver').exists() and (pf/'enable').read_text().strip()=='0'
for name in ['capcxl_windows','capcxl_windows_test','capcxl_memory','kmem','ia780i_eth','cxl_type2_accel']:
 assert not Path('/sys/module',name).exists()
assert not list(Path('/sys/bus/dax/devices').glob('*'))
assert not any(p.name.startswith(('mem','endpoint','region')) for p in Path('/sys/bus/cxl/devices').glob('*'))
print('Verified idle factory boot and exact saved 6.18 LAM kernel; graceful poweroff',flush=True)
subprocess.run(['sync'],check=True)
subprocess.run(['systemctl','poweroff','--no-block'],check=True)
'''.replace('EXPECTED_BOOT',repr(pre['boot_id']))
ipmi=['ipmitool','-I','lanplus','-H','128.114.53.113','-U','ADMIN','-E']
env=dict(os.environ,IPMI_PASSWORD=password)
assert 'WM263S002951' in run('server-fru',ipmi+['fru','print'],env=env)
assert 'Chassis Power is on' in run('power-before',ipmi+['chassis','power','status'],env=env)
event(state='SHUTDOWN_INTENT',old_boot=pre['boot_id'],target_image=flash['image'])
run('graceful-poweroff',ssh+['6787p','python3 -'],input=script)
for n in range(30):
    time.sleep(5)
    if 'Chassis Power is off' in run('power-poll-'+str(n),ipmi+['chassis','power','status'],env=env):break
else:raise RuntimeError('Graceful shutdown not confirmed; no forced power action issued')
time.sleep(8)
assert 'Chassis Power is off' in run('power-off-confirmed',ipmi+['chassis','power','status'],env=env)
run('power-on',ipmi+['chassis','power','on'],env=env)
result=dict(coldboot_issued=True,old_boot_id=pre['boot_id'],target_image=flash['image'],target_sha256=flash['sha256'],graceful_poweroff_confirmed=True,flash_priorities_mutated=False,image_after_boot_verified=False,sol_session_touched=False)
(out/'result.json').write_text(json.dumps(result,indent=2)+'\n');event(state='COMPLETE',**result)
print('CONTROLLED_COLD_BOOT_ISSUED',flush=True)
