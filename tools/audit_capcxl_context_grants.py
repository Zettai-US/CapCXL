#!/usr/bin/env python3
"""Check the archived context-grant RTL evidence against the current sources."""
import hashlib
import json
from pathlib import Path
import re
from check_capcxl_context_grants import MUTATIONS

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / 'results/context-grants-20261021'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_sources(report):
    for name, expected in report['source_sha256'].items():
        if name.startswith(('rtl/', 'tools/')):
            path = ROOT / name
        elif '/negatives-v3/' in name:
            path = ARCHIVE / 'mutations' / name.split('/negatives-v3/', 1)[1]
        elif '/rtl/' in name:
            path = ROOT / 'rtl' / name.split('/rtl/', 1)[1]
        elif '/tools/' in name:
            path = ROOT / 'tools' / name.split('/tools/', 1)[1]
        else:
            raise AssertionError('Unrecognized evidence source: ' + name)
        assert digest(path) == expected, path


def main():
    manifest = json.loads((ARCHIVE / 'artifacts.json').read_text())
    actual = {str(p.relative_to(ARCHIVE)): digest(p) for p in ARCHIVE.rglob('*')
              if p.is_file() and p.name != 'artifacts.json'}
    assert manifest == actual, 'Archive contents or hashes changed'
    cohorts = {}
    for simulator in ['vcs', 'verilator']:
        folder = ARCHIVE / simulator
        report = json.loads((folder / 'report.json').read_text())
        check_sources(report)
        assert report['passed'] and report['simulator'] == simulator
        assert report['rtl_simulated'] and not report['native_hardware_measured']
        assert not report['board_integrated'] and not report['cpu_key_transport_implemented']
        values = []
        for run in report['runs']:
            log = (folder / ('seed-%08x.log' % run['seed'])).read_text()
            assert run['passed'] and run['exit_code'] == 0
            assert 'Fatal:' not in log and '%Error' not in log
            markers = re.findall(r'^CONTEXT_GRANTS_PASS: (.+)$', log, re.M)
            assert len(markers) == 1
            metrics = {k: int(v) for k, v in re.findall(r'(\w+)=(\d+)', markers[0])}
            assert metrics['ceus'] == 2 and metrics['record_bytes'] == 64
            assert metrics['key_bit_flips'] == 128 and metrics['random_cases'] == 600
            values.append((run['seed'], metrics))
        assert len(values) == 8 and len({seed for seed, _ in values}) == 8
        cohorts[simulator] = values
    assert cohorts['vcs'] == cohorts['verilator'], 'Simulators disagree'
    assert set(p.name for p in (ARCHIVE / 'mutations').iterdir()) == set(MUTATIONS)
    for name, (original, old, new, oracle) in MUTATIONS.items():
        folder = ARCHIVE / 'mutations' / name
        report = json.loads((folder / 'report.json').read_text())
        check_sources(report)
        assert report['passed'] and report['mutation'] == name and report['simulator'] == 'vcs'
        assert len(report['runs']) == 1
        run = report['runs'][0]
        log = (folder / ('seed-%08x.log' % run['seed'])).read_text()
        assert run['passed'] and oracle in log and 'CONTEXT_GRANTS_PASS:' not in log
        assert 'Fatal:' in log or '%Error' in log
        text = (ROOT / original).read_text()
        assert text.count(old) == 1
        assert (folder / Path(original).name).read_text() == text.replace(old, new)
    synthesis = ARCHIVE / 'synthesis'
    for name, sha in json.loads((synthesis / 'source_sha256.json').read_text()).items():
        assert digest(ROOT / name) == sha, name
    assert 'Synthesis was successful. 0 errors' in (synthesis / 'compile.log').read_text()
    yosys = (synthesis / 'yosys.log').read_text()
    assert 'Found and reported 0 problems.' in yosys and 'ERROR:' not in yosys
    report = (synthesis / 'grants.syn.rpt').read_text()
    for port in range(2):
        assert 'State Machine - g_context[%d].ceu|state' % port in report
        assert 'g_context[%d].ceu|u_checker' % port in report
    alms = int(re.search(r'Logic utilization estimate \(in ALMs\)\s*;\s*([\d,]+)', report)[1].replace(',', ''))
    registers = int(re.search(r'Total dedicated logic registers\s*;\s*(\d+)', report)[1])
    print(json.dumps(dict(passed=True, seeds_per_simulator=8,
        requests_per_simulator=sum(m['requests'] for _, m in cohorts['vcs']),
        randomized_cases_per_simulator=4800, semantic_mutations_detected=len(MUTATIONS),
        synthesized_ceu_count=2, synthesis_estimated_alms=alms, synthesis_registers=registers,
        native_hardware_measured=False, board_timing_accepted=False,
        vendor_reset_findings=['RES-10204', 'RES-30134']), indent=2))


if __name__ == '__main__':
    main()
