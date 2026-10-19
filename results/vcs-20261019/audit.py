#!/usr/bin/env python3
"""Offline integrity and semantic checks for the October 19 VCS evidence."""
import hashlib
import json
from pathlib import Path
import re
from collections import Counter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
REMOTE = '/tmp/capcxl-vcs-20261019/'
BUILD = REMOTE + 'build/final/'

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def load(name):
    return json.loads((HERE / name).read_text())

def main():
    report = load('regression.json')
    manifest = load('artifact-sha256.json')
    assert manifest and all(sha(HERE / p) == h for p, h in manifest.items())
    before, after = load('source-before.json'), load('source-after.json')
    assert before == after and report['sources_unchanged'] is True
    assert report['passed'] is True and report['planned_suites'] == len(report['suites']) == 21
    expected = {
        'lam-bad-reattach/run.log': 'LAM_BOUNDARY_WRONG_PA:',
        'csr-disconnected/run.log': 'CAFU response timeout at 1c0008',
        'key-cdc-unsafe/run.log': 'destination validity dropped without its reset',
        **{'permission-cache/' + name + '/run.log': 'SAT_CACHE_WRONG_HIT' for name in
           ('no-invalidation', 'stale-refill', 'ignore-footprint')},
        **{'auth-batch/' + name + '/run.log': 'WRONG_DECISION_OR_OWNER' for name in
           ('ignore-context', 'ignore-host', 'deny-whole-batch')},
    }
    runtime_logs = [HERE / p for p in manifest if p.endswith('.log') and
                    p.rsplit('/', 1)[-1] != 'compile.log' and '/' in p]
    fatals = {str(p.relative_to(HERE)) for p in runtime_logs if 'Fatal:' in p.read_text()}
    assert fatals == set(expected), fatals
    for name, marker in expected.items():
        assert marker in (HERE / name).read_text(), name
    cases = [c for suite in report['suites'] for c in suite['cases']]
    assert len(cases) == 105 and all(c['expectation_met'] is True for c in cases)
    assert sum(c['negative_control'] for c in cases) == report['negative_controls'] == 9
    checked = set()
    def source_check(name, digest):
        if name.startswith(BUILD):
            target = HERE / name[len(BUILD):]
        elif name.startswith(REMOTE):
            target = ROOT / name[len(REMOTE):]
        else:
            target = ROOT / name
        assert target.is_file() and sha(target) == digest, str(target)
        checked.add(str(target))
    def walk(data):
        if isinstance(data, dict):
            for name, digest in data.get('source_sha256', {}).items():
                source_check(name, digest)
            for value in data.values():
                walk(value)
        elif isinstance(data, list):
            for value in data:
                walk(value)
    for suite in report['suites']:
        assert suite['passed'] and suite['exit_code'] == 0
        assert sha(HERE / suite['report']) == suite['report_sha256']
        assert sha(HERE / suite['log']) == suite['log_sha256']
        walk(load(suite['report']))
        tool = suite['command'][1][len(REMOTE):]
        source_check(tool, before[tool])
    for name in ('tools/check_capcxl_vcs_regression.py', 'tools/bench_capcxl_core.py',
                 'tools/check_capcxl_core_correctness.py', 'tools/check_capcxl_mc_backend.py'):
        source_check(name, before[name])
    lam = (HERE / 'lam-boundary/run.log').read_text()
    assert 'LAM_BOUNDARY_PASS: tags=64 stripes=2 alias_checks=8192 denied=896 ' in lam
    assert 'host_translation=behavioral_model native_per_pointer_key_transport=0' in lam
    compiler = [HERE / p for p in manifest if p.endswith('/compile.log')]
    assert all(not re.search(r'^Error-', p.read_text(), re.M) for p in compiler)
    warnings = Counter(re.findall(r'Warning-\[[^\]]+\]', '\n'.join(p.read_text() for p in compiler)))
    print(json.dumps(dict(passed=True, suites=21, reported_cases=105,
        positive_cases=96, expected_negative_controls=9, lam_alias_checks=8192,
        lam_denied_accesses=896, artifacts_verified=len(manifest),
        source_dependencies_verified=len(checked), source_manifest_entries=len(before),
        warning_counts=dict(warnings), all_fatals_are_expected=True,
        scope='Functional RTL and behavioral LAM boundary; no native key transport, '
              'physical DDR/CDC/timing or SOF acceptance.'), indent=2, sort_keys=True))

if __name__ == '__main__':
    main()
