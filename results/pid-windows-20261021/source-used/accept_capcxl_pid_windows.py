#!/usr/bin/env python3
"""Repeat the two-process test on an already activated PID-window device."""
import argparse
import fcntl
import hashlib
import json
from pathlib import Path
import re
import subprocess
import time
from capcxl_kernel_log import kernel_log_delta


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def read(path):
    return Path(path).read_text().strip()


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--activation', type=Path, required=True)
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--repeats', type=int, default=3)
    a = ap.parse_args()
    require(1 <= a.repeats <= 20, 'Invalid repeats')
    original = json.loads((a.activation/'result.json').read_text())
    require(original['passed'] and original['native_cxl_hardware'], 'Successful native activation required')
    boot = read('/proc/sys/kernel/random/boot_id')
    require(boot == original['boot_id'], 'Different boot; redo image/driver acceptance')
    lock = open('/run/lock/capcxl-0000:3b:00.0.lock', 'a')
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    modules = json.loads((a.activation/'modules.json').read_text())
    for name, record in modules.items():
        require(sha(record['path']) == record['sha256'] and
                read(Path('/sys/module', name, 'srcversion')) == record['srcversion'], 'Module mismatch: '+name)
    require(not any(Path('/sys/module', n).exists() for n in
        ['capcxl_pid_windows_test', 'capcxl_windows', 'capcxl_windows_test', 'kmem']), 'Conflicting or modeled module')
    driver = Path(modules['capcxl_pid_windows']['path']).parent
    binary = driver/'test-capcxl-pid-windows'
    expected = json.loads((a.activation/'executables.json').read_text())['test-capcxl-pid-windows']
    require(sha(binary) == expected, 'Test executable changed')
    pf = Path('/sys/bus/pci/devices/0000:3b:00.0')

    def state():
        require((pf/'driver').resolve().name == 'capcxl_memory', 'Wrong PCI driver')
        require(read('/sys/bus/dax/drivers_autoprobe') == '0' and
            all(not (p/'driver').exists() for p in Path('/sys/bus/dax/devices').glob('*')), 'Raw DAX enabled')
        ceu = json.loads(read(pf/'ceu_check'))
        require(ceu == original['ceu'] and ceu['state'] == 'ready', 'CEU policy changed')
        require(read('/proc/sys/kernel/random/boot_id') == boot, 'Boot changed')
        return ceu

    def aer():
        return {str(p): read(p) for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}

    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    def save(name, obj):
        (out/name).write_text(json.dumps(obj, indent=2)+'\n')
    state(); before_aer = aer()
    before_log = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
    save('aer-before.json', before_aer); (out/'dmesg-before.log').write_text(before_log)
    save('intent.json', dict(boot_id=boot, activation=str(a.activation), repeats=a.repeats,
        binary=str(binary), binary_sha256=expected, test_source='sw/driver/test_capcxl_pid_windows.c'))
    runs = []
    try:
        for i in range(a.repeats):
            state(); start = time.monotonic()
            with (out/('run-%02d.log' % i)).open('w') as log:
                r = subprocess.run([binary, '/dev/capcxl-windows'], stdout=log,
                                   stderr=subprocess.STDOUT, timeout=240)
            text = (out/('run-%02d.log' % i)).read_text()
            rows = [json.loads(line[len('PID_WINDOWS_RESULT '):]) for line in text.splitlines()
                    if line.startswith('PID_WINDOWS_RESULT ')]
            require(r.returncode == 0 and len(rows) == 1, 'Native test failed')
            row = rows[0]
            require(row['passed'] and row['native_cxl_hardware'] and not row['model'] and
                row['same_object_key'] and row['owner_pid'] != row['recipient_pid'] and
                row['grant_cycles'] == 10 and row['withdrawals'] == 9, 'Incomplete PID acceptance')
            runs.append(dict(index=i, seconds=time.monotonic()-start, test=row))
            save('runs.json', runs); state()
            print('NATIVE_PID_REPEAT_PASS', i, flush=True)
        after_aer = aer(); after_log = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
        save('aer-after.json', after_aer); (out/'dmesg-after.log').write_text(after_log)
        delta = kernel_log_delta(before_log, after_log); (out/'new-dmesg.log').write_text(delta)
        require(before_aer == after_aer and not re.search(
            r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|'
            r'BUG:|Oops:|WARNING:|general protection fault', delta, re.I), 'New AER/kernel errors')
        save('result.json', dict(passed=True, native_cxl_hardware=True, boot_id=boot,
            ceu=state(), runs=runs, same_object_key=True, identity='kernel-referenced TGID',
            untrusted_os_enforcement=False, lam_key_transport=False,
            scope='Two real Linux processes, PID checks in trusted kernel, UC native CXL '
                  'memory through separate hardware window descriptors; not the new two-ingress RTL profile.'))
    except BaseException as error:
        save('failure.json', dict(passed=False, error=str(error), boot_id=boot, runs=runs))
        raise


if __name__ == '__main__':
    main()
