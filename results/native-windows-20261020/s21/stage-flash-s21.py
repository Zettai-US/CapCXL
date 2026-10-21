from pathlib import Path
import json,subprocess,hashlib,getpass
root=Path('/root/CapCXL');base=root/'build/board-20261020';package=root/'build/sof-20261020-windows-s21'
assembly=json.loads((package/'assembly.json').read_text());assert assembly['state']=='PACKAGED'
artifact=next(x for x in assembly['artifacts'] if x['file'].endswith('.rbf'))
p=Path(artifact['file']);assert hashlib.sha256(p.read_bytes()).hexdigest()==artifact['sha256']
target='/home/shu/capcxl-capacity-20261015/image/'+p.name
subprocess.run(['ssh','-o','BatchMode=yes','shu','test ! -e '+target],check=True,timeout=30)
subprocess.run(['scp','-q',str(p),'shu:'+target],check=True,timeout=90)
digest=subprocess.check_output(['ssh','-o','BatchMode=yes','shu','sha256sum '+target],text=True,timeout=30).split()[0]
assert digest==artifact['sha256']
print('S21 staged RBF hash verified',flush=True)
password=getpass.getpass('shu sudo: ')
subprocess.run(['python3',str(root/'tools/flash_capcxl_capacity.py'),'--package',str(package),
    '--preflight',str(base/'preflash-s21/preflight.json'),'--container','capcxl-capacity-usb026',
    '--output',str(base/'flash-s21')],input=password+'\n',text=True,check=True)
