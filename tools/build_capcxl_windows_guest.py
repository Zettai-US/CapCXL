#!/usr/bin/env python3
"""Build isolated window-driver modules and a static LAM/VMA test initrd."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--kernel-build', required=True, type=Path)
    p.add_argument('--output', required=True, type=Path)
    p.add_argument('--mutation', choices=['short-key', 'omit-zap', 'stale-fault', 'mmap-bounds', 'skip-command-wait'])
    a = p.parse_args()
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    driver = out/'driver'; driver.mkdir()
    names = ['capcxl_windows.c', 'capcxl_windows_test.c', 'capcxl_windows_uapi.h',
             'capcxl_policy.h', 'test_capcxl_windows.c']
    for name in names:
        shutil.copy2(ROOT/'sw/driver'/name, driver/name)
    mutations = {
        'short-key': ('crypto_memneq(grants[i]->key, u.key, sizeof(u.key))',
                      'crypto_memneq(grants[i]->key, u.key, sizeof(u.key[0]))'),
        'omit-zap': ('if (grants[i]) unmap_mapping_range(grants[i]->file->f_mapping, 0, 0, 1);',
                     'if (grants[i]) barrier();'),
        'stale-fault': ('if (!broken && !g->revoked && offset < g->bytes)',
                        'if (!broken && offset < g->bytes)'),
        'mmap-bounds': ('!length || offset >= g->bytes || length > g->bytes-offset',
                        '!length || offset >= g->bytes'),
        'skip-command-wait': ('status == seq+1,', 'true,')}
    if a.mutation:
        path = driver/'capcxl_windows.c'; s = path.read_text(); old, new = mutations[a.mutation]
        assert s.count(old) == 1
        path.write_text(s.replace(old, new))
    (driver/'Makefile').write_text('obj-m += capcxl_windows.o capcxl_windows_test.o\n')
    kernel = a.kernel_build.resolve()
    commands = [
        ['make', '-C', str(kernel), 'M='+str(driver), '-j4', 'modules'],
        ['cc', '-static', '-O2', '-Wall', '-Wextra', '-Werror', '-o', str(out/'init'),
         str(driver/'test_capcxl_windows.c')]]
    for i, cmd in enumerate(commands):
        with (out/('build-'+str(i)+'.log')).open('w') as log:
            subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, check=True)
    files = [('init', out/'init', 0o100755),
             ('capcxl_windows_test.ko', driver/'capcxl_windows_test.ko', 0o100644)]
    buf = bytearray()
    for i, (name, path, mode) in enumerate(files+[('TRAILER!!!', None, 0)]):
        data = path.read_bytes() if path else b''
        n = name.encode()+b'\0'
        fields = [i+1, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(n), 0]
        buf += b'070701'+b''.join(('%08x' % v).encode() for v in fields)+n
        buf += b'\0'*((-len(buf)) % 4); buf += data; buf += b'\0'*((-len(buf)) % 4)
    initrd = out/'windows-test-initrd.cpio.gz'
    initrd.write_bytes(gzip.compress(bytes(buf), mtime=0))
    release = subprocess.check_output(['make', '-s', '-C', str(kernel), 'kernelrelease'], text=True).strip()
    report = dict(kernel_release=release, commands=commands, mutation=a.mutation,
                  scope='Build only; test module uses guest RAM and modeled MMIO, production module requires ABI 4.',
                  source_sha256={str((ROOT/'sw/driver'/n).relative_to(ROOT)):
                    hashlib.sha256((driver/n).read_bytes()).hexdigest() for n in names},
                  artifact_sha256={str(x.relative_to(out)):hashlib.sha256(x.read_bytes()).hexdigest()
                    for x in [out/'init', initrd, driver/'capcxl_windows.ko', driver/'capcxl_windows_test.ko']})
    (out/'build.json').write_text(json.dumps(report, indent=2)+'\n')
    print(release, initrd)


if __name__ == '__main__':
    main()
