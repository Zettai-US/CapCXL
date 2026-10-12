#!/usr/bin/env python3
"""Check MC response FIFO ownership under independent AXI backpressure."""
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
    parser.add_argument('--response-source', type=Path)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    sources = ['rtl/mc_top/ddr_mc_top_common_pkg.sv',
               str(args.response_source.resolve()) if args.response_source else
               'rtl/mc_top/mc_single_chan_hdm2ip_axi_resp_chans.sv',
               'rtl/tb/tb_capcxl_mc_response.sv']
    binary = compile_top(args.simulator, build, 'tb_capcxl_mc_response', sources,
                         ['+define+IA780I=1'])
    code, output, _ = execute([binary], build, build / 'run.log', 60)
    passed = code == 0 and 'MC_RESPONSE_PASS:' in output and 'Fatal:' not in output
    report = {'passed': passed, 'simulator': args.simulator,
              'source_sha256': {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in [ROOT / s for s in sources]},
              'evidence': [s for s in output.splitlines() if 'MC_RESPONSE_' in s]}
    (build / 'response.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not passed)


if __name__ == '__main__':
    raise SystemExit(main())
