#!/usr/bin/env python3
"""Build the pinned Kaustav allocator with the reviewed DAX mapping patch.

Example: --source build/disagg-shmem-allocator-20261012 --output build/allocator-apps
The source must be the exact pinned checkout plus this patch, with no other
tracked modifications. Tests use a link adapter; upstream assertions stay intact.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
COMMIT = 'ce7f071895f76106c6a88d5cdca42640cd7f9986'


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source', type=Path, required=True)
    ap.add_argument('--output', type=Path, required=True)
    args = ap.parse_args()
    src, out = args.source.resolve(), args.output.resolve()
    patch = ROOT/'sw/allocator/disagg-dax-alignment.patch'
    assert subprocess.check_output(['git','-C',src,'rev-parse','HEAD'], text=True).strip() == COMMIT
    diff = subprocess.check_output(['git','-C',src,'diff','--binary'])
    if not diff:
        subprocess.run(['git','-C',src,'apply',patch], check=True)
        diff = subprocess.check_output(['git','-C',src,'diff','--binary'])
    assert diff == patch.read_bytes(), 'Allocator has unreviewed tracked changes'
    out.mkdir(parents=True, exist_ok=False)
    flags = ['-O3','-g','-Wall','-Wextra','-D_POSIX_C_SOURCE=200809L',
             '-I'+str(src/'include'),'-I'+str(src/'src')]
    commands = []

    def run(argv):
        argv = list(map(str, argv))
        commands.append(argv)
        r = subprocess.run(argv, text=True, capture_output=True)
        with (out/'build.log').open('a') as f:
            f.write(r.stdout+r.stderr)
        if r.returncode:
            raise RuntimeError('Build failed: '+str(argv)+'\n'+r.stderr)

    objects = []
    for stem in ('shm_alloc','shm_ns','shm_cap'):
        obj = out/(stem+'.o')
        run(['cc','-std=c11',*flags,'-c',src/'src'/f'{stem}.c','-o',obj])
        objects.append(obj)
    adapter = out/'test_backend.o'
    run(['cc','-std=c11',*flags,'-Werror','-c',ROOT/'sw/allocator/test_backend.c','-o',adapter])
    wraps = ['-Wl,--wrap=shm_region_open','-Wl,--wrap=shm_unlink']
    tests = sorted((src/'tests').glob('test_*.c'))
    for test in tests:
        run(['cc','-std=c11',*flags,test,*objects,adapter,*wraps,'-pthread','-lrt','-o',out/test.stem])
    run(['c++','-std=c++17',*flags,'-Werror',ROOT/'sw/allocator/test_cpp.cpp',
         *objects,adapter,*wraps,'-pthread','-lrt','-o',out/'test_cpp'])
    run(['cc','-std=c11',*flags,'-Werror',ROOT/'sw/allocator/allocator_bench.c',
         *objects,'-pthread','-lrt','-o',out/'allocator-bench'])
    sources = [*sorted((src/'src').glob('*')), *sorted((src/'include').glob('*')),
               *tests, *sorted((ROOT/'sw/allocator').glob('*'))]
    manifest = dict(upstream='https://github.com/kaustav-goswami/disagg-shmem-allocator',
                    commit=COMMIT, optimization='-O3', cache_mode='coherent single-host; no persistence claim',
                    compilers={cc:subprocess.check_output([cc,'--version'],text=True).splitlines()[0]
                               for cc in ('cc','c++')},
                    commands=commands, source_sha256={str(p):hashlib.sha256(p.read_bytes()).hexdigest()
                                                     for p in sources if p.is_file()},
                    binary_sha256={p.name:hashlib.sha256(p.read_bytes()).hexdigest()
                                   for p in out.iterdir() if p.name.startswith('test_') and p.suffix!='.o'
                                   or p.name=='allocator-bench'})
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print('Built five upstream suites, C++ capability test and allocator workloads:',out)


if __name__ == '__main__':
    main()
