#!/usr/bin/env python3
"""Reproducible, build-local SAT ablations; never disable production protection."""

import argparse
from datetime import datetime, timezone
import difflib
import hashlib
import json
from pathlib import Path
import sys

from bench_capcxl_core import ROOT, SOURCES, execute, json_records
from check_capcxl_core_correctness import applicable_cases


SAT = "rtl/capcxl_access_control.sv"
INTERCEPTOR = "rtl/capcxl_sat_interceptor.sv"
BENCH = "rtl/tb/tb_capcxl_core_bench.sv"
AUDIT = "rtl/tb/tb_capcxl_core_correctness.sv"
STREAM = "rtl/tb/tb_capcxl_core_stream.sv"
MC = ["rtl/mc_top/ddr_mc_top_common_pkg.sv",
      "rtl/mc_top/mc_single_chan_ip2hdm_axi_req_chans.sv"]

# Each mutation removes one property. Exact match counts make source drift fail
# visibly instead of silently benchmarking the original or an unintended mutant.
VARIANTS = {
    "full_sat": ([], None),
    "no_bank_register": ([(SAT,
        """        for (int bank = 0; bank < SAT_BANK_COUNT; bank++) begin
          bank_hit_q[bank] <=
            |match_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
          bank_allow_q[bank] <=
            |allow_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
        end
        bank_valid_q    <= 1'b1;""",
        """        result_hit_q <= |match_q;
        result_allow_q <= |allow_q;
        result_valid_q <= 1'b1;""", 1)], None),
    "no_host_check": ([(SAT,
        "(sat_host_id[i] == mem_req_host_id ||", "(1'b1 ||", 3)], "host_snapshot"),
    "start_address_only": ([(SAT, "mem_req_end <= sat_dcd_region_limit[i]",
        "{1'b0, mem_req_addr} < sat_dcd_region_limit[i]", 2),
        (SAT, "partial_q[i].end_hi_lt <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF]",
         "partial_q[i].end_hi_lt <= {1'b0, mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF]}", 1),
        (SAT, "partial_q[i].end_hi_eq <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF]",
         "partial_q[i].end_hi_eq <= {1'b0, mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF]}", 1),
        (SAT, "partial_q[i].end_lo_le <= mem_req_end[COMPARE_HALF-1:0] <=",
         "partial_q[i].end_lo_le <= mem_req_addr[COMPARE_HALF-1:0] <", 1)], "read_boundary"),
    "no_region_check": ([(SAT, "mem_req_addr >= sat_dcd_region_base[i]", "1'b1", 2),
        (SAT, "mem_req_end <= sat_dcd_region_limit[i]", "1'b1", 2),
        (SAT, "sat_dcd_region_limit[i] <= ADDRESS_SPACE_END", "1'b1", 3),
        (SAT, "(partial_q[i].base_hi_gt || (partial_q[i].base_hi_eq && partial_q[i].base_lo_ge))",
         "1'b1", 1),
        (SAT, "(partial_q[i].end_hi_lt || (partial_q[i].end_hi_eq && partial_q[i].end_lo_le))",
         "1'b1", 1)], "read_boundary"),
    "no_permission_check": ([(SAT,
        "((mem_req_type & sat_permissions[i]) == mem_req_type)", "1'b1", 2)],
        "concurrent_matrix"),
    "live_lookup_owner": ([(INTERCEPTOR, "if (sat_busy && sat_owner_wr)",
        "if (sat_busy && sat_arb_wr)", 1),
        (INTERCEPTOR, "if (sat_busy && !sat_owner_wr)",
         "if (sat_busy && !sat_arb_wr)", 1)], "concurrent_owner"),
    "live_host_id": ([(INTERCEPTOR,
        "sat_req_host_id = sat_arb_wr ? aw_host_buf : ar_host_buf;",
        "sat_req_host_id = host_id;", 1)], "host_snapshot"),
    "early_error_rlast": ([(INTERCEPTOR,
        "(ar_state == SAT_FAULT_RSP) ? (ar_remaining == 0) : mc_rlast",
        "(ar_state == SAT_FAULT_RSP) ? 1'b1 : mc_rlast", 1)], "denied_read_burst"),
    "no_denied_write_drain": ([(INTERCEPTOR, "aw_state <= SAT_FAULT_DRAIN;",
        "aw_state <= SAT_FAULT_RSP;", 1)], "denied_write"),
    "early_read_release": ([(INTERCEPTOR,
        "if (mc_arready)\n            ar_state <= READ_PIPELINE ? SAT_IDLE : SAT_TRANSFER;",
        "if (mc_arready)\n            ar_state <= SAT_IDLE;", 1),
        (INTERCEPTOR, "(ar_state == SAT_TRANSFER && mc_rvalid)", "mc_rvalid", 1),
        (INTERCEPTOR, "(ar_state == SAT_TRANSFER) && ip_rready", "ip_rready", 1)],
        "response_ownership"),
    "no_shape_check": ([(INTERCEPTOR, "burst_footprint.limit = legal ? limit : '0;",
        "burst_footprint.limit = limit;", 1)], "footprint_matrix"),
    "board_frontend": ([], None),
    "board_early_read_retire": ([(INTERCEPTOR,
        "assign ar_retiring = ip_rvalid && ip_rready && ip_rlast;",
        "assign ar_retiring = ip_rvalid && ip_rready;", 1)], "retire_admission"),
    "board_stalled_read_retire": ([(INTERCEPTOR,
        "assign ar_retiring = ip_rvalid && ip_rready && ip_rlast;",
        "assign ar_retiring = ip_rvalid && ip_rlast;", 1)], "retire_admission"),
    "board_write_priority": ([(INTERCEPTOR, "(!ip_arvalid || !mc_prefer_read)", "1'b1", 1),
                              (INTERCEPTOR, "(!ip_awvalid || mc_prefer_read)", "!ip_awvalid", 1)],
                             "admission_fairness"),
    "board_without_adapter": ([(BENCH, ".MC_SINGLE_BEAT(MC_FRONTEND)",
        ".MC_SINGLE_BEAT(1'b0)", 1)], "late_write_data"),
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def materialize(name, directory):
    overrides = {}
    patches = []
    for source, old, new, expected in VARIANTS[name][0]:
        original = (ROOT / source).read_text()
        current = overrides.get(source, original)
        actual = current.count(old)
        if actual != expected:
            raise ValueError(f"{name}: {source}: expected {expected} matches, found {actual}")
        overrides[source] = current.replace(old, new)
    paths = {}
    for source, content in overrides.items():
        destination = directory / "mutant" / source
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(content)
        paths[source] = destination
        patches.extend(difflib.unified_diff((ROOT / source).read_text().splitlines(True),
                       content.splitlines(True), fromfile=source, tofile=name + "/" + source))
    (directory / "mutation.diff").write_text("".join(patches))
    return paths


def compile_binary(simulator, directory, top, mode, overrides, mc=False):
    directory.mkdir(parents=True, exist_ok=True)
    names = (MC if mc else []) + SOURCES + ([AUDIT] if top.endswith("correctness") else [])
    if top.endswith("stream"):
        names.append(STREAM)
    sources = [overrides.get(name, ROOT / name) for name in names]
    defines = [f"+define+BENCH_MODE={mode}"] + (["+define+BENCH_MC_FRONTEND"] if mc else [])
    if simulator == "vcs":
        binary = directory / "simv"
        command = ["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps",
                   "-top", top, "-o", binary, "-Mdir=" + str(directory / "csrc")]
    else:
        binary = directory / "obj" / ("V" + top)
        command = ["verilator", "--binary", "--timing", "--assert", "-j", "4",
                   "-Wall", "-Wno-fatal", "--top-module", top, "--Mdir", directory / "obj"]
    code, output, _ = execute(command + defines + sources, directory, directory / "compile.log", 600)
    if code or not binary.exists():
        raise RuntimeError(f"Compile failed: {directory}/compile.log\n{output[-4000:]}")
    return binary, {name: digest(path) for name, path in zip(names, sources)}


def run_case(binary, directory, case, stalled):
    label = case + ("_stalled" if stalled else "")
    command = [binary, "+EXTERNAL_DRIVER", "+AUDIT_CASE=" + case]
    if stalled:
        command.append("+STALL")
    code, output, elapsed = execute(command, directory, directory / (label + ".log"), 60)
    # VCS can return zero for $fatal: a positive completion marker is mandatory.
    passed = code == 0 and "Fatal:" not in output and f"AUDIT_PASS: {case}" in output
    failure_markers = ("AUDIT_FAIL:", "BENCH_TIMEOUT:", "BENCH_PROTOCOL:",
                       "BENCH_DATA:", "BENCH_WRITE:", "BENCH_READ:", "BENCH_COUNTER:")
    evidence = [line.strip() for line in output.splitlines()
                if any(marker in line for marker in failure_markers)]
    return {"name": label, "passed": passed, "exit_code": code, "wall_seconds": elapsed,
            "failure_detected": not passed and bool(evidence), "evidence": evidence,
            "log": str((directory / (label + ".log")).name)}


def run_performance(simulator, build, name, mode, overrides):
    directory = build / name / "performance"
    binary, hashes = compile_binary(simulator, directory, "tb_capcxl_core_bench", mode, overrides)
    rows = []
    profiles = [(beats, count, []) for beats in (1, 16, 64) for count in (128, 512)]
    profiles += [(1, 512, ["+RANDOM_ADDR"]), (16, 512, ["+STALL"])]
    for beats, count, flags in profiles:
        label = f"b{beats}_n{count}" + "".join(flags).replace("+", "_")
        code, output, _ = execute([binary, f"+BEATS={beats}", f"+COUNT={count}", *flags],
                                 directory, directory / (label + ".log"), 60)
        if code or "Fatal:" in output or "BENCH_PASS:" not in output:
            raise RuntimeError(f"Performance data check failed: {name}/{label}")
        measured = json_records(output, "BENCH_RESULT ")
        if len(measured) != 2:
            raise RuntimeError(f"Missing read/write records: {name}/{label}")
        for row in measured:
            if row["payload_bytes"] != beats * count * 64 or row["duration_ns"] <= 0:
                raise RuntimeError("Invalid measurement denominator or byte count")
            if abs(row["gb_s"] - row["payload_bytes"] / row["duration_ns"]) > 0.000001:
                raise RuntimeError("Throughput disagrees with bytes / simulated time")
            row.update(variant=name, log=f"{name}/performance/{label}.log")
        rows.extend(measured)
    controls = []
    for flag, marker in [("+BLOCK_BACKEND", "BENCH_TIMEOUT:"),
                         ("+CORRUPT_READ", "BENCH_DATA:")]:
        log = directory / (flag[1:].lower() + ".log")
        code, output, _ = execute([binary, "+BEATS=1", "+COUNT=4", flag], directory, log, 60)
        controls.append({"flag": flag, "detected": marker in output and "BENCH_PASS:" not in output,
                         "exit_code": code, "log": str(log.relative_to(build))})
    return {"variant": name, "source_sha256": hashes, "measurements": rows,
            "negative_controls": controls}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", choices=["vcs", "verilator"], default="verilator")
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--variants", nargs="+", choices=list(VARIANTS), default=list(VARIANTS))
    parser.add_argument("--skip-performance", action="store_true")
    args = parser.parse_args()
    build = args.build_dir.resolve()
    # Generated security-disabled modules must never overwrite repository RTL.
    if build == ROOT or ROOT / "rtl" == build or ROOT / "rtl" in build.parents:
        parser.error("Use an isolated build directory, not the source tree")
    build.mkdir(parents=True, exist_ok=True)
    report = {"utc": datetime.now(timezone.utc).isoformat(), "simulator": args.simulator,
              "scope": "RTL core and real MC request frontend; not full PCIe/CXL or DDR",
              "production_source_sha256": {s: digest(ROOT / s) for s in SOURCES + [AUDIT] + MC},
              "variants": [], "performance": []}

    def save():
        (build / "ablation.json").write_text(json.dumps(report, indent=2) + "\n")

    for name in args.variants:
        directory = build / name
        directory.mkdir(parents=True, exist_ok=True)
        overrides = materialize(name, directory)
        mc = name.startswith("board_")
        print("Compiling " + name, flush=True)
        binary, hashes = compile_binary(args.simulator, directory, "tb_capcxl_core_correctness",
                                         1, overrides, mc)
        witness = VARIANTS[name][1]
        # Performance-only pipeline ablations have a different expected latency.
        cases = applicable_cases(mc, latency_trace=name != "no_bank_register")
        results = [run_case(binary, directory, case, stalled) for case in cases
                   for stalled in ([False] if case == "latency_trace" else [False, True])]
        if witness:
            witnesses = [row for row in results if row["name"] in (witness, witness + "_stalled")]
            accepted = len(witnesses) == 2 and all(row["failure_detected"] for row in witnesses)
            status = "EXPECTED_FAILURE_DETECTED" if accepted else "ABLATION_NOT_DETECTED"
        else:
            accepted = all(row["passed"] for row in results)
            status = "PASS" if accepted else "REGRESSION"
        report["variants"].append({"name": name, "status": status, "accepted": accepted,
                                   "witness": witness, "source_sha256": hashes, "cases": results})
        print(f"{name}: {status}; {sum(r['passed'] for r in results)}/{len(results)} cases pass", flush=True)
        save()
        if name in ("full_sat", "no_bank_register") and not args.skip_performance:
            report["performance"].append(run_performance(args.simulator, build, name, 1, overrides))
            save()
    if not args.skip_performance:
        print("Compiling SRAM baseline and PF0 fail-closed probe", flush=True)
        report["performance"].append(run_performance(args.simulator, build, "sram_baseline", 0, {}))
        directory = build / "pf0"
        binary, hashes = compile_binary(args.simulator, directory, "tb_capcxl_core_bench", 2, {})
        code, output, _ = execute([binary, "+COUNT=4", "+BEATS=1"], directory, directory / "run.log", 60)
        blocked = json_records(output, "BENCH_BLOCKED ")
        report["pf0"] = {"status": "BLOCKED" if blocked else "UNEXPECTED_RESULT", "evidence": blocked,
                         "source_sha256": hashes, "exit_code": code}
        save()
    after = {s: digest(ROOT / s) for s in report["production_source_sha256"]}
    if after != report["production_source_sha256"]:
        raise RuntimeError("Production sources changed during this run; do not compare results")
    passed = all(row["accepted"] for row in report["variants"])
    passed &= all(control["detected"] for item in report["performance"]
                  for control in item["negative_controls"])
    if not args.skip_performance:
        passed &= report["pf0"]["status"] == "BLOCKED"
    report["ablation_expectations_met"] = passed
    save()
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
