#!/usr/bin/env python3
"""Check board CEU and management pipeline ordering with semantic controls."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir',type=Path,required=True)
    p.add_argument('--simulator',choices=['verilator','vcs'],default='verilator')
    p.add_argument('--mutation',choices=['omit-end-bound','live-top','stale-idle','ignore-byte-mask'])
    a=p.parse_args();out=a.build_dir.resolve();out.mkdir(parents=True,exist_ok=False)
    ceu='rtl/capcxl_cheri_check.sv';router='rtl/capcxl_cafu_avmm_router.sv'
    mutations={
      'omit-end-bound':(ceu,'if (early_reason_q == OK && (end_q > top_q || end_q > ADDRESS_LIMIT))',
                        "if (1'b0)",'CEU_PIPELINE_ORACLE'),
      'live-top':(ceu,'end_q > top_q || end_q > ADDRESS_LIMIT',
                  'end_q > cap_top || end_q > ADDRESS_LIMIT','CEU_PIPELINE_ORACLE'),
      'stale-idle':(router,'wire policy_mutable = memory_pause && memory_idle;',
                    'logic idle_q; always_ff @(posedge clk) idle_q <= memory_idle;\n'
                    '  wire policy_mutable = memory_pause && idle_q;','POLICY_STALE_IDLE'),
      'ignore-byte-mask':(router,'ip_byteenable[byte_index%8];',"1'b1;",'POLICY_BYTE_FORWARD')}
    cases=[('tb_capcxl_cheri_check',ceu,'PASS:'),
           ('tb_capcxl_cheri_pipeline',ceu,'CEU_PIPELINE_PASS'),
           ('tb_capcxl_memory_control',router,'MEMORY_CONTROL_PASS:')]
    if a.mutation:
        src,old,new,oracle=mutations[a.mutation];text=(ROOT/src).read_text();assert text.count(old)==1
        mutated=out/Path(src).name;mutated.write_text(text.replace(old,new))
        cases=[c for c in cases if c[1]==src and c[0]!='tb_capcxl_cheri_check']
    reports=[]
    for top,src,marker in cases:
        sources=[str(mutated) if a.mutation else src,'rtl/tb/'+top+'.sv']
        directory=out/top
        binary=compile_top(a.simulator,directory,top,sources,['+define+CAPCXL_TEST_CAPACITY_BITS=35'])
        code,text,seconds=execute([binary],directory,directory/'run.log',120)
        ok=code==0 and marker in text and 'Fatal:' not in text
        if a.mutation:
            ok=marker not in text and oracle in text and ('Fatal:' in text or 'Error' in text)
        reports.append(dict(top=top,passed=ok,simulator_exit_code=code,seconds=seconds,
          source_sha256={s:hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in sources},
          evidence=[l for l in text.splitlines() if any(w in l for w in ['PASS','Error','Fatal:'])]))
        print(text,flush=True)
    report=dict(passed=all(r['passed'] for r in reports),simulator=a.simulator,
                negative_control=bool(a.mutation),mutation=a.mutation,cases=reports,
                scope='Functional pipeline ordering; no fitted timing or physical board claim')
    (out/'board-pipelines.json').write_text(json.dumps(report,indent=2)+'\n')
    return int(not report['passed'])


if __name__=='__main__':
    raise SystemExit(main())
