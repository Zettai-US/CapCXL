#!/usr/bin/env python3
"""Regenerate the imported two-slice CXL IP for the actual IA-780I device.

Creates an isolated vendor root accepted by characterize_capcxl_board.py's
--cxl-root option. Does not change the imported bundle or the workspace QSF.
Generation is serial, pinned to NUMA node 1, and limited to a 2 GiB Java heap.
This generates IP sources only; board timing/CDC validation is still required.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import time
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
IP_REL = Path('ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice')
NS = {'ip': 'http://www.accellera.org/XMLSchema/IPXACT/1685-2014'}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parameters(path):
    return {p.findtext('ip:name', namespaces=NS): p.findtext('ip:value', namespaces=NS)
            for p in ET.parse(path).iterfind('.//ip:parameter', NS)}


def ports(path):
    # The generated top uses one ANSI declaration per physical port.
    header = path.read_text().split(');', 1)[0]
    header = re.sub(r'//[^\n]*', '', header)
    matches = re.findall(r'^\s*(input|output|inout)\s+(wire|reg|logic)\s*'
                         r'(\[[^\]]+\])?\s*(\w+)\s*,?\s*$', header, re.M)
    result = {name: [direction, re.sub(r'\s+', '', width)]
              for direction, _kind, width, name in matches}
    if (not result or len(result) != len(matches)
            or len(matches) != len(re.findall(r'^\s*(?:input|output|inout)\b', header, re.M))):
        raise ValueError('Missing or duplicate generated top ports: ' + str(path))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--cxl-root', type=Path, default=Path('/root/cxl_mem_expansion_0.3.1'))
    parser.add_argument('--qsys-bin', type=Path, default=Path('/opt/altera_pro/25.1/qsys/bin'))
    args = parser.parse_args()
    source = args.cxl_root.resolve() / 'source'
    original_ip = (source / IP_REL).with_suffix('.ip')
    original_top = source / IP_REL / 'synth/cxl_t3_2slice.v'
    before = parameters(original_ip)
    old_ports = ports(original_top)
    device_matches = re.findall(r'^set_global_assignment -name DEVICE (\S+)\s*$',
                               (ROOT / 'ia780i_device_bbrev1.tcl').read_text(), re.M)
    if len(device_matches) != 1:
        raise ValueError('Expected exactly one board device assignment')
    device = device_matches[0]
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=False)
    ip = build / original_ip.name
    shutil.copy2(original_ip, ip)
    report = dict(utc=datetime.now(timezone.utc).isoformat(), device=device,
                  source_root=str(source), source_ip_sha256=digest(original_ip),
                  status='WAITING_FOR_RESOURCES', stages={})

    def save():
        temp = build / 'regeneration.json.tmp'
        temp.write_text(json.dumps(report, indent=2) + '\n')
        temp.replace(build / 'regeneration.json')

    # Lightweight source generation, not a board-fit admission check.
    while True:
        available = int(next(l.split()[1] for l in Path('/proc/meminfo').read_text().splitlines()
                             if l.startswith('MemAvailable:'))) / 1024**2
        node_free = int(next(l.split()[-2] for l in Path('/sys/devices/system/node/node1/meminfo')
                             .read_text().splitlines() if 'MemFree:' in l)) / 1024**2
        free_disk = shutil.disk_usage(build).free / 1024**3
        report['resources'] = dict(available_gib=available, node1_free_gib=node_free,
                                   disk_free_gib=free_disk)
        save()
        if available >= 16 and node_free >= 8 and free_disk >= 10:
            break
        time.sleep(20)
    common = ['numactl', '--membind=1', str(args.qsys_bin / 'qsys-generate'), str(ip),
              '--family=Agilex 7', '--part=' + device, '--parallel=off', '--jvm-max-heap-size=2g']
    # qsys-generate does not accept upgrade and HDL targets in the same call.
    for stage, options in [('upgrade', ['--upgrade-ip-cores']),
                           ('generate', ['--synthesis=VERILOG', '--simulation=VERILOG', '--simulator=VCS'])]:
        report['status'] = stage.upper()
        save()
        command = common + options
        start = time.monotonic()
        with (build / (stage + '.log')).open('w') as log:
            run = subprocess.run(command, cwd=build, stdout=log, stderr=subprocess.STDOUT)
        report['stages'][stage] = dict(command=command, exit_code=run.returncode,
                                       wall_seconds=time.monotonic() - start)
        if run.returncode:
            report['status'] = 'FAILED'
            save()
            raise RuntimeError('IP ' + stage + ' failed; see ' + str(build))
        save()
    after = parameters(ip)
    report['parameter_changes'] = {key: dict(before=before.get(key), after=after.get(key))
        for key in sorted(before.keys() | after.keys()) if before.get(key) != after.get(key)}
    new_ports = ports(build / ip.stem / 'synth/cxl_t3_2slice.v')
    report['port_comparison'] = dict(before=len(old_ports), after=len(new_ports),
                                     identical=old_ports == new_ports)
    requirements = {'device': device, 'DEVICE_PART_NO': device,
                    'QHIP_PLDCLK_FREQ': '450 MHz', 'NUM_OF_SLICES': '2'}
    if any(after.get(key) != value for key, value in requirements.items()) or old_ports != new_ports:
        report['status'] = 'CONFIGURATION_REVIEW_REQUIRED'
        save()
        raise ValueError('Regenerated device, clock, slice count, or top ports differ; see regeneration.json')
    destination = build / 'cxl-root/source'
    shutil.copytree(source, destination)
    shutil.rmtree(destination / IP_REL)
    shutil.copytree(build / ip.stem, destination / IP_REL)
    shutil.copy2(ip, (destination / IP_REL).with_suffix('.ip'))
    qip = destination / IP_REL / 'cxl_t3_2slice.qip'
    removed, kept = [], []
    for line in qip.read_text().splitlines(True):
        match = re.search(r'-name (\w+)', line)
        name = match[1] if match else ''
        if (name.startswith(('IP_TOOL_', 'IP_COMPONENT_')) or name == 'OCS_IP_FILE'
                or (name == 'MISC_FILE' and '../cxl_t3_2slice.ip' in line)):
            removed.append(line)
        else:
            kept.append(line)
    # Preserve the existing project's explicit generated-source import policy.
    # Only auto-generation metadata is removed; every RTL/SDC line is retained.
    (qip.parent / 'cxl_t3_2slice_noipmeta.qip').write_text(''.join(kept))
    report.update(status='GENERATED_NOT_BOARD_VALIDATED', vendor_root=str(destination.parent),
                  generated_ip_sha256=digest(ip), removed_qip_metadata=removed)
    save()
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
