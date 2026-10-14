#!/usr/bin/env python3
"""Real SAT + decoded CEU composition; no board timing or CXL performance claim."""
import argparse, hashlib, json, os, resource, shutil, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def run(cmd,log,timeout):
    def setup():resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    with log.open('w') as f:
        f.write('COMMAND '+repr(list(map(str,cmd)))+'\n');f.flush()
        r=subprocess.run(list(map(str,cmd)),stdout=f,stderr=subprocess.STDOUT,timeout=timeout,preexec_fn=setup)
    return r.returncode,log.read_text()
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--simulator',choices=['verilator','vcs'],default='verilator');p.add_argument('--positive-only',action='store_true');a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
    names=['rtl/capcxl_pkg.sv','rtl/capcxl_auth_batch.sv','rtl/capcxl_access_control.sv','rtl/capcxl_cheri_check.sv','rtl/tb/tb_capcxl_auth_batch.sv']
    original=(ROOT/names[1]).read_text();cases=[('depth'+str(d),d,None) for d in [1,2,4]]
    if not a.positive_only:
        cases += [('ignore-context',4,('req_ctx == context_id &&','1\'b1 &&')),
                  ('ignore-host',4,('req_host == host &&',"1'b1 &&")),
                  ('deny-whole-batch',4,('if (!individual && !decision_allow && count > CW\'(1))',"if (1'b0)"))]
    rows=[]
    for name,depth,mutation in cases:
        d=out/name;d.mkdir(exist_ok=True);text=original
        if mutation:
            assert text.count(mutation[0])==1;text=text.replace(*mutation)
        copy=d/'capcxl_auth_batch.sv';copy.write_text(text)
        sources=[ROOT/n for n in names];sources[1]=copy
        if a.simulator=='verilator':
            binary=d/'obj/Vtb_capcxl_auth_batch'
            cmd=['verilator','--binary','--timing','--assert','-Wno-fatal','-j','4','--top-module','tb_capcxl_auth_batch','--Mdir',d/'obj']
        else:
            binary=d/'simv';cmd=['vcs','-full64','-sverilog','-timescale=1ns/1ps','-top','tb_capcxl_auth_batch','-o',binary,'-Mdir='+str(d/'csrc')]
        rc,log=run(cmd+[f'+define+AUTH_DEPTH={depth}']+sources,d/'compile.log',300)
        assert rc==0,(name,log[-2000:])
        rc,log=run([binary],d/'run.log',30)
        positive=rc==0 and 'AUTH_BATCH_PASS' in log and 'Fatal:' not in log and '%Error' not in log
        # This VCS version returns zero for $fatal. Require the specific oracle
        # diagnostic AND a fatal marker, never an arbitrary tool failure.
        killed='WRONG_DECISION_OR_OWNER' in log and ('Fatal:' in log or '%Error' in log) and 'AUTH_BATCH_PASS' not in log
        passed=killed if mutation else positive
        rows.append(dict(name=name,depth=depth,passed=passed,negative_control=bool(mutation),exit_code=rc,
            candidate_sha256=sha(copy),evidence=[l for l in log.splitlines() if 'AUTH_BATCH_' in l or 'WRONG_DECISION' in l]))
        print(name,'PASS' if passed else 'FAIL',flush=True)
    report=dict(passed=all(r['passed'] for r in rows),simulator=a.simulator,cases=rows,
        source_sha256={n:sha(ROOT/n) for n in names},scope='Standalone authorization composition with real SAT and CEU. HDM bounds modeled in harness. No memory backend, board connection, achieved clock or physical CXL packet coalescing.')
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return int(not report['passed'])
if __name__=='__main__':raise SystemExit(main())
