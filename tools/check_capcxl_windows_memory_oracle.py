#!/usr/bin/env python3
"""Verify the sparse memory-test oracle in KVM with memfd backing, no driver/FPGA."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
CASES = {'positive': [], 'ignore-backing': ['-DMODEL_IGNORE_BACKING'],
         'drop-address-bit': ['-DMODEL_DROP_PA_BIT']}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def initrd(binary, output):
    buf = bytearray()
    for i, (name,data,mode) in enumerate([('init',binary.read_bytes(),0o100755),('TRAILER!!!',b'',0)]):
        n = name.encode()+b'\0'
        values = [i+1,mode,0,0,1,0,len(data),0,0,0,0,len(n),0]
        buf += b'070701'+b''.join(('%08x'%v).encode() for v in values)+n
        buf += b'\0'*((-len(buf))%4); buf += data; buf += b'\0'*((-len(buf))%4)
    output.write_bytes(gzip.compress(bytes(buf),mtime=0))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--kernel',type=Path)
    p.add_argument('--build-only',action='store_true')
    p.add_argument('--run-prebuilt',action='store_true')
    a = p.parse_args(); out = a.output.resolve()
    if a.build_only and a.run_prebuilt: p.error('Choose build or run')
    if not a.build_only and not a.kernel: p.error('--kernel required for KVM')
    if not a.run_prebuilt:
        out.mkdir(parents=True,exist_ok=False)
        source = ROOT/'sw/driver/test_capcxl_windows_memory_model.c'
        report = dict(scope='Userspace test-oracle model ONLY: memfd backing, no driver/CXL/FPGA',
            source_sha256={str(x.relative_to(ROOT)):sha(x) for x in [source,
                source.with_name('test_capcxl_windows_memory.c'),source.with_name('capcxl_windows_uapi.h')]},cases={})
        for name, flags in CASES.items():
            binary=out/(name+'-init'); rd=out/(name+'.cpio.gz')
            cmd=['cc','-static','-O2','-Wall','-Wextra','-Werror',*flags,'-o',str(binary),str(source)]
            subprocess.run(cmd,check=True)
            initrd(binary,rd)
            report['cases'][name]=dict(compile=cmd,initrd_sha256=sha(rd))
        (out/'build.json').write_text(json.dumps(report,indent=2)+'\n')
    if a.build_only: return
    build=json.loads((out/'build.json').read_text())
    results={}
    for name in CASES:
        rd=out/(name+'.cpio.gz')
        assert sha(rd)==build['cases'][name]['initrd_sha256']
        cmd=['qemu-system-x86_64','-accel','kvm','-cpu','host,+lam','-smp','2','-m','512M',
            '-kernel',str(a.kernel.resolve()),'-initrd',str(rd),'-append','console=ttyS0 loglevel=4 panic=-1',
            '-nographic','-no-reboot','-nic','none']
        with (out/(name+'.log')).open('x') as log:
            code=subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,timeout=60).returncode
        text=(out/(name+'.log')).read_text()
        passed=code==0 and 'WINDOW_MEMORY_ORACLE_MODEL_ONLY' in text
        if name=='positive':
            passed &= 'WINDOW_MEMORY_ORACLE_MODEL_PASS' in text and 'WINDOW_MEMORY_PASS windows=16' in text
        else:
            passed &= ('WINDOW_MEMORY_DATA ' in text and 'WINDOW_MEMORY_FAIL data/alias mismatch' in text and
                       'WINDOW_MEMORY_ORACLE_MODEL_PASS' not in text)
        results[name]=dict(passed=passed,negative_control=name!='positive',argv=cmd,exit_code=code,
                          evidence=[x for x in text.splitlines() if x.startswith('WINDOW_MEMORY')])
    report=dict(passed=all(x['passed'] for x in results.values()),cases=results,
                kernel_sha256=sha(a.kernel),hardware_evidence=False,driver_evidence=False,scope=build['scope'])
    (out/'result.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))
    if not report['passed']: raise SystemExit(1)


if __name__=='__main__':
    main()
