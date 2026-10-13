#!/usr/bin/env python3
"""Cross-check current cache RTL evidence and its physical source snapshots."""
import hashlib
import json
from pathlib import Path
import re

ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'results/permission-cache-20261013/rtl'
used={}
def read(path):
    raw=path.read_bytes();used[str(path.relative_to(ROOT))]=hashlib.sha256(raw).hexdigest()
    return json.loads(raw)

native=[]
for name in ('native0-v2-verilator','native4-v2-verilator','native4-v2-vcs','window16-v2-verilator'):
    record=read(BASE/name/'backend.json')
    assert record['passed'] and record['native_memory'] and not record['ceu_ablation']
    for path,digest in record['source_sha256'].items():
        if '/rtl/' in path:
            source=ROOT/'rtl'/path.split('/rtl/',1)[1]
            assert hashlib.sha256(source.read_bytes()).hexdigest()==digest
    if name.startswith('native4'):
        native.append(record)
        counts=[dict((k,int(v)) for k,v in re.findall(r'(\w+)=(\d+)',s)) for s in record['evidence'] if s.startswith('MC_BACKEND_CACHE:')]
        assert len(counts)==2
        for row in counts:
            assert row['allowed_hits']>0 and row['allowed_misses']>0
            assert row['hit_policy_cycles']==3*row['allowed_hits']
            assert row['miss_policy_cycles']==4*row['allowed_misses']
assert sorted(native[0]['evidence'])==sorted(native[1]['evidence'])
for simulator in ('verilator','vcs'):
    base=BASE/f'unit-v2-{simulator}'
    record=read(base/'permission-cache.json')
    assert record['passed'] and len(record['cases'])==5
    assert sum(c['negative_control'] for c in record['cases'])==3
    for case in record['cases']:
        assert case['passed']
        source=base/case['name']/'capcxl_access_control.sv'
        assert hashlib.sha256(source.read_bytes()).hexdigest()==next(v for k,v in case['source_sha256'].items() if k.endswith('/capcxl_access_control.sv'))
        if not case['negative_control']:
            assert source.read_bytes()==(ROOT/'rtl/capcxl_access_control.sv').read_bytes()
        if case['name']=='enabled':assert any('hit_cycles=1 miss_cycles=4' in x for x in case['evidence'])
physical=read(BASE/'timing/characterization.json')
assert physical['evidence_validated'] and physical['final_pair_timing_met']
for run in physical['runs']:
    if run['name'].endswith('-v2'):
        assert run['timing_met'] and run['retained']['distinct_entries']==256
        assert run['source_sha256']['capcxl_access_control.sv']==hashlib.sha256((ROOT/'rtl/capcxl_access_control.sv').read_bytes()).hexdigest()
        for name,digest in run['source_sha256'].items():
            assert hashlib.sha256((BASE/'timing'/run['name']/'sources'/name).read_bytes()).hexdigest()==digest
report=dict(passed=True,current_rtl_matches_reports=True,cross_simulator_native_evidence_equal=True,
    standalone_hit_miss_cycles=[1,4],integrated_allowed_policy_hit_miss_cycles=[3,4],
    current_pair_450mhz_shell_timing_met=True,source_sha256=used,
    not_established=['Full-board timing/CDC','Workload hit rate','Hardware cache performance','Spatial segment-descriptor reuse'])
(BASE/'independent-audit.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
