#!/usr/bin/env python3
"""Build an isolated, source-pinned CapCXL/CXL stack for Ubuntu 7.0.0-38.

Run on the target host. Does not load or install modules or modify the kernel
source archive, distro headers, system module directory, or FPGA.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE_SHA256 = '1610ed026817da29c6be30c2d9c639287ea472d5b805a1f23e2d576be6be6222'
KERNEL = '7.0.0-38-generic'


def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source-tar', type=Path, default=Path('/usr/src/linux-source-7.0.0.tar.bz2'))
    ap.add_argument('--headers', type=Path, default=Path('/lib/modules')/KERNEL/'build')
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--jobs', type=int, default=8)
    a = ap.parse_args()
    if digest(a.source_tar) != SOURCE_SHA256:
        raise RuntimeError('Requires the exact Ubuntu linux-source-7.0.0 7.0.0-38.38 archive')
    headers = a.headers.resolve()
    if (headers/'include/config/kernel.release').read_text().strip() != KERNEL:
        raise RuntimeError('Kernel headers do not match the supported release')
    if not 1 <= a.jobs <= 32:
        raise ValueError('jobs must be 1..32')
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    cxl, driver = out/'cxl', out/'driver'
    prefix = 'linux-source-7.0.0/drivers/cxl/'
    with tarfile.open(a.source_tar, 'r:bz2') as archive:
        for member in archive:
            if not member.name.startswith(prefix) or not member.isfile():
                continue
            relative = Path(member.name[len(prefix):])
            if relative.is_absolute() or '..' in relative.parts:
                raise ValueError('Unsafe archive member')
            target = cxl/relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.extractfile(member) as src, target.open('wb') as dst:
                shutil.copyfileobj(src, dst)
    commands = []

    def run(label, argv, cwd=None):
        argv = list(map(str, argv))
        commands.append(dict(label=label,argv=argv,cwd=str(cwd) if cwd else None))
        (out/'commands.json').write_text(json.dumps(commands,indent=2)+'\n')
        with (out/(label+'.log')).open('w') as log:
            r = subprocess.run(argv, cwd=cwd, stdout=log, stderr=subprocess.STDOUT)
        if r.returncode:
            raise RuntimeError(f'{label} failed; see {out/(label+".log")}')
        print(label, 'PASS', flush=True)

    patch = ROOT/'sw/driver/cxl-7.0-capcxl-topology.patch'
    run('patch', ['patch','--fuzz=0','-p1','--input',patch], cwd=cxl)
    driver.mkdir()
    for src in (ROOT/'sw/driver').iterdir():
        if src.name == 'Makefile' or src.suffix in ('.c','.h','.patch'):
            shutil.copy2(src, driver/src.name)
    sources = {str(f.relative_to(out)):digest(f) for d in (cxl,driver)
               for f in d.rglob('*') if f.is_file()}
    (out/'source-sha256.json').write_text(json.dumps(sources,indent=2)+'\n')
    run('cxl-build', ['make','-C',headers,'M='+str(cxl),'KCFLAGS=-I'+str(cxl),
                     'CC=x86_64-linux-gnu-gcc',f'-j{a.jobs}','modules'])
    run('driver-build',['make','-C',driver,'KDIR='+str(headers),'CXL_SRC='+str(cxl),
                        'CC=x86_64-linux-gnu-gcc'])
    for src in ('capcxl_memory_ctl','capcxl_memory_test','capcxl_memory_bench','test_capcxl_policy'):
        run('build-'+src,['cc','-O2','-Wall','-Wextra','-Werror','-pthread',
                         driver/(src+'.c'),'-o',driver/src.replace('_','-')])
    run('policy-test',[driver/'test-capcxl-policy'])
    def symbols(path):
        return {r.split()[1]:r.split()[0] for r in path.read_text().splitlines()}
    stock, custom = symbols(headers/'Module.symvers'), symbols(cxl/'Module.symvers')
    mismatches = {k:[v,stock.get(k)] for k,v in custom.items() if stock.get(k) != v}
    if mismatches:
        raise RuntimeError('CXL exported symbol CRC mismatch: '+str(mismatches))
    modules = {}
    for f in [*cxl.rglob('*.ko'),driver/'capcxl_memory.ko']:
        vermagic = subprocess.check_output(['modinfo','-F','vermagic',f],text=True).strip()
        if vermagic.split()[0] != KERNEL:
            raise RuntimeError('Module vermagic mismatch: '+str(f))
        modules[str(f.relative_to(out))] = dict(sha256=digest(f),vermagic=vermagic,
            srcversion=subprocess.check_output(['modinfo','-F','srcversion',f],text=True).strip())
    for name in ('activate_capcxl_kernel7.py','accept_capcxl_kernel7.py',
                 'capcxl_kernel_log.py','capcxl_hardware_profile.py','run_capcxl_allocator.py',
                 'summarize_capcxl_memory_bench.py'):
        shutil.copy2(ROOT/'tools'/name, out/name)
    for name in ('run_guarded.py','run_matrix.py'):
        shutil.copy2(ROOT/'sw/workloads'/name, out/name)
    report = dict(passed=True,kernel=KERNEL,source_package='linux-source-7.0.0 7.0.0-38.38',
                  source_archive_sha256=SOURCE_SHA256,patch_sha256=digest(patch),
                  header_symvers_sha256=digest(headers/'Module.symvers'),
                  cxl_exported_symbols=len(custom),symbol_crc_mismatches=mismatches,
                  modules=modules,hardware_modified=False,system_modules_installed=False)
    (out/'build.json').write_text(json.dumps(report,indent=2)+'\n')
    print('CAPCXL_KERNEL7_BUILD_PASS',out,flush=True)


if __name__ == '__main__':
    main()
