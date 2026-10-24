"""Strict patches for pinned native fixtures; authorization/locking stays intact."""
from pathlib import Path

def patch_suite(root):
 root=Path(root)
 def patch(path,old,new,count=1):
  path=root/path;s=path.read_text();assert s.count(old)==count,(str(path),old,s.count(old));path.write_text(s.replace(old,new))
 pg='sources/splash/src/libpgas/src/pgas.c'
 patch(pg,'#include <string.h>','#include <string.h>\n#include "copy.h"')
 patch(pg,'memcpy(dest, local_ptr, size);','bs_copy_read(dest, local_ptr, size);')
 patch(pg,'memcpy(local_ptr, src, size);','bs_copy_write(local_ptr, src, size);')
 t='sources/tigon/protocol/TwoPL/TwoPLHelper.h'
 patch(t,'#pragma once','#pragma once\n#include "copy.h"')
 patch(t,'std::memcpy(dest, src, size);','bs_copy_read(dest, src, size);',3)
 patch(t,'std::memcpy(data_ptr, value, value_size);','bs_copy_write(data_ptr, value, value_size);')
 for family,file in [('libpgas','pgas.c'),('memcached-pgas','memcached.c'),('tigon','tigon.cpp')]:
  p='harness/'+file
  patch(p,'#include "arena.h"','#include "arena.h"\n#include "copy.h"')
  patch(p,'bs_barrier();uint64_t start=bs_now();','bs_copy_profile("'+family+'");bs_barrier();bs_copy_reset();uint64_t start=bs_now();')
  patch(p,'bs_record(ops,bs_now()-start,sum);',f'bs_record(ops,bs_now()-start,sum);bs_copy_report("{family}",'+('directory.size()*sizeof(uint64_t),prepared-start' if family=='tigon' else '0,0')+');')
 p='harness/tigon.cpp'
 patch(p,'bs_barrier();bs_copy_reset();uint64_t start=bs_now();', '''bs_barrier();bs_copy_reset();uint64_t start=bs_now();
 // Only the fixture's immutable key->row mapping is cached; mutable values
 // continue through the original TwoPL locks. Fill is inside the interval.
 std::vector<uint64_t> directory;
 if(bs_opt_mode()==2){directory.resize(keys);for(unsigned k=0;k<keys;k++){
  void *row=table->search(k);bs_require(row!=nullptr,"directory key");
  directory[k]=(uintptr_t)row-(uintptr_t)bs_base();
  bs_require(directory[k]<=bs_bytes()-sizeof(Value),"directory bounds");
 }}
 uint64_t prepared=bs_now();''')
 patch(p,'void *row=table->search(k);bs_require(row!=nullptr,"Tigon index lookup");','void *row=directory.empty()?table->search(k):(char*)bs_base()+directory[k];bs_require(row!=nullptr,"Tigon index lookup");')
 patch(p,'for(unsigned k=0;k<keys;k++){auto *v=(Value*)table->search(k);', '''if(readpct==100){uint64_t expected=0;seed=9917+role;for(unsigned i=0;i<ops;i++)expected+=rng(seed)%keys;bs_require(sum==expected,"read-only trace checksum");}
 for(unsigned k=0;k<keys;k++){auto *v=(Value*)table->search(k);''')
 # Check denied transfers in BOTH arms before consuming metadata/payload.
 # GET-only reuse then removes one local allocation/copy without caching data.
 mc='sources/splash/src/memcached-cxl-pgas/src/memcached_interceptor.c'
 patch(mc,'#include <string.h>','#include <string.h>\n#include "copy.h"')
 path=root/mc;text=path.read_text()
 for func in ['mc_item_fetch','mc_item_incr_decr']:
  start=text.index('int '+func+'(');end=text.index('\nint ',start+5);part=text[start:end]
  lines=part.splitlines()
  for i,line in enumerate(lines):
   if line.strip().startswith('pgas_get('):
    expression=line.strip().removesuffix(';')
    lines[i]=line[:len(line)-len(line.lstrip())]+'if ('+expression+') '+('{ free(data_buf); return -1; }' if 'data_buf,' in expression else 'return -1;')
  text=text[:start]+'\n'.join(lines)+'\n'+text[end:]
 path.write_text(text)
 patch(mc,'                resp->value = malloc(meta.value_len);\n                if (!resp->value) {\n                    free(data_buf);\n                    return -1;\n                }\n\n                memcpy(resp->value, data_buf + key_len, meta.value_len);', '                if(bs_opt_mode()==2) {\n                    memmove(data_buf,data_buf+key_len,meta.value_len);\n                    resp->value=data_buf;bs_response_reused();\n                } else {\n                    resp->value = malloc(meta.value_len);\n                    if (!resp->value) { free(data_buf); return -1; }\n                    memcpy(resp->value, data_buf + key_len, meta.value_len);\n                }')
 patch(mc,'                free(data_buf);\n                interceptor->cxl_reads++;','                if(bs_opt_mode()!=2)free(data_buf);\n                interceptor->cxl_reads++;')
 p='sources/damer/workloads/agent_sharing/store.py'
 patch(p,'digest = hashlib.sha256(data_view).hexdigest()', '''# A per-operation snapshot is taken under the original exclusive lock.
                # DSec pin and full-capacity checksum are still required.
                if arena.opt_mode()==2:data_view=arena.read_bytes(data_view)
                digest = hashlib.sha256(data_view).hexdigest()''')
 patch(p,'bytes(data_view[:min(meta["size"],return_limit)])','arena.read_bytes(data_view[:min(meta["size"],return_limit)])')
 patch(p,'bytes(data_view[:meta["size"]])','arena.read_bytes(data_view[:meta["size"]])')
 patch(p,'(bytes(buf[:meta["size"]]) if op == "append" else b"")','(arena.read_bytes(data_view[:meta["size"]]) if op == "append" else b"")')
 patch(p,'sha256=hashlib.sha256(buf).hexdigest(), producer=self.agent,','sha256=hashlib.sha256(arena.read_bytes(buf) if arena.opt_mode()==2 else buf).hexdigest(), producer=self.agent,')
 p='harness/arvm.py'
 patch(p,'s.access(\'corpus\');lib.bs_barrier();start=time.monotonic_ns();checksum=0',"s.access('corpus');lib.bs_barrier();lib.bs_copy_reset();start=time.monotonic_ns();checksum=0")
 patch(p,'lib.bs_record(a.steps,time.monotonic_ns()-start,checksum);lib.bs_barrier()',"lib.bs_record(a.steps,time.monotonic_ns()-start,checksum);lib.bs_copy_report(b'arvm',(3 if arena.opt_mode()==2 else 2)*a.capacity if arena.opt_mode() else 0,0);lib.bs_barrier()")
 p=root/'harness/arvm_arena.py';p.write_text(p.read_text()+'''
# A temporary local copy, never a persistent authority or payload cache.
lib.bs_opt_mode.restype=ctypes.c_int
lib.bs_copy_read.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_size_t]
lib.bs_copy_report.argtypes=[ctypes.c_char_p,ctypes.c_size_t,ctypes.c_ulonglong]
def opt_mode():return lib.bs_opt_mode()
def read_bytes(buf):
 if isinstance(buf,bytes) or not opt_mode():return bytes(buf)
 result=bytearray(len(buf))
 if len(buf):
  lib.bs_copy_read(ctypes.addressof(ctypes.c_char.from_buffer(result)),ctypes.addressof(ctypes.c_char.from_buffer(buf)),len(buf))
 return bytes(result)
''')
