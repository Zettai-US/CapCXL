#!/usr/bin/env python3
"""Validate native memory control and write completion ordering."""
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
    p.add_argument('--capacity-gib',type=int,choices=(4,8,16,32),default=4)
    args=p.parse_args()
    build=args.build_dir.resolve()
    cases=[('tb_capcxl_memory_control','MEMORY_CONTROL_PASS:', ['rtl/capcxl_cafu_avmm_router.sv']),
           ('tb_capcxl_avmm_write_commit','WRITE_COMMIT_PASS:', ['rtl/mc_top/ddr_mc_top_common_pkg.sv','rtl/mc_top/mc_single_chan_avmm_fsm.sv'])]
    report={'capacity_bytes':args.capacity_gib*2**30,'cases':[], 'source_sha256':{}}
    for top,marker,sources in cases:
        sources += [f'rtl/tb/{top}.sv']
        d=build/top
        binary=compile_top(args.simulator,d,top,sources,['+define+IA780I=1','+define+CAPCXL_TEST_CAPACITY_BITS='+str(30+args.capacity_gib.bit_length()-1)])
        code,out,_=execute([binary],d,d/'run.log',30)
        ok=code==0 and marker in out and 'Fatal:' not in out
        report['cases'].append({'name':top,'passed':ok,'evidence':out})
        report['source_sha256'].update({s:hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in sources})
        print(out,flush=True)
    report['passed']=all(c['passed'] for c in report['cases'])
    (build/'memory-control.json').write_text(json.dumps(report,indent=2)+'\n')
    return int(not report['passed'])
if __name__=='__main__':
    raise SystemExit(main())
