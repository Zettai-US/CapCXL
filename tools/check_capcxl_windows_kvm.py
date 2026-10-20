#!/usr/bin/env python3
"""Boot Linux 6.18-rc5 + LAM and test window-driver VMA lifecycle in guest RAM."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import socket
import subprocess
import time


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('kernel', 'initrd', 'output'):
        p.add_argument('--' + name, type=Path, required=True)
    p.add_argument('--cpus', type=int, choices=[1,2,4,8], default=4)
    p.add_argument('--model-timeout', action='store_true',
                   help='Withhold a modeled management completion and check fail-closed cleanup')
    p.add_argument('--negative-oracle', choices=['full key match', 'expected revoked/read-protection fault',
                   'concurrent revocation faults reader', 'mmap extent', 'mint errno=5'])
    a = p.parse_args(); out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    sockpath = out/'qmp.sock'
    argv = ['qemu-system-x86_64', '-accel', 'kvm', '-cpu', 'host,+lam', '-smp', str(a.cpus), '-m', '512M',
            '-kernel', str(a.kernel.resolve()), '-initrd', str(a.initrd.resolve()),
            '-append', 'console=ttyS0 loglevel=6 panic=-1'+
                       (' capcxl_model_timeout=1' if a.model_timeout else ''), '-nographic', '-no-reboot',
            '-nic', 'none', '-qmp', 'unix:' + str(sockpath) + ',server=on,wait=off', '-S']
    report = dict(argv=argv, host_kernel=os.uname().release,
                  kernel_sha256=hashlib.sha256(a.kernel.read_bytes()).hexdigest(),
                  initrd_sha256=hashlib.sha256(a.initrd.read_bytes()).hexdigest())
    (out/'intent.json').write_text(json.dumps(report, indent=2) + '\n')
    with (out/'console.log').open('w') as log:
        proc = subprocess.Popen(argv, stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 15
            while not sockpath.exists():
                if proc.poll() is not None or time.monotonic() > deadline:
                    raise RuntimeError('QEMU did not create QMP socket')
                time.sleep(.1)
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as qmp:
                qmp.settimeout(10); qmp.connect(str(sockpath))
                stream = qmp.makefile('rwb', buffering=0)
                report['qmp_greeting'] = json.loads(stream.readline())
                def command(name):
                    stream.write(json.dumps(dict(execute=name)).encode() + b'\r\n')
                    while True:
                        reply = json.loads(stream.readline())
                        if 'event' not in reply: return reply
                assert command('qmp_capabilities') == {'return': {}}
                report['kvm'] = command('query-kvm')['return']
                assert report['kvm']['enabled'] and report['kvm']['present']
                assert command('cont') == {'return': {}}
            assert proc.wait(timeout=180) == 0
            log.flush()
            lines = (out/'console.log').read_text().splitlines()
            if a.negative_oracle:
                oracle = 'WINDOW_DRIVER_FAIL ' + a.negative_oracle
                assert oracle in '\n'.join(lines), 'Expected semantic negative-control oracle absent'
                assert not any('"passed":true' in x for x in lines), 'Mutated driver unexpectedly passed'
                report.update(passed=True, negative_control=True, oracle=oracle,
                              native_cxl_hardware=False)
                (out/'result.json').write_text(json.dumps(report, indent=2)+'\n')
                print('KVM_WINDOWS_NEGATIVE_PASS', flush=True)
                return
            results = [json.loads(x.removeprefix('WINDOW_DRIVER_RESULT ')) for x in lines if x.startswith('WINDOW_DRIVER_RESULT ')]
            assert len(results) == 1 and results[0]['passed'], 'Window/LAM driver test failed'
            assert results[0]['model_deferred_reads'] >= 400
            assert results[0]['model_command_timeout'] is a.model_timeout
            assert 'WINDOW_DRIVER_GUEST_EXIT 0' in lines
            report.update(passed=True, test=results[0], native_cxl_hardware=False,
                          scope='Real guest kernel/LAM/driver VMAs; modeled MMIO and guest RAM, no CXL device attached')
            (out/'result.json').write_text(json.dumps(report, indent=2) + '\n')
            print('KVM_WINDOWS_PASS', flush=True)
        except BaseException as e:
            report.update(passed=False, error=str(e))
            (out/'failure.json').write_text(json.dumps(report, indent=2) + '\n')
            raise
        finally:
            if proc.poll() is None:
                proc.terminate()
                try: proc.wait(timeout=10)
                except subprocess.TimeoutExpired: proc.kill(); proc.wait()
            sockpath.unlink(missing_ok=True)


if __name__ == '__main__':
    main()
