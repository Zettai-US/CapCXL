"""LAM-tagged shared payload views; DRAM control records and upstream locks."""
import ctypes, os
from pathlib import Path
lib=ctypes.CDLL(os.environ['CAPCXL_BENCH_LIBRARY'])
for name in ['bs_base','bs_alloc','bs_control_alloc']:
 getattr(lib,name).restype=ctypes.c_void_p
lib.bs_open.argtypes=[ctypes.c_size_t]
lib.bs_alloc.argtypes=lib.bs_control_alloc.argtypes=[ctypes.c_size_t,ctypes.c_size_t]
lib.bs_parent.argtypes=[ctypes.c_int,ctypes.c_uint]
lib.bs_record.argtypes=[ctypes.c_uint64,ctypes.c_uint64,ctypes.c_uint64]
lib.bs_finish.argtypes=[ctypes.c_char_p,ctypes.c_char_p]
records={}
def mode(): return os.environ['CAPCXL_BENCH_BACKEND']
def hardware(node): return dict(backend=mode(),lam_local_handle=os.environ['CAPCXL_BENCH_LAM']=='on',payload='granted arena',control='DRAM',verified_cxl_node=False)
def map_file(fd,length):
 path=os.readlink(f'/proc/self/fd/{fd}')
 if path not in records:
  assert lib.bs_role()==0, 'all objects must be prepared before sharing'
  control=Path(path).parent.name in ('.records','.locks')
  address=lib.bs_control_alloc(length,4096) if control else lib.bs_alloc(length,4096)
  records[path]=(length,control,address if control else address-lib.bs_base())
 size,control,offset=records[path];assert size==length
 address=offset if control else lib.bs_base()+offset
 return memoryview((ctypes.c_ubyte*length).from_address(address)).cast('B')
def bind(buf,node): assert isinstance(buf,memoryview)
def placement(buf,node):
 address=ctypes.addressof(ctypes.c_char.from_buffer(buf))
 for length,control,offset in records.values():
  if address==(offset if control else lib.bs_base()+offset) and len(buf)==length:
   return dict(backend='DRAM-control' if control else mode(),bytes=length,tagged=bool(address&(63<<57)))
 raise RuntimeError('unregistered mapping')
def close(buf): buf.release()
