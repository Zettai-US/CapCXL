#!/usr/bin/env python3
"""Build and test PID-driver semantic mutations using RAM/MMIO models only."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
MUTATIONS = {
    'import-owner': ('g = subject_grant(o, task_tgid(current));',
                     'g = subject_grant(o, o->owner);', 'same key before grant denied'),
    'ignore-fd-pid': ('if (task_tgid(current) != g->subject) { rc = -EACCES; goto out; }',
                      'if (false) { rc = -EACCES; goto out; }', 'inherited owner fd denied'),
    'inherit-pte': (' | VM_DONTCOPY', '', 'expected access fault'),
    'short-object-key': ('crypto_memneq(objects[i]->key, u.key, sizeof(u.key))',
                         'crypto_memneq(objects[i]->key, u.key, sizeof(u.key[0]))', 'all key bits checked'),
    'ignore-owner': ('cmd != CAPCXL_PID_IMPORT && task_tgid(current) != o->owner',
                     'false', 'self grant denied'),
    'omit-zap': ('if (grants[i]) unmap_mapping_range(grants[i]->file->f_mapping, 0, 0, 1);',
                 'if (grants[i]) barrier();', 'expected access fault'),
    'revoked-refault': ('!broken && !g->revoked && task_tgid(current) == g->subject',
                        '!broken && task_tgid(current) == g->subject', 'expected access fault'),
}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output', type=Path, required=True)
    a = ap.parse_args()
    if os.geteuid() or os.uname().release != '7.0.0-38-generic':
        raise RuntimeError('Run as root on the supported 7.0.0-38 kernel')
    if Path('/sys/module/capcxl_pid_windows_test').exists():
        raise RuntimeError('A model module is already loaded')
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    names = ['capcxl_pid_windows.c', 'capcxl_pid_windows_test.c', 'capcxl_pid_windows_uapi.h',
             'capcxl_policy.h', 'test_capcxl_pid_windows.c']
    hashes = {n: hashlib.sha256((ROOT/'sw/driver'/n).read_bytes()).hexdigest() for n in names}
    results = []
    for mutation in [None] + sorted(MUTATIONS):
        d = out/(mutation or 'positive'); d.mkdir()
        for name in names: shutil.copy2(ROOT/'sw/driver'/name, d/name)
        if mutation:
            old, new, oracle = MUTATIONS[mutation]
            path = d/'capcxl_pid_windows.c'; source = path.read_text()
            assert source.count(old) == 1
            path.write_text(source.replace(old, new))
        (d/'Makefile').write_text('obj-m += capcxl_pid_windows_test.o\n')
        commands = []
        def run(label, cmd, check=True):
            cmd = list(map(str, cmd)); commands.append(dict(label=label, argv=cmd))
            (d/'commands.json').write_text(json.dumps(commands, indent=2)+'\n')
            with (d/(label+'.log')).open('w') as log:
                r = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=180)
            if check and r.returncode: raise RuntimeError(label+' failed in '+str(d))
            return r.returncode
        run('build', ['make', '-C', '/lib/modules/7.0.0-38-generic/build', 'M='+str(d), '-j4', 'modules'])
        run('test-build', ['cc', '-O2', '-Wall', '-Wextra', '-Werror', d/'test_capcxl_pid_windows.c', '-o', d/'test'])
        run('load', ['insmod', d/'capcxl_pid_windows_test.ko'])
        try:
            rc = run('test', [d/'test', '/dev/capcxl-windows-test'], check=False)
        finally:
            run('unload', ['rmmod', 'capcxl_pid_windows_test'])
        text = (d/'test.log').read_text()
        if mutation:
            passed = rc != 0 and oracle in text and 'PID_WINDOWS_RESULT ' not in text
        else:
            rows = [json.loads(x[len('PID_WINDOWS_RESULT '):]) for x in text.splitlines()
                    if x.startswith('PID_WINDOWS_RESULT ')]
            passed = rc == 0 and len(rows) == 1 and rows[0]['passed'] and rows[0]['model'] and not rows[0]['native_cxl_hardware']
        item = dict(mutation=mutation, passed=passed, test_exit=rc, native_cxl_hardware=False,
            source_sha256=hashes, tested_driver_sha256=hashlib.sha256((d/'capcxl_pid_windows.c').read_bytes()).hexdigest(),
            module_sha256=hashlib.sha256((d/'capcxl_pid_windows_test.ko').read_bytes()).hexdigest(),
            oracle=oracle if mutation else 'PID_WINDOWS_RESULT',
            evidence=text.splitlines())
        (d/'result.json').write_text(json.dumps(item, indent=2)+'\n')
        results.append(item);print(mutation or 'positive', passed, flush=True)
        if not passed: raise RuntimeError('Unexpected model outcome: '+str(mutation))
    assert hashes == {n: hashlib.sha256((ROOT/'sw/driver'/n).read_bytes()).hexdigest() for n in names}
    (out/'result.json').write_text(json.dumps(dict(passed=True, native_cxl_hardware=False,
        semantic_mutations_detected=len(MUTATIONS), results=results), indent=2)+'\n')


if __name__ == '__main__':
    main()
