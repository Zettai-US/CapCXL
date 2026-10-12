"""Explicit CapCXL devdax mappings for the arVM prototype.

Descriptor files carry offsets only. Payload, live DSec records, and native
SpinLock words are in the selected mapping. No CXL NUMA-node substitution.
"""
import ctypes,fcntl,json,mmap,os,stat
from pathlib import Path
ALIGN=2**21
owners={}
def mode():
 value=os.environ['CAPCXL_BACKEND'];assert value in ('dax','dram');return value
def hardware(node):
 if mode()=='dram':return dict(backend='dram-shared-arena',verified_cxl_node=False,node=0)
 p=Path('/sys/bus/dax/devices/dax0.0')
 assert (p/'driver').resolve().name=='device_dax' and int((p/'size').read_text(),0)==2**32
 return dict(backend='native-capcxl-devdax',device='/dev/dax0.0',hpa=int((p/'resource').read_text(),0),bytes=2**32,verified_cxl_node=True,node=None)
def map_file(fd,length):
 path=Path(os.readlink(f'/proc/self/fd/{fd}'))
 root=path.parent.parent if path.parent.name in ('.records','.locks') else path.parent
 state=Path(os.environ['CAPCXL_ARENA_STATE'])
 with state.open('a+') as lock:
  fcntl.flock(lock,fcntl.LOCK_EX);lock.seek(0);raw=lock.read();next_offset=json.loads(raw)['next'] if raw else 0
  os.lseek(fd,0,0);hdr=os.read(fd,128)
  if hdr.startswith(b'CAPCXL_ARENA '):
   desc=json.loads(hdr.split(b'\n')[0][13:]);assert desc['size']==length
  else:
   if hdr.strip(b'\0'):raise RuntimeError('unrecognized arena descriptor')
   span=(length+ALIGN-1)//ALIGN*ALIGN
   if next_offset+span>2**32:raise MemoryError('DAX arena full')
   desc=dict(offset=next_offset,size=length,span=span)
   encoded=b'CAPCXL_ARENA '+json.dumps(desc).encode()+b'\n';assert len(encoded)<=128
   os.pwrite(fd,encoded,0)
   lock.seek(0);lock.truncate();lock.write(json.dumps(dict(next=next_offset+span)));lock.flush()
 target='/dev/dax0.0' if mode()=='dax' else str(root/'.dram-arena')
 flags=os.O_RDWR | (os.O_CREAT if mode()=='dram' else 0)
 backing=os.open(target,flags,0o600)
 try:
  if mode()=='dram':
   with state.open() as f:total=json.load(f)['next']
   if os.fstat(backing).st_size<total:os.ftruncate(backing,total)
  else:assert stat.S_ISCHR(os.fstat(backing).st_mode)
  base=mmap.mmap(backing,desc['span'],offset=desc['offset'])
 finally:os.close(backing)
 view=memoryview(base)[:length];address=ctypes.addressof(ctypes.c_char.from_buffer(view))
 owners[address]=(base,view,desc,target)
 return view

def bind(buf,node):
 # DRAM placement is set by numactl before mapping. Device-DAX has no normal
 # struct-page NUMA placement; verify its file and HPA instead.
 if isinstance(buf,memoryview):return
 from store import original_bind
 return original_bind(buf,node)
def placement(buf,node):
 address=ctypes.addressof(ctypes.c_char.from_buffer(buf))
 if address in owners:
  base,view,desc,target=owners[address]
  maps=Path('/proc/self/maps').read_text().splitlines()
  line=next((x for x in maps if int(x.split('-')[0],16)<=address<int(x.split('-')[1].split()[0],16)),None)
  if not line or target not in line:raise RuntimeError('mapping provenance mismatch')
  return dict(backend=mode(),path=target,offset=desc['offset'],bytes=len(buf))
 from store import original_verify_placement
 return original_verify_placement(buf,node)
def close(buf):
 address=ctypes.addressof(ctypes.c_char.from_buffer(buf))
 entry=owners.pop(address,None)
 if entry:buf.release();entry[0].close()
 else:buf.close()
