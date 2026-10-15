#!/usr/bin/env python3
"""Read-only CapCXL identity/topology check; never opens a PCI BAR or DAX data.

This is a deployment preflight, not memory acceptance or image attestation.
Only read ceu_check when the expected PCI identity and driver both match.
"""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
from capcxl_hardware_profile import load_profile


def snapshot(root=Path('/'), profile=None):
    profile = profile or load_profile()
    def read(name):
        try:
            return (root / name.lstrip('/')).read_text().strip()
        except (OSError, ValueError):
            return None

    def driver(path):
        p = root / path.lstrip('/') / 'driver'
        return p.resolve().name if p.is_symlink() else None

    functions = []
    for fn in (0, 1):
        path = f'/sys/bus/pci/devices/0000:3b:00.{fn}'
        functions.append(dict(bdf=path.rsplit('/', 1)[-1], driver=driver(path),
            **{key: read(path+'/'+key) for key in ('vendor', 'device', 'class', 'revision')}))
    native = all(p['vendor'] == '0x8086' and p['device'] == '0x0ddb'
                 and p['revision'] == '0x03'
                 and p['class'] == ('0x050210' if i == 0 else '0x120000')
                 for i, p in enumerate(functions))
    ceu = None
    ceu_error = None
    if native and functions[0]['driver'] == 'capcxl_memory':
        try:
            ceu = json.loads(read('/sys/bus/pci/devices/0000:3b:00.0/ceu_check') or 'null')
        except (ValueError, TypeError) as error:
            ceu_error = str(error)
    devices = []
    for p in sorted((root/'sys/bus/dax/devices').glob('dax*')):
        path = '/sys/bus/dax/devices/'+p.name
        devices.append(dict(name=p.name, topology=str(p.resolve()), driver=driver(path),
            **{key: read(path+'/'+key) for key in ('size', 'resource', 'align', 'memmap_on_memory')}))
    blockers = []
    if not native:
        blockers.append('PCI identity is not the native CapCXL ABI-2 image')
    if functions[0]['driver'] != 'capcxl_memory':
        blockers.append('PF0 is not bound to capcxl_memory')
    if not isinstance(ceu, dict) or not all(ceu.get(k) == v for k, v in
            dict(state='ready', scope='context_range', hpa=profile["hpa"],
                 bytes=profile["capacity_bytes"], sat_live=1).items()):
        blockers.append('No matching ready CEU audit')
    expected_dax = False
    for d in devices:
        try:
            expected_dax |= (d['name'] == 'dax0.0' and d['driver'] == 'device_dax'
                and int(d['size'], 0) == profile['capacity_bytes'] and int(d['resource'], 0) == profile['hpa']
                and int(d['align'], 0) == 2**21 and d['memmap_on_memory'] == '0')
        except (ValueError, TypeError):
            pass
    if not expected_dax:
        blockers.append(f"No matching {profile['capacity_bytes']//2**30} GiB device_dax mapping at the accepted HPA")
    return dict(observed_utc=datetime.now(timezone.utc).isoformat(),
        boot_id=read('/proc/sys/kernel/random/boot_id'), kernel=read('/proc/sys/kernel/osrelease'),
        functions=functions, native_pci_identity=native, ceu=ceu, ceu_parse_error=ceu_error,
        dax=devices, identity_ready=not blockers, blockers=blockers,
        hardware_payload_tested=False, current_image_attested=False,
        scope='Read-only identity preflight; full same-boot memory acceptance and exclusive ownership still required')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--profile',type=Path)
    a = p.parse_args()
    report = snapshot(profile=load_profile(a.profile))
    report['dax_users'] = {}
    for dev in report['dax']:
        r = subprocess.run(['fuser', '/dev/'+dev['name']], capture_output=True, text=True, timeout=10)
        report['dax_users'][dev['name']] = dict(exit_code=r.returncode, stdout=r.stdout, stderr=r.stderr)
    a.output.parent.mkdir(parents=True, exist_ok=True)
    with a.output.open('x') as f:
        json.dump(report, f, indent=2)
        f.write('\n')
    print(json.dumps(report, indent=2))
    return 0 if report['identity_ready'] else 2


if __name__ == '__main__':
    raise SystemExit(main())
