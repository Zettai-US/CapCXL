#!/usr/bin/env python3
"""Check asynchronous assertion and unchanged release timing of reset leaves."""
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
    args = parser.parse_args()
    build = args.build_dir.resolve()
    sources = ['rtl/capcxl_reset_sync.sv', 'rtl/tb/tb_capcxl_reset_sync.sv']
    binary = compile_top(args.simulator, build, 'tb_capcxl_reset_sync', sources)
    code, output, _ = execute([binary], build, build / 'run.log', 60)
    passed = code == 0 and 'RESET_PASS:' in output and 'Fatal:' not in output
    report = {'passed': passed, 'simulator': args.simulator,
              'source_sha256': {s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in sources},
              'evidence': [line for line in output.splitlines() if 'RESET_' in line]}
    (build / 'reset.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not passed)


if __name__ == '__main__':
    raise SystemExit(main())
