#!/usr/bin/env python3
"""Verify the MC input register with a controlled FIFO interface model."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--simulator', choices=['vcs', 'verilator'], default='verilator')
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--headroom', action='store_true')
    args = parser.parse_args()
    build = args.build_dir.resolve()
    sources = ['rtl/mc_top/ddr_mc_top_common_pkg.sv',
               'rtl/mc_top/mc_single_chan_ip2hdm_axi_req_chans.sv',
               'rtl/mc_top/mc_single_chan_cdc_reqfifo_ver2.sv',
               'rtl/tb/tb_capcxl_mc_input_stage.sv']
    top = 'tb_capcxl_mc_headroom' if args.headroom else 'tb_capcxl_mc_input_stage'
    binary = compile_top(args.simulator, build, top, sources, ['+define+IA780I=1'])
    code, output, _ = execute([binary], build, build / 'run.log', 60)
    passed = code == 0 and 'MC_STAGE_PASS:' in output and 'Fatal:' not in output
    if args.headroom:
        passed = passed and 'MC_HEADROOM_PASS:' in output
    report = {'passed': passed, 'simulator': args.simulator,
              'scope': 'Actual CDC wrapper input stage with a controlled FIFO interface model; not a CDC primitive proof',
              'source_sha256': {s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in sources},
              'evidence': [x for x in output.splitlines() if 'MC_STAGE' in x or 'MC_HEADROOM' in x]}
    (build / 'stage.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not passed)

if __name__ == '__main__':
    raise SystemExit(main())
