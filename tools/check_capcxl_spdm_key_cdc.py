#!/usr/bin/env python3
"""Exercise the SPDM key mailbox and actual CEU with independent clocks."""
import argparse
import hashlib
import json
from pathlib import Path

from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--simulator', choices=['verilator', 'vcs'], default='verilator')
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--negative-control', action='store_true')
    args = parser.parse_args()
    build = args.build_dir.resolve()
    sources = ['rtl/capcxl_pkg.sv', 'rtl/capcxl_reset_sync.sv',
               'rtl/capcxl_spdm_key_cdc.sv', 'rtl/capability_extension_unit.sv',
               'rtl/tb/tb_capcxl_spdm_key_cdc.sv']
    binary = compile_top(args.simulator, build, 'tb_capcxl_spdm_key_cdc', sources,
                         ['+define+CDC_UNSAFE_DIRECT'] if args.negative_control else [])
    code, output, _ = execute([binary], build, build / 'run.log', 120)
    passed = code == 0 and 'SPDM_KEY_CDC_PASS:' in output and 'Fatal:' not in output
    expectation_met = ((code != 0 or 'Fatal:' in output) and 'SPDM_KEY_CDC_PASS:' not in output and
                       any(marker in output for marker in ('torn/stale key', 'validity dropped', 'wrong key', 'cancelled key', 'without destination clock'))) if args.negative_control else passed
    report = dict(passed=passed, expectation_met=expectation_met,
                  negative_control=args.negative_control, simulator=args.simulator,
                  simulator_exit_code=code,
                  source_sha256={s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in sources},
                  evidence=[line for line in output.splitlines() if 'SPDM_KEY_CDC_' in line],
                  scope='Actual mailbox and CEU, independent digital clocks; source follows SPDM held-key contract. Physical metastability and bus-delay checks require Quartus.')
    (build / 'key-cdc.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not expectation_met)


if __name__ == '__main__':
    raise SystemExit(main())
