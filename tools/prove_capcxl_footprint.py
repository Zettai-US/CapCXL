#!/usr/bin/env python3
"""Prove the live request-footprint function equivalent to a saved RTL baseline."""

import argparse
import hashlib
import json
from pathlib import Path
import re

from bench_capcxl_core import ROOT, execute


def wrapper(source, name, split_board=False):
    text = source.read_text()
    typedef = re.search(r"typedef struct packed \{[^}]+\} footprint_t;", text).group()
    function = re.search(r"function automatic footprint_t burst_footprint\(.*?endfunction",
                         text, re.S).group()
    extra = ""
    expression = "burst_footprint(addr, len, size, burst)"
    if split_board:
        selector = re.search(r"localparam bit SPLIT_FOOTPRINT =.*?;", text, re.S).group()
        split_type = re.search(r"typedef struct packed \{[^}]+\} split_t;", text).group()
        split_function = re.search(r"function automatic split_t split_line\(.*?endfunction", text, re.S).group()
        finish_function = re.search(r"function automatic footprint_t finish_line\(.*?endfunction", text, re.S).group()
        extra = "\n".join([selector, "localparam int HALF = PHYS_ADDR_WIDTH/2;",
                            split_type, split_function, finish_function])
        expression = "SPLIT_FOOTPRINT ? finish_line(split_line(addr, len, size, burst)) : " + expression
    return f"""module {name} #(
      parameter AXI_ADDR_WIDTH=52, AXI_LEN_WIDTH=10, AXI_STRB_WIDTH=64,
      parameter MC_SINGLE_BEAT=1, PHYS_ADDR_WIDTH=64
    ) (input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_LEN_WIDTH-1:0] len,
       input [2:0] size, input [1:0] burst, output [2*PHYS_ADDR_WIDTH:0] result);
    {typedef}
    {function}
    {extra}
    assign result = {expression};
    endmodule
    """


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference-interceptor", type=Path, required=True)
    parser.add_argument("--build-dir", type=Path, required=True)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    current = ROOT / "rtl/capcxl_sat_interceptor.sv"
    reference = args.reference_interceptor.resolve()
    miter = """module miter #(
      parameter AXI_ADDR_WIDTH=52, AXI_LEN_WIDTH=10, AXI_STRB_WIDTH=64,
      parameter MC_SINGLE_BEAT=1
    ) (input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_LEN_WIDTH-1:0] len,
       input [2:0] size, input [1:0] burst, output equivalent);
    wire [128:0] before_result, after_result;
    footprint_before #(AXI_ADDR_WIDTH,AXI_LEN_WIDTH,AXI_STRB_WIDTH,MC_SINGLE_BEAT)
      before_dut (addr,len,size,burst,before_result);
    footprint_after #(AXI_ADDR_WIDTH,AXI_LEN_WIDTH,AXI_STRB_WIDTH,MC_SINGLE_BEAT)
      after_dut (addr,len,size,burst,after_result);
    assign equivalent = before_result == after_result;
    endmodule
    """
    before = wrapper(reference, "footprint_before")
    split_board = 'g_board_split_footprint' in current.read_text()
    after = wrapper(current, "footprint_after", split_board)
    # Guard against a vacuous test by deliberately allowing misaligned lines.
    needle = ("(first & PHYS_ADDR_WIDTH'(AXI_STRB_WIDTH-1)) == 0" if split_board else
              "((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0)")
    if needle not in after:
        raise RuntimeError("Cannot create alignment negative control")
    variants = {"current": after, "missing_alignment": after.replace(needle, "1'b1", 1)}
    if split_board:
        carry = "part.low_sum[HALF] ? part.high_increment : {1'b0,part.base[PHYS_ADDR_WIDTH-1:HALF]}"
        assert after.count(carry) == 1
        variants['missing_carry'] = after.replace(carry, "{1'b0,part.base[PHYS_ADDR_WIDTH-1:HALF]}")
    report = {"scope": "combinational equivalence for every binary input, no assumptions",
              "split_board_footprint": split_board,
              "registered_stage_alignment_proved": False,
              "source_sha256": {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in (reference, current)}, "experiments": []}
    configs = [(52,64,1), (64,64,1), (6,64,1), (12,4096,1), (52,1,1),
               (52,128,1), (52,64,0), (52,24,1), (5,64,1)]
    for variant, function in variants.items():
        sv = build / f"{variant}.sv"
        verilog = build / f"{variant}.v"
        sv.write_text(before + function + miter)
        code, output, _ = execute(["sv2v", "--write=" + str(verilog), sv], build,
                                  build / f"{variant}-convert.log", 60)
        if code:
            raise RuntimeError(output)
        for address_width, strobe_width, single in (configs if variant == "current" else configs[:1]):
            name = f"{variant}-a{address_width}-s{strobe_width}-mc{single}"
            setup = (f"read_verilog {json.dumps(str(verilog))}; "
                     f"hierarchy -top miter -chparam AXI_ADDR_WIDTH {address_width} "
                     f"-chparam AXI_STRB_WIDTH {strobe_width} -chparam MC_SINGLE_BEAT {single}; "
                     "prep -top miter -flatten; "
                     "sat -prove equivalent 1 -show-inputs -show-outputs -timeout 60 "
                     + ("-verify" if variant == "current" else "-falsify"))
            code, output, elapsed = execute(["yosys", "-Q", "-T", "-p", setup], build,
                                            build / f"{name}.log", 90)
            marker = ("no model found: SUCCESS!" if variant == "current" else "model found: FAIL!")
            passed = code == 0 and marker in output
            report["experiments"].append(dict(name=name, passed=passed, wall_seconds=elapsed,
                                               log=name + ".log"))
            print(f"{name}: {'PASS' if passed else 'FAIL'}", flush=True)
            if not passed:
                print(output[-1500:], flush=True)
    report["passed"] = all(row["passed"] for row in report["experiments"])
    (build / "equivalence.json").write_text(json.dumps(report, indent=2) + "\n")
    return int(not report["passed"])


if __name__ == "__main__":
    raise SystemExit(main())
