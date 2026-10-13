#!/usr/bin/env python3
"""Collect source-specific permission-cache shell STA, including failed fits."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from characterize_capcxl_sat import read_timing, read_checks, read_final_resources, read_retained_entries

p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--build-dir',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
p.add_argument('--variants',nargs='+',default=['cache0','cache4','cache0-v2','cache4-v2'])
a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
runs=[]
for name in a.variants:
    src=a.build_dir/name;dst=a.output/name;dst.mkdir(exist_ok=True)
    manifest=json.loads((src/'experiment.json').read_text())
    for file,digest in manifest['source_sha256'].items():
        assert hashlib.sha256((src/'sources'/file).read_bytes()).hexdigest()==digest
    assert 'CAPCXL_FIT_COMPLETE' in (src/'fit.log').read_text()
    assert 'CAPCXL_STA_COMPLETE' in (src/'sta.log').read_text()
    timing=read_timing(src/'timing.tsv');checks=read_checks(src/'checks.tsv')
    retained=read_retained_entries(src/'retained_entries.tsv')
    resources=read_final_resources(src/'resources.tsv')
    assert len({x['corner'] for x in timing})==5
    met=not any(x['has_violation'] for x in timing) and all(v>=0 for v in checks['minimum_pulse_or_period_slack_ns'].values())
    runs.append(dict(name=name,**manifest,timing_met=met,
        worst_slack_ns={kind:min(x['slack_ns'] for x in timing if x['check']==kind) for kind in ('setup','hold','recovery','removal')},
        timing=timing,clock_checks=checks,retained=retained,resources=resources))
    for file in src.iterdir():
        if file.is_file() and file.suffix in ('.json','.tsv','.rpt','.sdc','.qsf','.log'):
            shutil.copyfile(file,dst/file.name)
    shutil.copytree(src/'sources',dst/'sources',dirs_exist_ok=True)
    for file in (src/'output_files').glob('*.rpt'):
        folder=dst/'fitter';folder.mkdir(exist_ok=True);shutil.copyfile(file,folder/file.name)
report=dict(evidence_validated=True,runs=runs,
    final_pair_timing_met=all(next(r['timing_met'] for r in runs if r['name']==name) for name in ('cache0-v2','cache4-v2')) if {'cache0-v2','cache4-v2'}<=set(a.variants) else None,
    scope='Isolated 256-entry SAT registered shell; 450 MHz target, one seed, virtual data pins; not full-board timing, CDC or hardware acceptance',
    programmed=False,limitations=['Only one placement seed per source variant','External registered-shell I/O paths excluded; internal paths timed','Existing non-final device-model caveat remains; no full signoff claim'])
(a.output/'characterization.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(dict(evidence_validated=True,final_pair_timing_met=report['final_pair_timing_met'],runs=[dict(name=r['name'],timing_met=r['timing_met'],worst_slack_ns=r['worst_slack_ns'],resources=r['resources']) for r in runs]),indent=2))
