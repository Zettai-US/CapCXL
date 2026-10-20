#!/usr/bin/env python3
"""Prove interceptor admission/control invariants, with SAT decisions abstracted.

Only the initial sampled reset is assumed. No backend progress is assumed:
the fairness property bounds competing grants, not wall-clock waiting time.
"""

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import sys

from ablate_capcxl_core import INTERCEPTOR, SAT, digest, materialize
from bench_capcxl_core import ROOT, execute


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, required=True)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    report = {"utc": datetime.now(timezone.utc).isoformat(),
              "scope": "depth-1 interceptor control; SAT checker outputs unconstrained, not a policy or read-window proof",
              "read_depth": 1,
              "assumptions": ["rst_n is low at the initial sampled clock"],
              "source_sha256": {s: digest(ROOT / s) for s in ("rtl/capcxl_pkg.sv", SAT, INTERCEPTOR)},
              "tools": {}, "experiments": []}
    for tool, option in (("yosys", "-V"), ("sv2v", "--version")):
        code, output, _ = execute([tool, option], build, build / (tool + "_version.log"), 30)
        if code:
            raise RuntimeError("Cannot run " + tool)
        report["tools"][tool] = output.splitlines()[-1]
    for variant in ("board_frontend", "board_write_priority",
                    "board_early_read_retire", "board_stalled_read_retire"):
        directory = build / variant
        directory.mkdir(parents=True, exist_ok=True)
        overrides = materialize(variant, directory)
        converted = directory / "interceptor.v"
        # Yosys accepts immediate assertions but not their simulation-only
        # else/$fatal action. Preserve the parameter assertion itself in the
        # formal copy; do not remove a property or change production RTL.
        original = overrides.get(INTERCEPTOR, ROOT / INTERCEPTOR).read_text()
        simulation_assert = 'initial assert(MC_SINGLE_BEAT && AXI_STRB_WIDTH == 64) else $fatal(1,"Memory CEU requires the 64-byte board profile");'
        if original.count(simulation_assert) != 1:
            raise RuntimeError('Memory-profile assertion changed; review formal conversion')
        formal_source = directory / 'formal_interceptor.sv'
        normalized = original.replace(simulation_assert,
            'initial assert(MC_SINGLE_BEAT && AXI_STRB_WIDTH == 64);')
        depth_action = '\n    else $fatal(1,"Read window requires a power-of-two board depth in 1..32");'
        if normalized.count(depth_action) != 1:
            raise RuntimeError('Read-depth assertion changed; review formal conversion')
        normalized = normalized.replace(depth_action, ';')
        # Strengthen induction with response ownership invariants. These are
        # asserted (proved from reset), never assumed: arbitrary unreachable
        # initial credits could otherwise survive an unbounded receiver stall.
        ownership = '''
  always @(posedge clk) if (rst_n && MC_SINGLE_BEAT) begin
    assert (!(ip_awvalid && ip_awready) || aw_state == SAT_IDLE ||
            aw_state == SAT_WAIT_RSP || aw_state == SAT_FAULT_RSP);
    assert (!(ip_arvalid && ip_arready) || ar_state == SAT_IDLE ||
            ar_state == SAT_TRANSFER || ar_state == SAT_FAULT_RSP);
    assert (!mc_bready || aw_state == SAT_WAIT_RSP);
    assert (!mc_rready || ar_state == SAT_TRANSFER);
    assert (!ip_bvalid || aw_state == SAT_WAIT_RSP || aw_state == SAT_FAULT_RSP);
    assert (!ip_rvalid || ar_state == SAT_TRANSFER || ar_state == SAT_FAULT_RSP);
    assert (!(mc_bready && ip_bvalid));
    assert (!(mc_rready && ip_rvalid));
    assert (!(ip_rvalid && ar_state == SAT_FAULT_RSP) || ip_rlast == (ar_remaining == 0));
  end
'''
        if normalized.count('endmodule') != 1:
            raise RuntimeError('Unexpected interceptor module structure')
        formal_source.write_text(normalized.replace('endmodule', ownership+'\nendmodule'))
        formal_sat = directory / 'formal_sat.sv'
        sat_source = (ROOT / SAT).read_text()
        cache_action = 'else $fatal(1, "SAT cache size must be a power of two, at most 64");'
        if sat_source.count(cache_action) != 1:
            raise RuntimeError('Cache parameter assertion changed; review formal conversion')
        formal_sat.write_text(sat_source.replace(cache_action, ';'))
        sources = [ROOT / "rtl/capcxl_pkg.sv", formal_sat,
                   formal_source]
        code, output, _ = execute(["sv2v", "-D", "FORMAL", "--exclude=Assert",
                                  "--write=" + str(converted), *sources],
                                 directory, directory / "sv2v.log", 60)
        if code:
            raise RuntimeError("sv2v failed: " + output[-2000:])
        # Remove only the checker instance. Its outputs become anyseq; the
        # actual admission and transaction state machines remain in the proof.
        setup = (f"read_verilog -formal {json.dumps(str(converted))}; "
                 "hierarchy -top capcxl_sat_interceptor -chparam MC_SINGLE_BEAT 1; "
                 "delete capcxl_sat_interceptor/u_sat; "
                 "prep -top capcxl_sat_interceptor -flatten; async2sync; "
                 "setundef -undriven -anyseq; opt_clean; ")
        if variant == "board_frontend":
            proof = "sat -seq 4 -tempinduct -maxsteps 16 -set-assumes -prove-asserts -verify -timeout 30"
            marker = "Induction step proven: SUCCESS!"
        else:
            proof = ("sat -seq 16 -set-assumes -prove-asserts -falsify -timeout 30 "
                     "-show ip_awvalid -show ip_awready -show ip_arvalid -show ip_arready "
                     "-show f_read_bypassed -show mc_prefer_read -show rst_n -dump_vcd counterexample.vcd")
            marker = "SAT proof finished - model found: FAIL!"
        code, output, elapsed = execute(["yosys", "-Q", "-T", "-p", setup + proof],
                                        directory, directory / "proof.log", 300)
        passed = code == 0 and marker in output
        report["experiments"].append({"variant": variant, "expectation_met": passed,
                                      "type": "inductive_proof" if variant == "board_frontend" else "negative_control",
                                      "converted_sha256": digest(converted), "wall_seconds": elapsed,
                                      "exit_code": code, "log": variant + "/proof.log"})
        print(f"{variant}: {'PASS' if passed else 'FAIL'}", flush=True)
        if not passed:
            print(output[-1500:], flush=True)
        if variant == "board_frontend" and passed:
            reach = ("sat -seq 20 -set-assumes -set rst_n 1 -set-at 1 rst_n 0 "
                     "-set-at 2 ip_awvalid 1 -set-at 2 ip_awready 1 -set-at 8 mc_awvalid 1 "
                     "-set-at 14 ip_arvalid 1 -set-at 14 ip_arready 1 -set-at 19 mc_arvalid 1 "
                     "-show ip_awvalid -show ip_awready -show ip_arvalid -show ip_arready "
                     "-show mc_awvalid -show mc_arvalid -show rst_n "
                     "-dump_vcd reachable_traffic.vcd")
            code, output, elapsed = execute(["yosys", "-Q", "-T", "-p", setup + reach],
                                            directory, directory / "reachability.log", 60)
            reached = code == 0 and "SAT solving finished - model found:" in output
            report["experiments"].append({"variant": variant, "type": "nonvacuity_reachability",
                                          "expectation_met": reached, "wall_seconds": elapsed,
                                          "exit_code": code, "log": variant + "/reachability.log"})
            print(f"admitted and forwarded read/write traffic reachable: {reached}", flush=True)
            for old, new in (("aw", "aw"), ("aw", "ar"), ("ar", "aw"), ("ar", "ar")):
                retiring = "aw_retiring" if old == "aw" else "ar_retiring"
                overlap = (
                    "sat -seq 18 -set-assumes -set rst_n 1 -set-at 1 rst_n 0 "
                    f"-set-at 2 ip_{old}valid 1 -set-at 2 ip_{old}ready 1 "
                    f"-set-at 8 mc_{old}valid 1 -set-at 8 mc_{old}ready 1 "
                    # One cycle now transfers the backend response into the
                    # board's response register before upstream retirement.
                    f"-set-at 10 {retiring} 1 -set-at 10 ip_{new}valid 1 "
                    f"-set-at 10 ip_{new}ready 1 -set-at 16 mc_{new}valid 1 "
                    "-show ip_awvalid -show ip_awready -show ip_arvalid -show ip_arready "
                    "-show aw_retiring -show ar_retiring -show aw_state -show ar_state "
                    f"-dump_vcd overlap_{old}_{new}.vcd")
                code, output, elapsed = execute(
                    ["yosys", "-Q", "-T", "-p", setup + overlap], directory,
                    directory / f"overlap_{old}_{new}.log", 60)
                reached = code == 0 and "SAT solving finished - model found:" in output
                report["experiments"].append({"variant": variant, "type": f"overlap_{old}_{new}",
                    "expectation_met": reached, "wall_seconds": elapsed, "exit_code": code,
                    "log": f"{variant}/overlap_{old}_{new}.log"})
                print(f"same-cycle {old}/{new} retirement/admission reachable: {reached}", flush=True)
    report["passed"] = all(e["expectation_met"] for e in report["experiments"])
    (build / "formal.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
