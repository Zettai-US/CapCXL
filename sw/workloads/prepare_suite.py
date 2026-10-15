#!/usr/bin/env python3
"""Copy hash-pinned local upstream sources, then apply reviewed adapters."""
import argparse
import hashlib
import json
import shutil
import subprocess
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument('--splash', type=Path, required=True)
p.add_argument('--damer', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
h = Path(__file__).resolve().parent
manifest = json.loads((h/'upstream-manifest.json').read_text())
out = a.output.resolve()
assert not out.exists(), 'Use a new output directory'
# Validate every input before copying or patching anything.
for name, root in [('splash', a.splash), ('damer', a.damer)]:
    for rel, sha in manifest[name]['files'].items():
        assert hashlib.sha256((root/rel).read_bytes()).hexdigest() == sha, rel
for name, root in [('splash', a.splash), ('damer', a.damer)]:
    dest = out/'sources'/name
    for rel in manifest[name]['files']:
        target = dest/rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(root/rel, target)
    subprocess.run(['patch', '--batch', '--fuzz=0', '-p1', '-i',
                    str(h/'patches'/(name+'.patch'))], cwd=dest, check=True)
copies = {
    'pgas_capability.c': 'splash/src/libpgas/src/pgas_capability.c',
    'pgas_capability.h': 'splash/src/libpgas/include/pgas/pgas_capability.h',
    'tigon_cxlalloc.cpp': 'splash/workloads/tigon/dependencies/cxlalloc/capcxl_allocator.cpp',
    'arvm_arena.py': 'damer/workloads/agent_sharing/arvm_arena.py',
    'arvm_bench.py': 'damer/workloads/agent_sharing/arvm_bench.py',
}
for src, dest in copies.items(): shutil.copy2(h/src, out/'sources'/dest)
lock = a.damer/'workloads/agent_sharing/third_party/mutex_benchmark'
if lock.exists():
    assert subprocess.check_output(['git', '-C', str(lock), 'rev-parse', 'HEAD'], text=True).strip() == '55b707259c65d79b5f12a2f216b773c2a2a84124'
    assert not subprocess.check_output(['git', '-C', str(lock), 'status', '--porcelain'], text=True).strip()
    shutil.copytree(lock, out/'sources/damer/workloads/agent_sharing/third_party/mutex_benchmark')
shutil.copytree(h, out/'harness', ignore=shutil.ignore_patterns('__pycache__'))
for dest in (out, out/'harness'):
    for helper in ('capcxl_kernel_log.py', 'capcxl_hardware_profile.py'):
        shutil.copy2(h.parents[1]/'tools'/helper, dest/helper)
for name in ('run_guarded.py', 'run_matrix.py', 'node.conf'): shutil.copy2(h/name, out/name)
hashes = {str(f.relative_to(out)): hashlib.sha256(f.read_bytes()).hexdigest()
          for f in (out/'sources').rglob('*') if f.is_file() and '.git' not in f.parts}
(out/'prepared-manifest.json').write_text(json.dumps({'upstream': manifest, 'prepared_sha256': hashes}, indent=2)+'\n')
print(out)
