#!/usr/bin/env python3
"""Freeze a lab comparison image from the hardware-accepted SPD snapshot."""
from pathlib import Path
import hashlib,json,shutil,subprocess
ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'build/native-ddr-20261011/iter8-spd-board'
OUT=ROOT/'build/workload-suite-20261012'
BOARD=OUT/'hardware-board'; LOG=OUT/'hardware-logs'
assert not BOARD.exists()
BOARD.mkdir(parents=True); LOG.mkdir()
r=json.loads((BASE/'board-build.json').read_text())
# Copy input inventory only; never copy fitted databases or historical reports.
for rel in r['snapshot_sha256']:
    p=BASE/rel
    q=BOARD/rel;q.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(p,q)
for rel in ('build.tcl','check_backend.py'):
    shutil.copy2(BASE/rel,BOARD/rel)
changed={}
for rel in ('rtl/capcxl_sat_interceptor.sv','rtl/capcxl_cafu_avmm_router.sv'):
    changed[rel]={'before':hashlib.sha256((BASE/rel).read_bytes()).hexdigest(),
                  'after':hashlib.sha256((ROOT/rel).read_bytes()).hexdigest()}
    shutil.copy2(ROOT/rel,BOARD/rel)
q=BOARD/'ia780i_golden_top_bbrev1.qsf'
q.write_text(q.read_text().replace(str(BASE),str(BOARD))+'\nset_global_assignment -name VERILOG_MACRO "CAPCXL_CEU_ABLATION=1"\n')
r.update(status='PREPARED',stages={},seed=10,jobs=8,lab_ceu_switch=True,
         parent_accepted_image_sha256='6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668',
         source_delta=changed,
         experiment='Same fitted image; CEU on/off at cap bit198; SAT/HDM retained; resets enabled')
# Audit results from the parent image are not results for this new snapshot.
for field in ('checks', 'evidence_sha256', 'pid', 'updated_utc'):
    r.pop(field, None)
r['snapshot_sha256']={str(p.relative_to(BOARD)):hashlib.sha256(p.read_bytes()).hexdigest() for p in BOARD.rglob('*') if p.is_file()}
(BOARD/'board-build.json').write_text(json.dumps(r,indent=2)+'\n')
for p in (BASE.parent/'iter8-spd-logs').iterdir():
    if p.suffix not in ('.py','.tcl'):continue
    s=p.read_text().replace('iter8-spd-board','hardware-board').replace('iter8-spd-logs','hardware-logs')
    (LOG/p.name).write_text(s)
(OUT/'hardware-preparation.json').write_text(json.dumps({'baseline':str(BASE),'delta':changed,'board':str(BOARD)},indent=2)+'\n')
print(BOARD)
