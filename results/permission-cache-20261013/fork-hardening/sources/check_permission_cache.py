#!/usr/bin/env python3
"""Run real-allocator permission-cache oracles and expected unsafe mutations."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--root',type=Path,required=True)
p.add_argument('--allocator',type=Path,required=True)
p.add_argument('--native-acceptance',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
p.add_argument('--negative-only',action='store_true')
a = p.parse_args()
root, alloc, out = a.root.resolve(), a.allocator.resolve(), a.output.resolve()
out.mkdir(parents=True,exist_ok=False)
original = (root/'tigon_cxlalloc.cpp').read_text()
test = root/'tigon_permission_cache_test.cpp'
objects = [alloc/'bin'/name for name in ('shm_alloc.o','shm_cap.o','shm_ns.o')]
mutations = {
    'no-invalidation':('++policy_version;','/* deliberately unsafe: no invalidation */'),
    'no-hit-bounds':('bytes<=entry.size-(addr-entry.base) &&','/* deliberately unsafe: omit full footprint */'),
    'no-fork-fallback':('cache_process_local.store(false);','/* deliberately unsafe: stale cross-process permissions */'),
    'no-prepare-fallback':('pthread_atfork(disable_cache_after_fork,','pthread_atfork(nullptr,'),
}
cases = ([] if a.negative_only else [('positive',None)])+list(mutations.items())
rows = []
for name, mutation in cases:
    build = out/name
    build.mkdir()
    source = build/'tigon_cxlalloc.cpp'
    value = original
    if mutation:
        assert value.count(mutation[0]) == 1
        value = value.replace(*mutation)
    source.write_text(value)
    binary = build/'permission-test'
    command = ['g++','-std=c++14','-O3','-Wall','-Wextra','-Werror',
        '-I'+str(root/'splash/workloads/tigon/dependencies/cxlalloc'),
        '-I'+str(alloc/'upstream/include'),str(test),str(source),*map(str,objects),
        '-pthread','-o',str(binary)]
    compile_result = subprocess.run(command,capture_output=True,text=True)
    (build/'compile.log').write_text(compile_result.stdout+compile_result.stderr)
    assert compile_result.returncode == 0, compile_result.stderr
    # Negative controls use POSIX DRAM only; a failing software oracle must
    # never be confused with an invalid CPU access to protected device memory.
    configurations = [('dram',16384)] if mutation else [(b,n) for b in ('dram','dax') for n in (0,4,64,16384,65536)]
    for backend, entries in configurations:
        dest = build/f'{backend}-{entries}'
        command = [sys.executable,str(root/'run_guarded.py'),'--out',str(dest),
            '--backend',backend,'--threads','8','--app-check','1',
            '--native-acceptance',str(a.native_acceptance.resolve()),str(binary)]
        result = subprocess.run(command,env=dict(os.environ,CAPCXL_PERM_CACHE_ENTRIES=str(entries)),capture_output=True,text=True)
        (build/f'{backend}-{entries}-guard.log').write_text(result.stdout+result.stderr)
        guard = json.loads((dest/'result.json').read_text())
        assert guard['aer_unchanged'] and guard['boot_unchanged'] and guard['ceu']['state']=='ready'
        output = (dest/'stdout').read_text()+(dest/'stderr').read_text()
        passed = (result.returncode != 0 and 'PERMISSION_ORACLE_FAILED line=' in output and 'TIGON_PERMISSION_CACHE_PASS' not in output) if mutation else (result.returncode == 0 and 'TIGON_PERMISSION_CACHE_PASS' in output)
        row = dict(name=name,backend=backend,entries=entries,passed=passed,negative_control=bool(mutation),
            executable_sha256=hashlib.sha256(binary.read_bytes()).hexdigest(),
            source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
            evidence=[line for line in output.splitlines() if 'PERMISSION_' in line])
        rows.append(row)
        print(name,backend,entries,'PASS' if passed else 'FAIL',flush=True)
report = dict(passed=all(x['passed'] for x in rows),cases=rows,
    input_sha256={str(f):hashlib.sha256(f.read_bytes()).hexdigest() for f in (test,root/'tigon_cxlalloc.cpp',*objects)})
(out/'validation.json').write_text(json.dumps(report,indent=2)+'\n')
raise SystemExit(0 if report['passed'] else 1)
