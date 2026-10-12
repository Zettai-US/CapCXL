#!/usr/bin/env python3
"""Prove the split SAT predicates equivalent to the original full comparisons.

This proves all binary request and entry values for one arbitrary SAT entry.
Pipeline sequencing and acceptance snapshots are checked by the RTL tests.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

from bench_capcxl_core import ROOT, execute


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    source = ROOT / 'rtl/capcxl_access_control.sv'
    rtl = source.read_text()
    typedef = re.search(r'typedef struct packed \{[^}]+\} partial_compare_t;', rtl).group()
    range_expr = re.search(r'wire partial_range_valid =.*?;', rtl, re.S).group()
    combine = re.search(r'  always_comb begin.*?\n  end', rtl, re.S).group()
    stage = rtl.split('if (PIPELINE_COMPARE) begin', 1)[1].split('partial_valid_q <=', 1)[0]
    stage = re.sub(r'(?m)^(\s*(?:partial_q\[i\]\.\w+|request_\w+))\s*<=', r'\1 =', stage)
    original_match = re.findall(r'\bmatch_q\[i\]\s*<=\s*(.*?);', rtl, re.S)[-1]
    original_allow = re.findall(r'\ballow_q\[i\]\s*<=\s*(.*?);', rtl, re.S)[-1]
    header = '''module miter(
      input [63:0] mem_req_addr, base,
      input [64:0] mem_req_end, region_limit,
      input [15:0] mem_req_host_id, host,
      input [2:0] mem_req_type, permissions,
      input entry_valid, output equivalent);
    localparam PHYS_ADDR_WIDTH=64, COMPARE_HALF=32, SAT_TABLE_DEPTH=1;
    localparam [64:0] ADDRESS_SPACE_END = {1'b1,64'b0};
    wire [63:0] sat_dcd_region_base [1];
    wire [64:0] sat_dcd_region_limit [1];
    wire [15:0] sat_host_id [1];
    wire [2:0] sat_permissions [1];
    wire sat_valid [1];
    assign sat_dcd_region_base[0]=base;
    assign sat_dcd_region_limit[0]=region_limit;
    assign sat_host_id[0]=host;
    assign sat_permissions[0]=permissions;
    assign sat_valid[0]=entry_valid;
    wire request_range_valid = mem_req_end > {1'b0,mem_req_addr} && mem_req_end <= ADDRESS_SPACE_END;
    logic request_hi_gt_q, request_hi_eq_q, request_lo_gt_q, request_end_in_space_q;
    logic [0:0] partial_match;
    ''' + typedef + '\npartial_compare_t partial_q [1];\n' + range_expr + '\n'
    tail = f'''wire original_match = {original_match.replace('[i]', '[0]')};
    wire original_allow = {original_allow.replace('[i]', '[0]')};
    assign equivalent = (partial_match[0] == original_match) &&
      ((partial_match[0] && partial_q[0].permitted) == original_allow);
    endmodule
    '''
    report = {'scope': __doc__, 'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
              'assumptions': [], 'experiments': []}
    for name, predicates in [('current', stage), ('exclusive_lower_bound',
            stage.replace('mem_req_addr[COMPARE_HALF-1:0] >=', 'mem_req_addr[COMPARE_HALF-1:0] >', 1))]:
        sv = build / (name + '.sv')
        verilog = build / (name + '.v')
        sv.write_text(header + 'always_comb begin\n' + predicates + '\nend\n' + combine + '\n' + tail)
        code, output, _ = execute(['sv2v', '--write=' + str(verilog), sv], build,
                                  build / (name + '-convert.log'), 60)
        if code: raise RuntimeError(output)
        command = (f'read_verilog {json.dumps(str(verilog))}; prep -top miter; '
                   'sat -prove equivalent 1 -show-inputs -show-outputs -timeout 60 ' +
                   ('-verify' if name == 'current' else '-falsify'))
        code, output, elapsed = execute(['yosys', '-Q', '-T', '-p', command], build,
                                        build / (name + '.log'), 90)
        marker = 'no model found: SUCCESS!' if name == 'current' else 'model found: FAIL!'
        passed = code == 0 and marker in output
        report['experiments'].append(dict(name=name, passed=passed, wall_seconds=elapsed))
        print(name, 'PASS' if passed else 'FAIL', flush=True)
        if not passed: print(output[-1500:])
    report['passed'] = all(row['passed'] for row in report['experiments'])
    (build / 'equivalence.json').write_text(json.dumps(report, indent=2) + '\n')
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
