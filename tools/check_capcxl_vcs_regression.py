#!/usr/bin/env python3
"""Reproduce the CapCXL functional VCS matrix in a fresh output directory.

Python 3.6 compatible for IC_EDA. Individual harnesses enforce pass markers
and semantic negative-control diagnostics: VCS exit status alone is insufficient.
No CPU key transport, physical CDC, DDR PHY, timing or SOF acceptance claim.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]


def suite(name, tool, report, *args, **kwargs):
    return dict(name=name, tool=tool, report=report, args=list(args),
                output_flag=kwargs.get('output_flag', '--build-dir'))


MATRIX = [
    suite('lam-boundary', 'mc_backend', 'backend.json', '--native-memory',
          '--capacity-gib', '32', '--lam-boundary', '--lookup-cache-entries', '4'),
    suite('lam-bad-reattach', 'mc_backend', 'backend.json', '--native-memory',
          '--capacity-gib', '32', '--lam-boundary', '--lam-bad-reattach'),
    suite('objects', 'object_directory', 'object-directory.json'),
    suite('csr-native-objects', 'csr_fabric', 'csr-fabric.json', '--native-memory',
          '--capacity-gib', '32', '--object-directory', '--pipeline-config-read'),
    suite('csr-native-context', 'csr_fabric', 'csr-fabric.json', '--native-memory',
          '--capacity-gib', '32', '--pipeline-config-read'),
    suite('csr-disconnected', 'csr_fabric', 'csr-fabric.json', '--negative-control'),
    suite('core-board', 'core_correctness', 'correctness.json', '--mc-frontend',
          '--random-seeds', '1', '17', '20261019'),
    suite('core-axi', 'core_correctness', 'correctness.json',
          '--random-seeds', '1', '17', '20261019'),
    suite('native-32g', 'mc_backend', 'backend.json', '--native-memory',
          '--capacity-gib', '32', '--extended-policy', '--sparse-capacity'),
    suite('read-window', 'mc_backend', 'backend.json', '--native-memory',
          '--capacity-gib', '32', '--read-depth', '4', '--read-window-test',
          '--lookup-cache-entries', '4'),
    suite('permission-cache', 'permission_cache', 'permission-cache.json'),
    suite('auth-batch', 'auth_batch', 'report.json', output_flag='--output'),
    suite('ceu-pipeline', 'ceu', 'ceu.json', '--pipeline-mmio'),
    suite('ceu', 'ceu', 'ceu.json'),
    suite('readback-pipeline', 'readback', 'readback.json', '--pipeline-config-read'),
    suite('memory-control-32g', 'memory_control', 'memory-control.json', '--capacity-gib', '32'),
    suite('input-headroom', 'mc_input_stage', 'stage.json', '--headroom'),
    suite('response', 'mc_response', 'response.json'),
    suite('key-cdc', 'spdm_key_cdc', 'key-cdc.json'),
    suite('key-cdc-unsafe', 'spdm_key_cdc', 'key-cdc.json', '--negative-control'),
    suite('reset', 'reset', 'reset.json'),
]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_hashes():
    return {str(p.relative_to(ROOT)): sha(p)
            for directory in ('rtl', 'tools')
            for p in sorted((ROOT / directory).rglob('*'))
            if p.is_file() and '__pycache__' not in p.parts}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--suite', action='append', choices=[s['name'] for s in MATRIX],
                        help='Select suites; default is the complete matrix')
    args = parser.parse_args()
    if not shutil.which('vcs'):
        parser.error('vcs must be on PATH')
    out = args.build_dir.resolve()
    out.mkdir(parents=True, exist_ok=False)
    before = source_hashes()
    write_json(out / 'source-before.json', before)
    selected = [s for s in MATRIX if not args.suite or s['name'] in args.suite]
    result = dict(started_utc=datetime.now(timezone.utc).isoformat(),
                  simulator='vcs', executable=shutil.which('vcs'),
                  host=platform.node(), platform=platform.platform(), python=sys.version,
                  planned_suites=len(selected), suites=[], passed=False,
                  scope='Functional RTL with modeled FIFO/RAM and shortened initialization; '
                        'LAM host translation is behavioral. No native pointer-key transport, '
                        'CPU/cache implementation, DDR PHY, physical CDC/timing or SOF acceptance.')
    for spec in selected:
        name = spec['name']
        command = [sys.executable, str(ROOT / ('tools/check_capcxl_' + spec['tool'] + '.py')),
                   '--simulator', 'vcs', spec['output_flag'], str(out / name)] + spec['args']
        log = out / (name + '.log')
        started = time.monotonic()
        print('RUN ' + name, flush=True)
        with log.open('w') as stream:
            stream.write('COMMAND_JSON: ' + json.dumps(command) + '\n')
            stream.flush()
            try:
                code = subprocess.run(command, cwd=str(out), stdout=stream,
                                      stderr=subprocess.STDOUT, timeout=2400).returncode
            except subprocess.TimeoutExpired:
                code = 124
                stream.write('\nREGRESSION_TIMEOUT\n')
        row = dict(name=name, command=command, exit_code=code,
                   seconds=round(time.monotonic() - started, 3), passed=False,
                   log=log.name, log_sha256=sha(log), cases=[])
        report = out / name / spec['report']
        if report.exists():
            try:
                data = json.loads(report.read_text())
                cases = data.get('cases', data.get('tests', [data]))
                for i, case in enumerate(cases):
                    row['cases'].append(dict(
                        name=case.get('name', case.get('top', str(i))),
                        negative_control=bool(case.get('negative_control', False)),
                        expectation_met=case.get('expectation_met', case.get('passed', False))))
                row['passed'] = code == 0 and bool(cases) and all(
                    c['expectation_met'] is True for c in row['cases']) and data.get(
                        'expectation_met', data.get('passed', True)) is True
                row.update(report=str(report.relative_to(out)), report_sha256=sha(report))
            except (ValueError, TypeError, AttributeError) as error:
                row['report_error'] = str(error)
        result['suites'].append(row)
        write_json(out / 'regression.json', result)
        print(('PASS ' if row['passed'] else 'FAIL ') + name, flush=True)
    after = source_hashes()
    write_json(out / 'source-after.json', after)
    result['sources_unchanged'] = before == after
    result['finished_utc'] = datetime.now(timezone.utc).isoformat()
    result['reported_cases'] = sum(len(s['cases']) for s in result['suites'])
    result['negative_controls'] = sum(c['negative_control'] for s in result['suites'] for c in s['cases'])
    result['passed'] = result['sources_unchanged'] and len(result['suites']) == len(selected) and all(
        s['passed'] for s in result['suites'])
    write_json(out / 'regression.json', result)
    # Retain portable evidence and generated model/mutation sources. Exclude
    # proprietary simulator databases and generated compiler internals.
    write_json(out / 'artifact-sha256.json', {
        str(p.relative_to(out)): sha(p) for p in sorted(out.rglob('*'))
        if p.is_file() and p.suffix in ('.log', '.json', '.sv', '.svh')
        and p.name != 'artifact-sha256.json'
        and 'csrc' not in p.relative_to(out).parts
        and not any(part.endswith('.daidir') for part in p.relative_to(out).parts)})
    print('VCS_REGRESSION_{}: suites={} reported_cases={} negative_controls={} sources_unchanged={}'.format(
        'PASS' if result['passed'] else 'FAIL', len(result['suites']), result['reported_cases'],
        result['negative_controls'], result['sources_unchanged']), flush=True)
    return int(not result['passed'])


if __name__ == '__main__':
    sys.exit(main())
