#!/usr/bin/env python3
"""Load the matching CXL stack for ABI 2 without allocating or touching payload."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess

command_journal = None


def record_command(event):
    if command_journal is None:
        return
    with command_journal.open('a') as stream:
        stream.write(json.dumps(dict(utc=datetime.now(timezone.utc).isoformat(), **event)) + '\n')
        stream.flush()
        os.fsync(stream.fileno())


def run(command):
    print('+', ' '.join(map(str, command)), flush=True)
    argv = list(map(str, command))
    record_command(dict(event='intent', argv=argv))
    result = subprocess.run(argv, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=60)
    record_command(dict(event='complete', argv=argv, exit_code=result.returncode))
    result.check_returncode()
    return result.stdout


def read(path):
    return Path(path).read_text().strip()


def idle():
    for base, prefixes in [('/sys/bus/cxl/devices', ('mem', 'endpoint', 'region')),
                           ('/sys/bus/nd/devices', ('namespace', 'region')),
                           ('/sys/bus/dax/devices', ('',)), ('/dev/cxl', ('',))]:
        found = [p.name for p in Path(base).glob('*') if p.name.startswith(prefixes)]
        if found:
            raise RuntimeError(f'Memory objects already present at {base}: {found}')


def main():
    global command_journal
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bdf', default='0000:3b:00.0')
    parser.add_argument('--kernel', type=Path, default=Path('/home/victoryang00/cxl'))
    parser.add_argument('--cxl-modules', type=Path,
                        help='Independently built CXL module tree; defaults to KERNEL/drivers/cxl')
    parser.add_argument('--driver', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--parent-uid', type=int, default=3,
                        help='Existing board topology alias, never a synthetic HPA window')
    parser.add_argument('--register-memory', action='store_true')
    parser.add_argument('--trace-probe', action='store_true')
    parser.add_argument('--check-only', action='store_true')
    args = parser.parse_args()
    pf0 = Path('/sys/bus/pci/devices') / args.bdf
    if not args.bdf.endswith('.0'):
        raise RuntimeError('The native driver binds PF0 only')
    for path, cls in [(pf0, '0x050210'), (pf0.with_name(args.bdf[:-1] + '1'), '0x120000')]:
        identity = {k: read(path / k) for k in ('vendor', 'device', 'class', 'revision')}
        if identity != dict(vendor='0x8086', device='0x0ddb', **{'class': cls}, revision='0x03'):
            raise RuntimeError(f'ABI 2 PCI identity required at {path.name}: {identity}')
        if (path / 'driver').exists():
            raise RuntimeError(f'{path.name} is already bound; explicitly quiesce/unbind it first')
    idle()
    if args.register_memory:
        for name in ('dax_cxl', 'kmem'):
            if Path('/sys/module', name).exists():
                raise RuntimeError(f'Unload {name} before registration; authorize SAT/CEU before enabling DAX')
    if read(args.kernel / 'include/config/kernel.release') != run(['uname', '-r']).strip():
        raise RuntimeError('Kernel source release differs from running kernel')
    cxl_modules = (args.cxl_modules or args.kernel / 'drivers/cxl').resolve()
    files = {m: cxl_modules / (f'core/{m}.ko' if m == 'cxl_core' else f'{m}.ko')
             for m in ('cxl_core', 'cxl_port', 'cxl_cache', 'cxl_pmem', 'cxl_acpi', 'cxl_mem')}
    files.update({m: args.kernel / 'drivers/dax' / f'{m}.ko' for m in ('device_dax', 'dax_cxl')})
    files['capcxl_memory'] = args.driver.resolve()
    versions = {m: run(['modinfo', '-F', 'srcversion', f]).strip() for m, f in files.items()}
    loaded = {p.name: read(p / 'srcversion') for p in Path('/sys/module').glob('*')
              if (p / 'srcversion').exists() and p.name in set(files) | {'cxl_type2_accel', 'cxl_pci'}}
    if 'cxl_type2_accel' in loaded or 'cxl_pci' in loaded:
        raise RuntimeError('Legacy/generic PCI driver is loaded; use the diagnostic boot profile')
    stack = ['cxl_core', 'cxl_port', 'cxl_cache', 'cxl_pmem', 'cxl_acpi', 'cxl_mem']
    replace = any(loaded.get(m) and loaded[m] != versions[m] for m in stack)
    replace |= Path('/sys/module/cxl_acpi').exists() and any(
        not (Path('/sys/module/cxl_acpi/parameters') / k).is_file() or
        read(Path('/sys/module/cxl_acpi/parameters') / k) != str(v)
        for k, v in {'rch_parent_uid': args.parent_uid, 'rch_hpa_size': 0, 'rch_force_ram_hpa_base': 0}.items())
    managed = set(files)
    for m in managed:
        outsiders = {p.name for p in (Path('/sys/module') / m / 'holders').glob('*')} - managed
        if outsiders:
            raise RuntimeError(f'Unexpected users of {m}: {sorted(outsiders)}')
    report = {'utc': datetime.now(timezone.utc).isoformat(), 'boot_id': read('/proc/sys/kernel/random/boot_id'),
              'register_memory': args.register_memory, 'replace_stack': replace,
              'before': loaded, 'expected_srcversion': versions,
              'cxl_module_directory': str(cxl_modules),
              'module_sha256': {m: hashlib.sha256(f.read_bytes()).hexdigest() for m, f in files.items()},
              'status': 'PREFLIGHT_PASS'}
    args.evidence.mkdir(parents=True, exist_ok=False)
    command_journal = args.evidence / 'commands.jsonl'
    def save():
        with (args.evidence / 'driver-load.json').open('w') as stream:
            stream.write(json.dumps(report, indent=2) + '\n')
            stream.flush()
            os.fsync(stream.fileno())
        # Preserve creation of the evidence directory across a hard fault.
        for directory in (args.evidence, args.evidence.parent):
            fd = os.open(directory, os.O_RDONLY | os.O_DIRECTORY)
            try:
                os.fsync(fd)
            finally:
                os.close(fd)
    save()
    if args.check_only:
        print('Native stack preflight passed; no modules changed')
        return
    (args.evidence / 'dmesg-before.log').write_text(run(['dmesg']))
    try:
        if replace:
            for m in ['dax_cxl', 'device_dax', 'cxl_mem', 'cxl_cache', 'cxl_pmem', 'cxl_acpi', 'cxl_port', 'cxl_core']:
                if Path('/sys/module', m).exists():
                    idle()
                    print(run(['rmmod', m]), end='')
        # DAX binding is a separate step after reading the actual decoder and
        # granting SAT/CEU access. Registration must not implicitly start it.
        for m in stack + ['capcxl_memory']:
            if Path('/sys/module', m).exists():
                if read(Path('/sys/module', m, 'srcversion')) != versions[m]:
                    raise RuntimeError(f'Loaded module {m} is not the matching repository build')
                continue
            params = []
            if m == 'cxl_acpi':
                params = [f'rch_parent_uid={args.parent_uid}', 'rch_hpa_size=0', 'rch_force_ram_hpa_base=0']
            if m == 'capcxl_memory':
                params = [f'enable_memory={int(args.register_memory)}']
                if args.trace_probe:
                    params.append('trace_probe=1')
            print(run(['insmod', files[m], *params]), end='')
        if not (pf0 / 'driver').exists() or (pf0 / 'driver').resolve().name != 'capcxl_memory':
            raise RuntimeError('The native PCI probe did not bind; inspect dmesg')
        if (pf0 / 'ceu_check').exists():
            report['ceu_check'] = json.loads(read(pf0 / 'ceu_check'))
            if args.register_memory and report['ceu_check']['state'] != 'disarmed':
                raise RuntimeError('Native SAT/CEU did not remain disarmed during registration')
        report['status'] = 'LOADED'
    except Exception as exc:
        report['status'] = 'FAILED'
        report['error'] = str(exc)
        if isinstance(exc, subprocess.CalledProcessError):
            report['command_output'] = exc.stdout
        raise
    finally:
        report['after'] = {m: read(Path('/sys/module', m, 'srcversion')) for m in files
                           if Path('/sys/module', m, 'srcversion').exists()}
        (args.evidence / 'dmesg-after.log').write_text(run(['dmesg']))
        save()
    print('Native driver bound; no HPA allocated and no payload access issued')


if __name__ == '__main__':
    main()
