#!/usr/bin/env python3
"""Run directed DUT correctness probes; any reproduced defect returns status 1."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import shutil
import sys

from bench_capcxl_core import ROOT, SOURCES, execute


CASES = ["latency_trace", "read_boundary", "write_boundary", "denied_read_burst",
         "denied_write", "concurrent_owner", "footprint_matrix", "concurrent_matrix",
         "host_snapshot", "response_ownership", "denied_recovery", "backend_backpressure",
         "late_write_data", "admission_fairness", "retire_admission", "random_policy", "quiesced_revocation"]


def applicable_cases(mc_frontend, latency_trace=True):
    return [case for case in CASES if not
            (case == "latency_trace" and (mc_frontend or not latency_trace)) and not
            (case == "response_ownership" and mc_frontend) and not
            (case in ("admission_fairness", "retire_admission") and not mc_frontend)]


def compile_top(simulator, build, top, source_names, defines=()):
    build.mkdir(parents=True, exist_ok=True)
    sources = [ROOT / source for source in source_names]
    if simulator == "vcs":
        binary = build / "simv"
        command = ["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps",
                   "+define+BENCH_MODE=1", "-top", top, "-o", binary,
                   "-Mdir=" + str(build / "csrc"), *sources]
    else:
        binary = build / "obj" / ("V" + top)
        command = ["verilator", "--binary", "--timing", "--assert", "-j", "4",
                   "-Wall", "-Wno-fatal", "+define+BENCH_MODE=1", "--top-module", top,
                   "--Mdir", build / "obj", *sources]
    command.extend(defines)
    print(f"Compiling {top} with {simulator}", flush=True)
    code, output, _ = execute(command, build, build / "compile.log", 300)
    if code or not binary.exists():
        raise RuntimeError(f"Compile failed: {build / 'compile.log'}\n{output[-6000:]}")
    return binary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", choices=["vcs", "verilator"], default="verilator")
    parser.add_argument("--build-dir", type=Path, default=ROOT / "build" / "core-correctness")
    parser.add_argument("--mc-frontend", action="store_true",
                        help="Use the board's actual single-cache-line mc_top request frontend")
    parser.add_argument("--random-seeds", nargs="+", type=lambda value: int(value, 0), default=[1],
                        help="Nonzero 32-bit seeds for the reproducible random_policy case")
    args = parser.parse_args()
    if any(seed <= 0 or seed > 0xffffffff for seed in args.random_seeds):
        parser.error("Random seeds must be nonzero 32-bit integers")
    if len(set(args.random_seeds)) != len(args.random_seeds):
        parser.error("Random seeds must be unique")
    if not shutil.which(args.simulator):
        parser.error(f"{args.simulator} is not on PATH")
    build = args.build_dir.resolve()
    source_names = SOURCES + ["rtl/tb/tb_capcxl_core_correctness.sv"]
    if args.mc_frontend:
        source_names = ["rtl/mc_top/ddr_mc_top_common_pkg.sv",
                        "rtl/mc_top/mc_single_chan_ip2hdm_axi_req_chans.sv"] + source_names
    binary = compile_top(args.simulator, build, "tb_capcxl_core_correctness", source_names,
                         ["+define+BENCH_MC_FRONTEND"] if args.mc_frontend else [])
    unit_sources = ["rtl/capcxl_pkg.sv", "rtl/capcxl_access_control.sv",
                    "rtl/tb/tb_capcxl_access_control.sv"]
    unit_binary = compile_top(args.simulator, build / "sat_unit",
                              "tb_capcxl_access_control", unit_sources,
                              ["+define+SAT_PIPELINED_COMPARE"] if args.mc_frontend else [])
    report = {"simulator": args.simulator, "mc_frontend": args.mc_frontend,
              "random_seeds": args.random_seeds,
              "utc": datetime.now(timezone.utc).isoformat(),
              "source_sha256": {source: hashlib.sha256((ROOT / source).read_bytes()).hexdigest()
                                for source in sorted(set(source_names + unit_sources))}, "cases": []}
    unit_log = build / "sat_unit" / "run.log"
    code, output, _ = execute([unit_binary], unit_log.parent, unit_log, 60)
    passed = code == 0 and "Fatal:" not in output and "tb_capcxl_access_control: PASS" in output
    report["cases"].append({"name": "sat_unit", "passed": passed, "simulator_exit_code": code,
                            "log": str(unit_log.relative_to(build)),
                            "evidence": [line for line in output.splitlines()
                                         if "[FAIL]" in line or "tb_capcxl_access_control:" in line]})
    print(f"{'PASS' if passed else 'FAIL'} sat_unit", flush=True)
    # Board mode serializes both directions; the dual-outstanding response
    # test and the SRAM-specific latency trace apply only to ordinary AXI mode.
    cases = applicable_cases(args.mc_frontend)
    profiles = [(case, stalled, seed) for case in cases
                for seed in (args.random_seeds if case == "random_policy" else [None])
                for stalled in ([False] if case == "latency_trace" else [False, True])]
    for case, stalled, seed in profiles:
        name = case + (f"_seed{seed:08x}" if seed is not None else "") + ("_stalled" if stalled else "")
        log = build / (name + ".log")
        command = [binary, "+EXTERNAL_DRIVER", "+AUDIT_CASE=" + case]
        if seed is not None:
            command.append(f"+AUDIT_SEED={seed:08x}")
        if stalled:
            command.append("+STALL")
        code, output, _ = execute(command,
                                   build, log, 60)
        passed = code == 0 and "Fatal:" not in output and f"AUDIT_PASS: {case}" in output
        evidence = [line for line in output.splitlines()
                    if "AUDIT_FAIL:" in line or line.startswith(("AUDIT_TRACE:", "AUDIT_INTERVAL:", "AUDIT_RANDOM:"))]
        report["cases"].append({"name": name, "passed": passed, "simulator_exit_code": code,
                                "log": log.name, "evidence": evidence})
        print(f"{'PASS' if passed else 'FAIL'} {name}", flush=True)
        for line in evidence:
            print("  " + line, flush=True)
    (build / "correctness.json").write_text(json.dumps(report, indent=2) + "\n")
    return int(any(not case["passed"] for case in report["cases"]))


if __name__ == "__main__":
    sys.exit(main())
