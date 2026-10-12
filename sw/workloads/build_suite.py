#!/usr/bin/env python3
"""Build the prepared suite against an already validated Kaustav allocator."""
import argparse
import shutil
import subprocess
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument('--root', type=Path, required=True)
p.add_argument('--allocator', type=Path, required=True)
p.add_argument('--skip-tigon', action='store_true')
a = p.parse_args()
r = a.root.resolve()
h = Path(__file__).resolve().parent
s = r / 'sources/splash'
pg = s / 'src/libpgas'
alloc = a.allocator.resolve()
objects = [alloc / 'bin' / (name + '.o') for name in ('shm_alloc', 'shm_cap', 'shm_ns')]
assert all(path.is_file() for path in objects)
def run(*args):
    subprocess.run(list(map(str, args)), check=True)
run('cmake', '-S', pg, '-B', r/'build/pgas', '-DPGAS_BUILD_TESTS=OFF',
    '-DPGAS_BUILD_EXAMPLES=OFF', '-DCMAKE_BUILD_TYPE=Release',
    '-DCMAKE_INSTALL_PREFIX='+str(r/'prefix'))
run('cmake', '--build', r/'build/pgas', '-j4')
run('cmake', '--install', r/'build/pgas')
lib = r/'prefix/lib/libpgas.a'
inc = '-I'+str(pg/'include')
run('g++', '-std=c++17', '-O3', '-fopenmp', inc,
    '-I'+str(s/'src/gapbs-cxl-pgas/include'), h/'graph_bench.cpp', lib,
    '-pthread', '-lrt', '-o', r/'graph-bench')
run('gcc', '-std=gnu11', '-O3', inc, '-I'+str(s/'src/memcached-cxl-pgas/include'),
    h/'memcached_bench.c', s/'src/memcached-cxl-pgas/src/memcached_interceptor.c',
    lib, '-pthread', '-lrt', '-o', r/'memcached-bench')
run('gcc', '-std=gnu11', '-O3', inc, h/'pgas_bench.c', lib, '-pthread', '-lrt',
    '-o', r/'pgas-bench')
shutil.copy2(r/'pgas-bench', r/'pgas-bench-update')
tigon = s/'workloads/tigon'
run('g++', '-std=c++14', '-O3', '-I'+str(tigon/'dependencies/cxlalloc'),
    '-I'+str(alloc/'upstream/include'), h/'tigon_allocator_test.cpp',
    h/'tigon_cxlalloc.cpp', *objects, '-pthread', '-o', r/'tigon-allocator-test')
if not a.skip_tigon:
    run('cmake', '-S', tigon, '-B', r/'build/tigon-final',
        '-DCMAKE_POLICY_VERSION_MINIMUM=3.5', '-DCAPCXL_ALLOCATOR_ROOT='+str(alloc))
    run('cmake', '--build', r/'build/tigon-final', '--target', 'bench_ycsb', 'bench_tpcc', '-j4')
for name in ('run_guarded.py', 'run_matrix.py', 'node.conf', 'capcxl_kernel_log.py'):
    if (h/name).exists(): shutil.copy2(h/name, r/name)
