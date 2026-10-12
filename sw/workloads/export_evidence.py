#!/usr/bin/env python3
"""Package completed laboratory evidence; never contact or alter the host."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tarfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--root', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
root, output = a.root.resolve(), a.output.resolve()
repo = Path(__file__).resolve().parents[2]
combined = root/'combined-summary'
report = json.loads((combined/'summary.json').read_text())
assert report['complete']
assert hashlib.sha256((combined/'measurements.jsonl').read_bytes()).hexdigest() == report['source_sha256']
assert report['hardware_ceu_comparison'].startswith('NOT MEASURED')
inputs = [('application-matrix-v2', 'application-summary-v2'),
          ('pgas-updates-v1', 'pgas-updates-summary-v1')]
for evidence_name, summary_name in inputs:
    evidence = root/evidence_name
    summary = json.loads((root/summary_name/'summary.json').read_text())
    assert summary['complete'] and json.loads((evidence/'DONE.json').read_text())['passed']
    assert summary['boot'] == report['boot'] and summary['image_rbf_sha256'] == report['image_rbf_sha256']
    assert hashlib.sha256((evidence/'measurements.jsonl').read_bytes()).hexdigest() == summary['source_sha256']
    guards = json.loads((root/summary_name/'hardware-audit.json').read_text())
    assert len(guards) == summary['cases'] and all(g['passed'] for g in guards)

output.mkdir(parents=True, exist_ok=False)
for path in combined.iterdir():
    if path.is_file():
        shutil.copy2(path, output/path.name)
figures = output/'figures'
figures.mkdir()
for path in (combined/'figures').iterdir():
    if path.suffix in ('.pdf', '.svg'):
        shutil.copy2(path, figures/path.name)
assert list(figures.glob('*.pdf')) and list(figures.glob('*.svg'))
audits = output/'audits'
audits.mkdir()
for evidence_name, summary_name in inputs:
    target = audits/evidence_name
    target.mkdir()
    for name in ('summary.json', 'hardware-audit.json'):
        shutil.copy2(root/summary_name/name, target/name)
    for name in ('manifest.json', 'DONE.json', 'runtime-sha256.json', 'environment.json',
                 'compiled-inputs.json', 'benchmark-source-sha256.json'):
        source = root/evidence_name/name
        if source.exists():
            shutil.copy2(source, target/name)

# Complete per-job guards and logs are compact in an archive, while the raw
# measurements remain directly inspectable beside the CSV exports.
with tarfile.open(output/'raw-evidence.tar.gz', 'w:gz') as archive:
    for evidence_name, _ in inputs:
        for path in sorted((root/evidence_name).rglob('*')):
            if path.is_file() and not any(part.endswith('-data') for part in path.parts):
                archive.add(path, arcname=str(path.relative_to(root)), recursive=False)

provenance = output/'provenance'
provenance.mkdir()
for path in (root/'provenance-preview').glob('*.json'):
    shutil.copy2(path, provenance/path.name)
revisions = {'primary': '49c365c', 'changing_put': 'ece0fc0'}
for name, rev in revisions.items():
    revisions[name] = subprocess.check_output(['git', '-C', str(repo), 'rev-parse', rev], text=True).strip()
primary = json.loads((root/'application-matrix-v2/runtime-sha256.json').read_text())
for name in ('run_matrix.py', 'run_guarded.py'):
    source = subprocess.check_output(['git', '-C', str(repo), 'show', revisions['primary']+':sw/workloads/'+name])
    expected = primary['/root/capcxl-workloads-20261012/'+name]
    assert hashlib.sha256(source).hexdigest() == expected
    (provenance/('primary-'+name)).write_bytes(source)
revisions['upstream_source_requirement'] = 'Exact local inputs or archived bundle required; see sw/workloads/baseline-provenance.json. Upstream HEAD alone does not include all Damer inputs.'
revisions['analysis_source_sha256'] = {
    name: hashlib.sha256((repo/'sw/workloads'/name).read_bytes()).hexdigest()
    for name in ('summarize_suite.py', 'combine_summaries.py', 'plot_suite.py',
                 'audit_export.py', 'export_evidence.py')}
(provenance/'source-revisions.json').write_text(json.dumps(revisions, indent=2)+'\n')
windows = {name: dict(
    started_utc=json.loads((root/name/'environment.json').read_text())['utc_start'],
    completed_utc=datetime.datetime.fromtimestamp((root/name/'DONE.json').stat().st_mtime,
                                                 datetime.timezone.utc).isoformat(),
    completion_time_source='DONE.json modification time preserved by rsync -a')
    for name, _ in inputs}
(provenance/'run-windows.json').write_text(json.dumps(windows, indent=2)+'\n')
shutil.copy2(root/'report-plan.json', provenance/'report-plan.json')
validation = root/'functional-validation'
assert json.loads((validation/'dropped-put-oracle.json').read_text())['passed']
for name in ('arvm-unit-v2', 'tigon-cap-negative-v1'):
    assert json.loads((validation/name/'result.json').read_text())['passed']
shutil.copytree(validation, output/'functional-validation',
                ignore=shutil.ignore_patterns('pgas-drop-put-negative'))
print(json.dumps({'output': str(output), 'cases': report['cases'], 'samples': report['samples'],
                  'configurations': report['configurations'], 'boot': report['boot']}))
