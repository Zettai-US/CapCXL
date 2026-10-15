#!/usr/bin/env python3
"""Paired Tigon packing/directory experiment through the native-memory guard.

All cases retain application checks and hardware SAT/CEU. --plan-only writes
the case list without running commands or opening any device. Executing cases
overwrites the exclusively assigned DAX arena; never flashes or reboots.
"""
import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import random
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def save(p, obj):
    tmp = p.with_suffix(p.suffix+'.tmp')
    tmp.write_text(json.dumps(obj, indent=2)+'\n')
    tmp.replace(p)


def cases(repeats):
    groups = list(itertools.product([(4096, 1), (65536, 4)], range(repeats)))
    random.Random(15027).shuffle(groups)
    modes = list(itertools.product(['dram', 'dax'], [0, 1], [0, 1]))
    result = []
    for (keys, workers), rep in groups:
        for i in range(len(modes)):
            backend, fused, compact = modes[(i+rep) % len(modes)]
            result.append(dict(name=f'{backend}-k{keys}-w{workers}-rep{rep}-f{fused}-d{compact}',
                backend=backend, keys=keys, workers=workers, rep=rep, fused=fused,
                compact_directory=compact,
                directory_capacity=keys*(1 if fused else 2)+4096 if compact else 1048576))
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--binary', type=Path, required=True)
    p.add_argument('--native-acceptance', type=Path)
    p.add_argument('--profile', type=Path)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--repeats', type=int, default=7)
    p.add_argument('--resume', action='store_true')
    p.add_argument('--plan-only', action='store_true')
    a = p.parse_args()
    if not 7 <= a.repeats <= 15:
        p.error('7 to 15 repetitions required')
    if a.resume and a.plan_only:
        p.error('Cannot resume a plan')
    if not a.plan_only and a.native_acceptance is None:
        p.error('--native-acceptance required for execution')
    binary = a.binary.resolve()
    out = a.output.resolve()
    plan = cases(a.repeats)
    frozen = {str(f): sha(f) for f in (binary, Path(__file__).resolve(),
        ROOT/'sw/workloads/run_guarded.py', ROOT/'tools/capcxl_kernel_log.py',ROOT/'tools/capcxl_hardware_profile.py')}
    if a.profile:
        frozen[str(a.profile.resolve())] = sha(a.profile)
    profile_args = ['--profile', str(a.profile.resolve())] if a.profile else []
    manifest = dict(plan_only=a.plan_only, cases=plan, source_sha256=frozen,
        permission_cache_entries=16384, app_check=1, read_percent=95,
        nominal_seconds=7, warmup_seconds=2, cpu_binding=list(range(2, 10)),
        baseline='Current adapter with pairing disabled; historical baseline evidence retained separately',
        metric='Reciprocal throughput ratio, not measured transaction latency',
        scope='Single-host YCSB RMW; packing and directory size are independent ablations; hardware SAT unchanged')
    if not a.plan_only:
        acceptance = a.native_acceptance.resolve()
        manifest.update(boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),
                        kernel=os.uname().release, acceptance_sha256=sha(acceptance))
        accepted = json.loads(acceptance.read_text())
        if not (accepted['passed'] and accepted['image']['boot_id'] == manifest['boot_id']):
            raise RuntimeError('Same-boot native acceptance required')
    out.mkdir(parents=True, exist_ok=a.resume)
    if a.resume:
        if json.loads((out/'manifest.json').read_text()) != manifest:
            raise RuntimeError('Manifest changed; use a fresh output directory')
    else:
        save(out/'manifest.json', manifest)
    if a.plan_only:
        print('TIGON_HARDWARE_PLAN', len(plan), 'cases; no device accessed')
        return
    rows = []
    for index, c in enumerate(plan, 1):
        dest = out/c['name']
        if a.resume and (dest/'row.json').exists():
            if not json.loads((dest/'result.json').read_text())['passed']:
                raise RuntimeError('Refusing failed prior case: '+c['name'])
            row = json.loads((dest/'row.json').read_text())
            for name, digest in row['evidence_sha256'].items():
                if sha(dest/name) != digest:
                    raise RuntimeError('Saved evidence changed: '+c['name']+'/'+name)
            if any(row[k] != v for k, v in c.items()):
                raise RuntimeError('Saved case differs from plan')
            rows.append(row)
            continue
        command = [str(binary), '--logtostderr=1', '--id=0', '--servers=127.0.0.1:19824',
            f"--threads={c['workers']}", '--io=1', '--partition_num=1', '--protocol=TwoPLPasha',
            '--query=rmw', f"--keys={c['keys']}", '--read_write_ratio=95', '--read_only_ratio=0',
            '--cross_ratio=0', '--cxl_backend=dax', '--cxl_memory_resource=/dev/dax0.0',
            '--pre_migrate=All', '--enable_scc=1', '--scc_mechanism=NoOP', '--migration_policy=Eagerly',
            '--use_cxl_transport=1', '--time_to_run=7', '--time_to_warmup=2', '--cpu_affinity=0']
        shm = f'/capcxl-shared-hw-{os.getpid()}-{index}'
        env = dict(os.environ, CAPCXL_TIGON_FUSE_OBJECTS=str(c['fused']),
                   CAPCXL_DIR_CAPACITY=str(c['directory_capacity']), CAPCXL_SHM_NAME=shm,
                   CAPCXL_PERM_CACHE_ENTRIES='16384')
        guard = [sys.executable, str(ROOT/'sw/workloads/run_guarded.py'), '--out', str(dest),
                 '--backend', c['backend'], '--threads', '8', '--app-check', '1',
                 '--native-acceptance', str(acceptance), *profile_args, *command]
        print(f"{index}/{len(plan)} {c['name']}", flush=True)
        try:
            with (out/(c['name']+'-guard.log')).open('w') as log:
                r = subprocess.run(guard, env=env, stdout=log, stderr=subprocess.STDOUT)
        finally:
            if c['backend'] == 'dram':
                Path('/dev/shm'+shm).unlink(missing_ok=True)
        if r.returncode or not json.loads((dest/'result.json').read_text())['passed']:
            raise RuntimeError('Guard failed: '+c['name'])
        log = (dest/'stderr').read_text()
        if 'CAPCXL_YCSB_CONTENT_PASS' not in log:
            raise RuntimeError('Missing content verification')
        stats = json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})', log)[-1])
        storage = json.loads(re.findall(r'CAPCXL_TIGON_STORAGE (\{[^\n]+\})', log)[-1])
        throughput = float(re.findall(r'average commit: ([0-9.e+]+)', log)[-1])
        if not (throughput > 0 and stats['app_check'] == 1
                and stats['permission_cache_entries'] == 16384
                and storage['fused'] == bool(c['fused'])
                and storage['pairs'] == (c['keys']+1 if c['fused'] else 0)
                and storage['directory_capacity'] == c['directory_capacity']):
            raise RuntimeError('Unexpected workload configuration')
        row = dict(c, hardware=c['backend'] == 'dax', content_verified=True,
            throughput=throughput, stats=stats, storage=storage,
            evidence_sha256={name: sha(dest/name) for name in ('before.json', 'result.json', 'stdout', 'stderr', 'new-dmesg.log')})
        save(dest/'row.json', row)
        rows.append(row)
        save(out/'measurements.json', rows)
        save(out/'progress.json', dict(completed=index, total=len(plan)))
    if any(sha(Path(name)) != digest for name, digest in frozen.items()) or sha(acceptance) != manifest['acceptance_sha256']:
        raise RuntimeError('Inputs changed during execution')
    controls = {(r['keys'], r['workers'], r['rep'], r['fused'], r['compact_directory']): r
                for r in rows if r['backend'] == 'dram'}
    for r in rows:
        control = controls[r['keys'], r['workers'], r['rep'], r['fused'], r['compact_directory']]
        r['slowdown_vs_matched_dram'] = control['throughput']/r['throughput']
    save(out/'measurements.json', rows)
    save(out/'DONE.json', dict(passed=True, cases=len(rows), hardware=True,
         scope='Packing/directory YCSB comparison; not RTL batching or mixed-memory slowdown validation'))


if __name__ == '__main__':
    main()
