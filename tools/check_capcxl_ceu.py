#!/usr/bin/env python3
"""Check CEU shadow writes and metadata behavior during timing changes."""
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
    parser.add_argument('--pipeline-mmio', action='store_true')
    args = parser.parse_args()
    build = args.build_dir.resolve()
    report = {'simulator': args.simulator, 'pipeline_mmio': args.pipeline_mmio,
              'cases': [], 'source_sha256': {}}
    for top, marker in [('tb_capcxl_ceu_shadow_write', 'CEU_SHADOW_PASS:'),
                        ('tb_capcxl_ceu_meta', 'PASS: capcxl_ceu_meta')]:
        sources = ['rtl/capcxl_pkg.sv', 'rtl/capability_extension_unit.sv', f'rtl/tb/{top}.sv']
        directory = build / top
        binary = compile_top(args.simulator, directory, top, sources,
                             ['+define+CAPCXL_PIPELINE_CEU'] if args.pipeline_mmio else [])
        code, output, _ = execute([binary], directory, directory / 'run.log', 60)
        passed = code == 0 and marker in output and 'Fatal:' not in output
        report['cases'].append({'name': top, 'passed': passed,
            'evidence': [line for line in output.splitlines() if marker in line or '[FAIL]' in line]})
        report['source_sha256'].update({s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in sources})
        print(top, 'PASS' if passed else 'FAIL', flush=True)
        if not passed: print(output[-2000:])
    report['passed'] = all(case['passed'] for case in report['cases'])
    (build / 'ceu.json').write_text(json.dumps(report, indent=2) + '\n')
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
