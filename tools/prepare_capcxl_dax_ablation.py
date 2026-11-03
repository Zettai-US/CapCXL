#!/usr/bin/env python3
"""Freeze an opt-in full-protection ablation from the accepted S21 board inputs.

Does not reuse fit databases, approve a SOF, access hardware or disable policy.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
CHANGED = ['rtl/capcxl_sat_interceptor.sv', 'rtl/capcxl_object_pair.sv',
           'rtl/capcxl_object_axi.sv', 'rtl/capcxl_cafu_avmm_router.sv',
           'rtl/capcxl_g5x8x2_top.sv']

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    base = ROOT/'build/board-20261020/board-s21'
    package = ROOT/'build/sof-20261020-windows-s21'
    assembly = json.loads((package/'assembly.json').read_text())
    assert assembly['state'] == 'PACKAGED' and assembly['physical_timing_passed']
    assert assembly['review_sha256'] == sha(package/'acceptance-review.json')
    parent = json.loads((base/'board-build.json').read_text())
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    board = out/'board-s1'; logs = out/'logs-s1'
    board.mkdir(); logs.mkdir()
    # Assembly exported only this QSF's metadata. Every other frozen source
    # must still agree with the accepted parent's inventory.
    for n,h in parent['snapshot_sha256'].items():
        src = base/n
        assert sha(src) == h or n == 'ia780i_golden_top_bbrev1.qsf', n
        dest = board/n; dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dest)
    for n in ['build.tcl','check_backend.py']:
        shutil.copy2(base/n, board/n)
    delta = {}
    for n in CHANGED:
        delta[n] = dict(before=sha(base/n), after=sha(ROOT/n))
        shutil.copy2(ROOT/n, board/n)
    q = board/'ia780i_golden_top_bbrev1.qsf'
    q.write_text(q.read_text().replace(str(base), str(board)) +
                 '\nset_global_assignment -name VERILOG_MACRO "CAPCXL_DAX_ABLATION=1"\n')
    for src in (base.parent/'logs-s21').iterdir():
        if src.suffix in ('.tcl','.py'):
            (logs/src.name).write_text(src.read_text().replace('board-s21','board-s1')
                                      .replace('logs-s21','logs-s1'))
    r = dict(parent)
    for n in ['checks','evidence_sha256','pid','updated_utc']:
        r.pop(n, None)
    r.update(status='PREPARED',stages={},seed=parent['seed'],jobs=8,
             laboratory_only=True,full_signoff=False,hardware_actions=False,
             approved_for_controlled_hardware_test=False,
             experiment='Bit 199: raw DPA, no SAT/context/window/directory lookup; '
                        'HDM, payload geometry, quarantine and DDR retained',
             source_delta=delta,parent_review_sha256=sha(package/'acceptance-review.json'))
    r['snapshot_sha256'] = {str(f.relative_to(board)):sha(f)
                           for f in sorted(board.rglob('*')) if f.is_file()}
    (board/'board-build.json').write_text(json.dumps(r,indent=2)+'\n')
    shutil.copy2(__file__,out/'prepare_capcxl_dax_ablation.py')
    print(board)

if __name__ == '__main__':
    main()
