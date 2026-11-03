#!/usr/bin/env python3
"""Build protection-on and truly unchecked DAX workload paths from a frozen suite.

The raw PGAS build removes the injected capability table and access-check calls.
Application algorithms, locks, copy optimizations and correctness oracles remain.
No hardware is accessed. File-backed tests use a distinct, opt-in test library.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]

RAW_HEADER = '''/* Laboratory unprotected control: no capability metadata. */
#ifndef CAPCXL_PGAS_CAPABILITY_H
#define CAPCXL_PGAS_CAPABILITY_H
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
static inline void suite_cap_init(void) {
 const char *m=getenv("CAPCXL_APP_CHECK");if(!m||strcmp(m,"0"))abort();
}
static inline uint32_t suite_cap_issue(uint64_t b,uint64_t n){(void)b;(void)n;return 0;}
static inline int suite_cap_check(uint32_t i,uint64_t o,size_t n,unsigned p){
 (void)i;(void)o;(void)n;(void)p;return 1;
}
static inline void suite_cap_revoke(uint32_t i){(void)i;}
static inline void suite_cap_restrict(uint32_t i,unsigned p){(void)i;(void)p;}
static inline void suite_cap_mode(int on){if(on)abort();}
static inline uint64_t suite_cap_calls(void){return 0;}
#endif
'''

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--parent-suite', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args(); parent = a.parent_suite.resolve(); out = a.output.resolve()
    for manifest in ['source-sha256.json', 'binary-sha256.json']:
        for name, digest in json.loads((parent/manifest).read_text()).items():
            assert sha(parent/name) == digest, name
    shutil.copytree(parent, out, ignore=shutil.ignore_patterns('__pycache__'))
    for name in ['source-sha256.json', 'binary-sha256.json']:
        shutil.copy2(parent/name, out/('parent-'+name))
    h = out/'harness'; b = out/'bin'; pg = out/'sources/splash/src/libpgas'
    for name in ['arena.c', 'graph.cpp']:
        shutil.copy2(ROOT/'sw/workloads/lam_shared'/name, h/name)
    commands = []
    def run(args):
        commands.append(list(map(str, args)))
        subprocess.run(commands[-1], check=True)
    # Keep source and binary identities separate from the synthetic file fixture.
    for name, flags in [('bin', []), ('fixture-bin', ['-DCAPCXL_DAX_FILE_FIXTURE']),
                        ('raw-bin',['-DCAPCXL_RAW_ARENA']),
                        ('fixture-raw-bin',['-DCAPCXL_RAW_ARENA','-DCAPCXL_DAX_FILE_FIXTURE'])]:
        dest = out/name; dest.mkdir(exist_ok=True)
        runtime_link=[] if 'raw' in name else ['-L'+str(b),'-lcapcxl_shared_malloc','-Wl,-rpath,$ORIGIN/../bin']
        run(['cc','-std=c11','-O2','-g','-fPIC','-shared','-Wall','-Wextra',
             '-Werror','-Wno-misleading-indentation',*flags,'-I'+str(out/'runtime'),
             h/'arena.c',h/'copy.c',*runtime_link,'-pthread','-ldl','-o',dest/'liblam_arena.so'])
        if 'raw' in name:
            symbols=subprocess.check_output(['nm','-D',str(dest/'liblam_arena.so')],text=True)
            require_no_runtime='capcxl_shared_' not in symbols
            assert require_no_runtime, 'Raw arena still depends on CapCXL runtime'
    raw = out/'raw-pgas'; shutil.copytree(pg, raw)
    (raw/'include/pgas/pgas_capability.h').write_text(RAW_HEADER)
    cm = raw/'CMakeLists.txt'; s = cm.read_text()
    assert s.count('    src/pgas_capability.c\n') == 1
    cm.write_text(s.replace('    src/pgas_capability.c\n', ''))
    # This source must not accidentally re-enter a later build.
    (raw/'src/pgas_capability.c').unlink()
    raw_graph = (h/'graph.cpp').read_text()
    start = raw_graph.index(' // Verify full footprint, overflow, permission')
    end = raw_graph.index(' std::vector<std::vector<int64_t>> adj(n);', start)
    raw_graph = raw_graph[:start] + ''' // Permission denials belong to the protected control's preflight.
 require(!getenv("CAPCXL_GRAPH_NEGATIVE"));
 // Match the protected preflight's allocation/free placement and warm-up.
 auto p=pgas_alloc(&ctx,64,PGAS_AFFINITY_LOCAL);uint64_t value=73,copy=0;
 require(!pgas_put(&ctx,p,&value,8));require(!pgas_get(&ctx,&copy,p,8)&&copy==value);
 pgas_free(&ctx,p);
''' + raw_graph[end:]
    assert raw_graph.count('mode.c_str(),capcxl_shared_record_bytes(),')==1
    raw_graph=raw_graph.replace('mode.c_str(),capcxl_shared_record_bytes(),','mode.c_str(),0UL,')
    (h/'graph-raw.cpp').write_text(raw_graph)
    for label, source, graph in [('protected',pg,h/'graph.cpp'),('raw',raw,h/'graph-raw.cpp')]:
        build = out/'comparison-build'/label
        run(['/usr/bin/cmake','-S',source,'-B',build,'-DPGAS_BUILD_TESTS=OFF',
             '-DPGAS_BUILD_EXAMPLES=OFF','-DPGAS_BUILD_SHARED=OFF',
             '-DCMAKE_BUILD_TYPE=Release','-DCMAKE_C_FLAGS=-I'+str(h)])
        run(['/usr/bin/cmake','--build',build,'--target','pgas_static','-j4'])
        dest = b if label == 'protected' else out/'raw-bin'; dest.mkdir(exist_ok=True)
        inc = ['-I'+str(h),'-I'+str(source/'include')]
        runtime_link=['-lcapcxl_shared_malloc'] if label=='protected' else []
        link = [out/'bin/pgas_adapter.o',*['-Wl,--wrap='+n for n in
                ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']],build/'libpgas.a',
                '-L'+str(dest),'-llam_arena',*runtime_link,
                '-Wl,-rpath,$ORIGIN','-pthread','-lrt']
        for name in ['pgas','memcached']:
            mc = out/'sources/splash/src/memcached-cxl-pgas'
            extra = [] if name == 'pgas' else ['-I'+str(mc/'include'),mc/'src/memcached_interceptor.c']
            run(['cc','-std=gnu11','-O2','-g',*inc,h/(name+'.c'),*extra,*link,'-o',dest/name])
        run(['g++','-std=c++17','-O2','-g','-fopenmp',*inc,
             '-I'+str(out/'sources/splash/src/gapbs-cxl-pgas/include'),graph,
             *link,'-o',dest/'gapbs'])
        if label == 'raw':
            for name in ['pgas','memcached','gapbs']:
                symbols = subprocess.check_output(['nm',str(dest/name)],text=True)
                assert 'suite_cap_' not in symbols, name+' retains permission instrumentation'
    t = out/'sources/tigon'
    for directory in ['bin','raw-bin']:
        dest=out/directory
        run(['g++','-std=c++17','-O2','-g','-I'+str(h),'-I'+str(t),
             '-I'+str(t/'dependencies/cxlalloc'),h/'tigon.cpp','-L'+str(dest),
             '-llam_arena',*(['-lcapcxl_shared_malloc'] if directory=='bin' else []),
             '-Wl,-rpath,$ORIGIN','-lglog','-lgflags','-pthread','-o',dest/'tigon'])
    for f in (out/'raw-bin').iterdir():
        if f.is_file():
            dynamic=subprocess.check_output(['readelf','-d',str(f)],text=True)
            assert 'libcapcxl_shared_malloc' not in dynamic, str(f)
    (out/'reproduction').mkdir(exist_ok=True)
    shutil.copy2(__file__, out/'reproduction/build_capcxl_dax_comparison.py')
    sources = {str(f.relative_to(out)):sha(f) for directory in
               ['harness','sources','runtime','driver','raw-pgas','reproduction']
               for f in (out/directory).rglob('*') if f.is_file() and
               not ({'.git','__pycache__','build'} & set(f.relative_to(out/directory).parts))}
    binaries = {str(f.relative_to(out)):sha(f) for directory in ['bin','raw-bin','fixture-bin','fixture-raw-bin']
                for f in (out/directory).iterdir() if f.is_file()}
    for n in ['sources/damer/workloads/agent_sharing/build/libdamer_cxl_lock.so',
              'sources/damer/workloads/agent_sharing/build/provenance.json']:
        binaries[n] = sha(out/n)
    for name, data in [('source-sha256.json',sources),('binary-sha256.json',binaries),
                       ('comparison-build.json',dict(commands=commands,parent_suite=str(parent),
                        parent_source_manifest_sha256=sha(parent/'source-sha256.json'),
                        parent_binary_manifest_sha256=sha(parent/'binary-sha256.json'),
                        hardware_executed=False,unprotected_pgas_check_symbols=0,
                        unprotected_malloc_interposer=False,
                        baseline_cache_type='WB',protected_cache_type='UC',
                        total_overhead_includes_cache_attribute_difference=True))]:
        (out/name).write_text(json.dumps(data,indent=2)+'\n')
    print('DAX_COMPARISON_BUILD_PASS',flush=True)

if __name__ == '__main__':
    main()
