"""Read-only image verification; create a narrowly scoped USB container only if the BMC re-enumerates."""
from pathlib import Path
from datetime import datetime,timezone
import json,subprocess,shlex,getpass
base=Path('/root/CapCXL/build/board-20261020')
flash=json.loads((base/'flash-s21/flash-verified.json').read_text())
pre=json.loads((base/'preflash-s21/preflight.json').read_text())
password=getpass.getpass('shu sudo: ')
ssh=['ssh','-o','BatchMode=yes','-o','ConnectTimeout=10','-o','LogLevel=ERROR']
def host(argv,stdin=None):return subprocess.check_output(ssh+argv,input=stdin,text=True,timeout=45)
boot=host(['6787p','cat /proc/sys/kernel/random/boot_id']).strip();assert boot!=pre['boot_id']
values=host(['shu','cat /sys/bus/usb/devices/1-2.1/{idVendor,idProduct,busnum,devnum}']).split()
assert values[:2]==['2528','0008'];bus,dev=map(int,values[2:]);assert bus==1
device='/dev/bus/usb/%03d/%03d'%(bus,dev);container='capcxl-capacity-usb%03d'%dev
def docker(*argv):return host(['shu',"sudo -S -p '' "+shlex.join(['docker',*argv])],password+'\n')
if container!=pre['container']:
    existing=docker('ps','-a','--format','{{.Names}}').splitlines()
    assert container not in existing,'Inspect pre-existing container separately'
    print(docker('run','--detach','--name',container,'--network','none','--device',device,
        '--mount','type=bind,src=/home/shu/capcxl-capacity-20261015,dst=/artifacts,readonly',
        '--entrypoint','/bin/sleep','sha256:830629ef1cbc98ec2dc326da3dacf90de7474e13f8144bc7c1bc7c40cc22c67b','infinity').strip())
fmt='{"running":{{json .State.Running}},"image":{{json .Image}},"privileged":{{json .HostConfig.Privileged}},"network":{{json .HostConfig.NetworkMode}},"devices":{{json .HostConfig.Devices}},"mounts":{{json .Mounts}}}'
cfg=json.loads(docker('inspect','--format',fmt,container))
assert cfg['running'] and not cfg['privileged'] and cfg['network']=='none'
assert cfg['image']=='sha256:830629ef1cbc98ec2dc326da3dacf90de7474e13f8144bc7c1bc7c40cc22c67b'
assert len(cfg['devices'])==1 and cfg['devices'][0]['PathOnHost']==device
assert len(cfg['mounts'])==1 and cfg['mounts'][0]['Source']=='/home/shu/capcxl-capacity-20261015' and not cfg['mounts'][0]['RW']
(base/'postboot-container-s21.json').write_text(json.dumps(dict(utc=datetime.now(timezone.utc).isoformat(),container=container,device=device,config=cfg),indent=2)+'\n')
subprocess.run(['python3',str(base/'capture-image-s21.py'),'--container',container,
    '--expected-boot',boot,'--expected-image',flash['image'],'--expected-sha256',flash['sha256'],
    '--mode','native','--output',str(base/'image-after-s21')],input=password+'\n',text=True,check=True)
profile=dict(schema=1,abi=4,controlled_lab_review=True,card_serial='9100125',
    native_transport_contract='trusted-kernel-uc-mapping-windows',capacity_bytes=2**35,
    payload_bytes=33317453824,hpa=277025390592,image=flash['image'],rbf_sha256=flash['sha256'])
(base/'profile-s21.json').write_text(json.dumps(profile,indent=2)+'\n')
subprocess.run(['scp','-q',str(base/'profile-s21.json'),str(base/'image-after-s21/image-evidence.json'),
    '6787p:/root/capcxl-windows-20261020/'],check=True,timeout=30)
print('S21_IMAGE_ATTESTED_AND_PROFILE_STAGED',boot,flush=True)
