#!/usr/bin/env python3
"""Copy pinned prepared sources; isolate benchmark-only adapters and build."""
import argparse,hashlib,json,shutil,subprocess
from pathlib import Path
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def patch(path,old,new):
 s=path.read_text();assert s.count(old)==1,(path,old);path.write_text(s.replace(old,new))
commands=[]
def run(*args):
 commands.append(list(map(str,args)))
 subprocess.run(commands[-1],check=True)
p=argparse.ArgumentParser();p.add_argument('--prepared',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--compile-only',action='store_true');a=p.parse_args();out=a.output.resolve()
if not a.compile_only:
 out.mkdir(parents=True,exist_ok=False)
 manifest=json.loads((a.prepared/'prepared-manifest.json').read_text())['prepared_sha256']
 selected=['splash/src/libpgas','splash/src/gapbs-cxl-pgas/include','splash/src/memcached-cxl-pgas','damer/workloads/agent_sharing']
 for prefix in selected:
  for name,digest in manifest.items():
   if name.startswith('sources/'+prefix+'/'):
    src=a.prepared/name;assert sha(src)==digest,name
    dest=out/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dest)
 shutil.copytree(ROOT/'sw/workloads/tigon',out/'sources/tigon')
 shutil.copytree(HERE,out/'harness',ignore=shutil.ignore_patterns('__pycache__'))
 from graph_optimization import patch_graph
 patch_graph(out/'sources/splash/src/gapbs-cxl-pgas/include/pgas_graph.h')
 (out/'runtime').mkdir()
 for n in ['capcxl_shared_malloc.c','capcxl_shared_malloc.h','capcxl_shared_record.h']:shutil.copy2(ROOT/'sw/runtime'/n,out/'runtime'/n)
 (out/'driver').mkdir();shutil.copy2(ROOT/'sw/driver/capcxl_pid_windows_uapi.h',out/'driver/capcxl_pid_windows_uapi.h')
 s=out/'sources/splash/src/libpgas/src/pgas.c'
 # No network peers exist in this single-node, process-sharing fixture.
 # Avoid forking a process with live listener threads/mutex owners.
 patch(s,'if (comm_init(ctx, ctx->nodes[ctx->local_node_id].port) != 0)', 'if (ctx->num_nodes != 1)')
 patch(s,'if (comm_connect_peers(ctx) != 0)', 'if (ctx->num_nodes != 1)')
 s=out/'sources/splash/src/memcached-cxl-pgas/src/memcached_interceptor.c'
 # INCR may grow from 9 to 10 after metadata shrinks the visible length.
 # Reserve uint64 decimal scratch space; enforce the original PGAS allocation
 # footprint on both writes. The benchmark seeds 20-byte numeric values.
 text=s.read_text();start=text.index('int mc_item_incr_decr(');end=text.index('\nint ',start+5)
 segment=text[start:end];old='char* data_buf = malloc(meta.key_len + meta.value_len);'
 assert segment.count(old)==1
 segment=segment.replace(old,'char* data_buf = malloc(meta.key_len + (meta.value_len > 20 ? meta.value_len : 20));')
 old='pgas_put(interceptor->pgas_ctx, meta.data_ptr, data_buf, meta.key_len + new_len);\n            pgas_put(interceptor->pgas_ctx, entry->meta_ptr, &meta, sizeof(meta));'
 assert segment.count(old)==1
 segment=segment.replace(old,'if (pgas_put(interceptor->pgas_ctx, meta.data_ptr, data_buf, meta.key_len + new_len) ||\n                pgas_put(interceptor->pgas_ctx, entry->meta_ptr, &meta, sizeof(meta))) { free(data_buf); return -1; }')
 s.write_text(text[:start]+segment+text[end:])
 s=out/'sources/tigon/common/CCHashTable.h'
 patch(s,'#include "stdint.h"','#include "stdint.h"\n#include "arena.h"')
 patch(s,'pthread_spin_init(&latch, PTHREAD_PROCESS_SHARED);','latch = bs_new_lock();')
 text=s.read_text();assert text.count('pthread_spin_lock(&latch);')==3 and text.count('pthread_spin_unlock(&latch);')==3
 s.write_text(text.replace('pthread_spin_lock(&latch);','bs_lock(latch);').replace('pthread_spin_unlock(&latch);','bs_unlock(latch);').replace('pthread_spinlock_t latch;','unsigned latch;'))
 arvm=out/'sources/damer/workloads/agent_sharing'
 shutil.copy2(HERE/'arvm_arena.py',arvm/'arvm_arena.py');shutil.copy2(HERE/'arvm.py',arvm/'lam_bench.py')
 # Pinned lock checkout copied without .git by the old prepared manifest.
 lock=a.prepared/'sources/damer/workloads/agent_sharing/third_party/mutex_benchmark'
 if not (arvm/'third_party/mutex_benchmark/.git').exists():
  shutil.copytree(lock,arvm/'third_party/mutex_benchmark',dirs_exist_ok=True)
 (out/'upstream-prepared-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
h=out/'harness';binary=out/'bin';binary.mkdir(exist_ok=True);pg=out/'sources/splash/src/libpgas';arvm=out/'sources/damer/workloads/agent_sharing';tigon=out/'sources/tigon'
run('cc','-std=c11','-O2','-g','-fPIC','-shared','-Wall','-Wextra','-Werror',out/'runtime/capcxl_shared_malloc.c','-pthread','-o',binary/'libcapcxl_shared_malloc.so')
run('cc','-std=c11','-O2','-g','-fPIC','-shared','-Wall','-Wextra','-Wno-misleading-indentation','-I'+str(out/'runtime'),h/'arena.c','-L'+str(binary),'-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-pthread','-ldl','-o',binary/'liblam_arena.so')
run('/usr/bin/cmake','-S',pg,'-B',out/'build/pgas','-DPGAS_BUILD_TESTS=OFF','-DPGAS_BUILD_EXAMPLES=OFF','-DPGAS_BUILD_SHARED=OFF','-DCMAKE_BUILD_TYPE=Release')
run('/usr/bin/cmake','--build',out/'build/pgas','--target','pgas_static','-j4')
inc=['-I'+str(h),'-I'+str(pg/'include')];link=[out/'build/pgas/libpgas.a','-L'+str(binary),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-pthread','-lrt']
wrap=['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']]
run('cc','-O2','-g','-c',*inc,h/'pgas_adapter.c','-o',binary/'pgas_adapter.o')
for n in ['pgas','memcached']:
 extra=[] if n=='pgas' else ['-I'+str(out/'sources/splash/src/memcached-cxl-pgas/include'),out/'sources/splash/src/memcached-cxl-pgas/src/memcached_interceptor.c']
 run('cc','-std=gnu11','-O2','-g',*inc,h/(n+'.c'),*extra,binary/'pgas_adapter.o',*wrap,*link,'-o',binary/n)
run('g++','-std=c++17','-O2','-g','-fopenmp',*inc,'-I'+str(out/'sources/splash/src/gapbs-cxl-pgas/include'),h/'graph.cpp',binary/'pgas_adapter.o',*wrap,*link,'-o',binary/'gapbs')
run('g++','-std=c++17','-O2','-g','-I'+str(h),'-I'+str(tigon),'-I'+str(tigon/'dependencies/cxlalloc'),h/'tigon.cpp','-L'+str(binary),'-llam_arena','-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN','-lglog','-lgflags','-pthread','-o',binary/'tigon')
run('python3',arvm/'build_cxl_lock.py')
files={str(p.relative_to(out)):sha(p) for d in ['harness','sources','runtime','driver'] for p in (out/d).rglob('*') if p.is_file() and '.git' not in p.parts and '__pycache__' not in p.parts and 'build' not in p.relative_to(out/d).parts}
(out/'source-sha256.json').write_text(json.dumps(files,indent=2)+'\n')
artifacts=[p for p in binary.iterdir() if p.is_file()]
artifacts += [arvm/'build/libdamer_cxl_lock.so',arvm/'build/provenance.json']
(out/'binary-sha256.json').write_text(json.dumps({str(p.relative_to(out)):sha(p) for p in artifacts},indent=2)+'\n')
(out/'build-commands.json').write_text(json.dumps(commands,indent=2)+'\n')
print('LAM_WORKLOAD_BUILD_PASS')
