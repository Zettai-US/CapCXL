"""Read-only current-boot S21 image capture for the kernel-6.18 PID prototype. Credential on stdin."""
from pathlib import Path
from datetime import datetime,timezone
import argparse,json,re,shlex,subprocess,sys,termios

p=argparse.ArgumentParser(description=__doc__)
for k in ('container','expected-boot','expected-image','expected-sha256'):
    p.add_argument('--'+k,required=True)
p.add_argument('--mode',choices=['factory','native'],required=True)
p.add_argument('--output',type=Path,required=True)
a=p.parse_args()
assert re.fullmatch(r'capcxl-capacity-usb[0-9]+',a.container)
assert re.fullmatch(r'[A-Za-z0-9_.-]+\.rbf',a.expected_image)
assert re.fullmatch(r'[a-f0-9]{64}',a.expected_sha256)
if sys.stdin.isatty():
    attrs=termios.tcgetattr(0);attrs[3]&=~termios.ECHO
    termios.tcsetattr(0,termios.TCSANOW,attrs)
password=sys.stdin.readline()
assert password.strip()
a.output.mkdir(parents=True,exist_ok=False)

def run(label,argv,**kwargs):
    r=subprocess.run(argv,capture_output=True,text=True,timeout=120,**kwargs)
    (a.output/(label+'.stdout')).write_text(r.stdout)
    (a.output/(label+'.stderr')).write_text(r.stderr)
    assert r.returncode==0,label
    print(label,'PASS',flush=True)
    return r.stdout

def host(label):
    code="""from pathlib import Path
import json,os
assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==%r
r=dict(boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),kernel=os.uname().release,cmdline=Path('/proc/cmdline').read_text().strip(),pci=[])
assert r['kernel']=='6.18.0-rc5-capcxl-lam-20261017'
assert 'systemd.mask=cxl-devdax.service' in r['cmdline']
for directory,pattern in [('/sys/bus/cxl/devices','mem*'),('/sys/bus/cxl/devices','region*'),('/sys/bus/dax/devices','*')]:
 assert not list(Path(directory).glob(pattern)),directory
for module in ('cxl_type2_accel','ia780i_eth','capcxl_memory','capcxl_windows','capcxl_windows_test','capcxl_pid_windows','capcxl_pid_windows_test','kmem'):
 assert not Path('/sys/module',module).exists(),module
for p in Path('/sys/bus/pci/devices').glob('*'):
 vendor=(p/'vendor').read_text().strip();device=(p/'device').read_text().strip()
 if vendor=='0x12ba' or (vendor=='0x8086' and device=='0x0ddb'):
  r['pci'].append(dict(bdf=p.name,**{k:(p/k).read_text().strip() for k in ('vendor','device','class','revision','enable')},driver=(p/'driver').resolve().name if (p/'driver').exists() else None))
if %r=='factory':
 assert len(r['pci'])==1
 q=r['pci'][0];assert q['vendor']=='0x12ba' and q['device']=='0x0075' and q['driver'] is None and q['enable']=='0'
else:
 assert len(r['pci'])==2
 q={p['bdf']:p for p in r['pci']}
 for pf,cls in [('0000:3b:00.0','0x050210'),('0000:3b:00.1','0x120000')]:
  assert q[pf]['class']==cls and q[pf]['revision']=='0x03' and q[pf]['driver'] is None
print(json.dumps(r,indent=2))
"""%(a.expected_boot,a.mode)
    return json.loads(run(label,['ssh','-o','LogLevel=ERROR','-o','ConnectTimeout=10','6787p','python3 -'],input=code))

def bmc(label,*argv):
    cmd="sudo -S -p '' "+shlex.join(['docker','exec',a.container,*argv])
    return run(label,['ssh','-o','LogLevel=ERROR','-o','ConnectTimeout=10','shu',cmd],input=password)

def fpga(label,*argv):
    raw=bmc(label,'bw_bmc_fpga_load','--json','-i','USB',*argv)
    d=json.JSONDecoder().raw_decode(raw[raw.index('{'):])[0]
    assert d['status'] is True
    return d['data']

before=host('host-before')
cards=json.loads(bmc('card','bw_card_list','--json','-v','-i','USB'))
assert len(cards)==1 and cards[0]['serial_number']=='9100125'
assert cards[0]['card_status']['fpga_state']=='Configured Normal'
assert fpga('current-before','current')['current_image']==a.expected_image
words=bmc('flash-hash','bw_bmc_fpga_load','-i','USB','hash',a.expected_image).split()
assert words[:2]==[a.expected_sha256,a.expected_image]
table=fpga('table','table')['table']
assert fpga('current-after','current')['current_image']==a.expected_image
after=host('host-after')
assert before==after
result=dict(utc=datetime.now(timezone.utc).isoformat(),boot_id=a.expected_boot,
    card_serial='9100125',current_image=a.expected_image,rbf_sha256=a.expected_sha256,
    current_image_verified=True,flash_sha256_verified=True,fpga_configured_normal=True,
    mode=a.mode,host=after,entries={r['name']:r for r in table if r['name']!='<unused>'})
(a.output/'image-evidence.json').write_text(json.dumps(result,indent=2)+'\n')
print('SAME_BOOT_IMAGE_ATTESTED',flush=True)
