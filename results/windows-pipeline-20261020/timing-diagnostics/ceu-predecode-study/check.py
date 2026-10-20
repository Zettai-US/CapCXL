"""Check the rejected CEU experiment against its immutable source snapshots."""
from pathlib import Path
import csv
import gzip
import hashlib
import json

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
study = json.loads((HERE / 'study.json').read_text())
assert not study['adopted_in_root']
for name, variant in study['variants'].items():
    directory = HERE / name
    for source, expected in variant['source_sha256'].items():
        assert sha(directory / source) == expected
    rows = list(csv.DictReader((directory / 'timing.tsv').open(), delimiter='\t'))
    assert len({row['corner'] for row in rows}) == 5
    assert variant['internal_timing_passed']
    assert all(float(row['slack_ns']) >= 0 and row['has_violation'] == '0' for row in rows)
    for kind, expected in variant['worst'].items():
        assert min((r for r in rows if r['check'] == kind),
                   key=lambda r: float(r['slack_ns'])) == expected
    status = json.loads((directory / 'status.json').read_text())
    assert set(status['stages']) == {'build', 'report'}
    assert all(stage['exit_code'] == 0 for stage in status['stages'].values())

seen = set()
for case in study['simulations']:
    path = HERE / case['report']
    assert sha(path) == case['sha256']
    report = json.loads(path.read_text())
    assert report['passed'] and report['simulator_exit_code'] == 0
    assert report['pipeline_config_read'] and report['guard_boundary_passed']
    assert report['native_memory'] == (case['profile'] == 'native')
    seen.add((case['simulator'], case['profile']))
    assert 'CSR_FABRIC_PASS:' in (path.parent / 'run.log').read_text()
    for name, expected in report['source_sha256'].items():
        source = (HERE / 'predecode/capability_extension_unit.sv'
                  if Path(name).name == 'capability_extension_unit.sv' else ROOT / name)
        assert sha(source) == expected, name
assert seen == {(s, p) for s in ['vcs', 'verilator'] for p in ['native', 'legacy']}

formal = HERE / 'formal'
report = json.loads((formal / 'formal.json').read_text())
assert report['passed'] and len(report['experiments']) == 4
for name, expected in report['source_sha256'].items():
    source = (formal / 'candidate-capability_extension_unit.sv' if '/ceu-predecode-source/' in name
              else formal / 'reference-capability_extension_unit.sv'
              if Path(name).name == 'capability_extension_unit.sv'
              else ROOT / 'rtl' / Path(name).name)
    assert sha(source) == expected
for case in report['experiments']:
    assert case['passed'] and case['exit_code'] == 0
    assert case['oracle'] in gzip.decompress((formal / (case['log'] + '.gz')).read_bytes()).decode()
print(json.dumps(dict(passed=True, adopted_in_root=False, simulations=4,
                     selector_formal_experiments=4, board_timing_accepted=False)))
