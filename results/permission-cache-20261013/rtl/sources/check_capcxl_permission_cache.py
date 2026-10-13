#!/usr/bin/env python3
"""Check SAT cache decisions, invalidation and deliberate unsafe mutations."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir', type=Path, required=True)
    p.add_argument('--simulator', choices=('verilator', 'vcs'), default='verilator')
    a = p.parse_args()
    root = a.build_dir.resolve()
    source = ROOT/'rtl/capcxl_access_control.sv'
    original = source.read_text()
    cases = [('disabled', 0, None), ('enabled', 4, None),
        ('no-invalidation', 4, ("if (changing_policy) begin\n          valid_q <= '0;",
                              "if (changing_policy) begin\n          valid_q <= valid_q;")),
        ('stale-refill', 4, ('result_consumed && result_allowed && fill_allowed_q',
                            'result_consumed && result_allowed')),
        ('ignore-footprint', 4, ('keys[query_index] == {mem_req_addr, mem_req_end, mem_req_host_id, mem_req_type}',
          'keys[query_index].addr == mem_req_addr && keys[query_index].host_id == mem_req_host_id && keys[query_index].req_type == mem_req_type'))]
    rows = []
    for name, entries, mutation in cases:
        build = root/name
        build.mkdir(parents=True, exist_ok=True)
        candidate = original
        if mutation:
            assert original.count(mutation[0]) == 1
            candidate = original.replace(*mutation)
        snapshot = build/'capcxl_access_control.sv'
        snapshot.write_text(candidate)
        sources = ['rtl/capcxl_pkg.sv', str(snapshot), 'rtl/tb/tb_capcxl_permission_cache.sv']
        binary = compile_top(a.simulator, build, 'tb_capcxl_permission_cache', sources,
                             [f'+define+SAT_CACHE_ENTRIES={entries}'])
        rc, output, _ = execute([binary], build, build/'run.log', 30)
        positive = rc == 0 and 'SAT_PERMISSION_CACHE_PASS ' in output and 'Fatal' not in output
        killed = 'SAT_CACHE_WRONG_HIT' in output and 'SAT_PERMISSION_CACHE_PASS ' not in output
        passed = killed if mutation else positive
        rows.append(dict(name=name,entries=entries,passed=passed,negative_control=bool(mutation),
            source_sha256={str(s):hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in sources},
            simulator_exit_code=rc,evidence=[s for s in output.splitlines() if 'SAT_' in s]))
        print(name, 'PASS' if passed else 'FAIL', flush=True)
    report = dict(passed=all(r['passed'] for r in rows),simulator=a.simulator,cases=rows,
        scope='Positive SAT decisions only; standalone cycle counts exclude CEU/HDM and backend service')
    (root/'permission-cache.json').write_text(json.dumps(report,indent=2)+'\n')
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
