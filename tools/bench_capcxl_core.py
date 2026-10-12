#!/usr/bin/env python3
"""Measure the existing HDM RTL without vendor IP; report PF0 blockers explicitly."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
import platform
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import time


ROOT = Path(__file__).resolve().parents[1]
SOURCES = [
    "rtl/capcxl_pkg.sv",
    "rtl/capability_extension_unit.sv",
    "rtl/capcxl_hdm_interceptor.sv",
    "rtl/capcxl_access_control.sv",
    "rtl/capcxl_sat_interceptor.sv",
    "rtl/capcxl_axi_sram.sv",
    "rtl/tb/tb_capcxl_core_bench.sv",
]
PATHS = {0: "sram_baseline", 1: "sat_sram", 2: "ceu_sram_52"}


def execute(command, directory, log_path, timeout):
    started = time.perf_counter()
    env = dict(os.environ, CCACHE_DISABLE="1")
    with log_path.open("w") as log:
        log.write("COMMAND: " + " ".join(shlex.quote(str(arg)) for arg in command) + "\n")
        log.flush()
        process = subprocess.run(
            list(map(str, command)), cwd=directory, env=env,
            stdout=log, stderr=subprocess.STDOUT, timeout=timeout,
        )
    return process.returncode, log_path.read_text(errors="replace"), time.perf_counter() - started


def compile_mode(mode, args, build):
    directory = build / PATHS[mode]
    directory.mkdir(parents=True, exist_ok=True)
    sources = [ROOT / source for source in SOURCES]
    top = "tb_capcxl_core_bench"
    define = f"+define+BENCH_MODE={mode}"
    if args.simulator == "vcs":
        binary = directory / "simv"
        command = [
            "vcs", "-full64", "-sverilog", "-timescale=1ns/1ps", "-top", top,
            define, "-o", binary, "-Mdir=" + str(directory / "csrc"), *sources,
        ]
    else:
        binary = directory / "obj" / ("V" + top)
        command = [
            "verilator", "--binary", "--timing", "--assert", "-j", str(args.jobs),
            "-Wall", "-Wno-fatal", "--top-module", top,
            "--Mdir", directory / "obj", define, *sources,
        ]
    log = directory / "compile.log"
    print(f"Compiling {PATHS[mode]} with {args.simulator}: {log}", flush=True)
    code, output, elapsed = execute(command, directory, log, 300)
    if code or not binary.exists():
        raise RuntimeError(f"Compile failed: {log}\n{output[-6000:]}")
    return binary, elapsed


def json_records(output, prefix):
    return [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]


def write_report(build, report):
    rows = report["measurements"]
    by_key = {
        (row["path"], row["direction"], row["burst_beats"], row["count"],
         row["random_addr"], row["backpressure"]): row
        for row in rows
    }
    for row in rows:
        key = ("sram_baseline", row["direction"], row["burst_beats"], row["count"],
               row["random_addr"], row["backpressure"])
        baseline = by_key[key]
        row["baseline_retained_pct"] = 100 * row["gb_s"] / baseline["gb_s"]
        row["added_latency_ns"] = row["latency_mean_ns"] - baseline["latency_mean_ns"]
    counts = sorted({row["count"] for row in rows})
    report["window_stability"] = []
    for row in rows:
        if row["count"] != counts[-1] or row["random_addr"] or row["backpressure"]:
            continue
        shorter = by_key[(row["path"], row["direction"], row["burst_beats"], counts[0], 0, 0)]
        change = 100 * abs(row["gb_s"] - shorter["gb_s"]) / row["gb_s"]
        report["window_stability"].append({
            "path": row["path"], "direction": row["direction"],
            "burst_beats": row["burst_beats"], "throughput_change_pct": change,
        })
    (build / "results.json").write_text(json.dumps(report, indent=2) + "\n")
    lines = [
        "# CapCXL Core RTL Benchmark", "",
        f"Simulator: {report['simulator']}. Assumed clock: {report['clock_ns']} ns.",
        f"Run: {report['started_utc']} on {report['host']}.", "",
        "Scope: 52-bit HDM, 512-bit data, one outstanding transaction; actual SRAM RTL.",
        "SAT uses SRAM as a controlled target. These are not DDR or CXL link measurements.",
        "No R-Tile/VIP/FASTSIM is used. Reset, MMIO setup and eight warm-up pairs are excluded.",
        "Finite-batch throughput includes driver turnaround. Latency starts at address acceptance",
        "and ends at B acceptance or the last checked R beat. GB/s is decimal bytes/ns.", "",
        "PF0: BLOCKED. The real 52-bit interceptor zero-extends addresses; CEU requires bits 62:57.",
        "The probe fails with SLVERR and zero SRAM traffic, even after key/shadow provisioning.", "",
        "| Path | Traffic | Beats | Pattern | GB/s | Mean latency ns | p99 ns | Baseline retained |",
        "|---|---|---:|---|---:|---:|---:|---:|",
    ]
    max_count = max(row["count"] for row in rows)
    for row in rows:
        if row["count"] != max_count:
            continue
        pattern = "random" if row["random_addr"] else "sequential"
        if row["backpressure"]:
            pattern += ", stalled receiver"
        lines.append(
            f"| {row['path']} | {row['direction']} | {row['burst_beats']} | {pattern} | "
            f"{row['gb_s']:.3f} | {row['latency_mean_ns']:.1f} | "
            f"{row['latency_p99_ns']:.1f} | {row['baseline_retained_pct']:.1f}% |"
        )
    lines += ["", "Checks: data at the SRAM write boundary, readback, response IDs/status/last,",
              "exact backend address/byte counts, and response stability under backpressure.",
              "SAT denial/recovery checks cover single-beat reads; denied writes and concurrent",
              "read/write arbitration are not validated by this benchmark.", "",
              "Negative controls: closing the backend must time out; corrupting read data must fail.",
              "Raw logs, shorter/longer measurement windows, hashes and commands accompany results.json.",
              f"Maximum throughput change between the {counts[0]}- and {counts[-1]}-transaction windows: "
              f"{max(item['throughput_change_pct'] for item in report['window_stability']):.4f}%.", ""]
    (build / "results.md").write_text("\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", choices=["vcs", "verilator"], default="verilator")
    parser.add_argument("--build-dir", type=Path, default=ROOT / "build" / "core-bench")
    parser.add_argument("--clock-ns", type=float, default=4.0)
    parser.add_argument("--counts", type=int, nargs=2, default=[128, 512], metavar=("SHORT", "LONG"))
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    if not shutil.which(args.simulator):
        parser.error(f"{args.simulator} is not on PATH")
    if args.clock_ns < 0.01 or not 0 < args.counts[0] < args.counts[1]:
        parser.error("Use a positive clock >= 0.01 ns and increasing positive counts")
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    report = {
        "simulator": args.simulator, "clock_ns": args.clock_ns,
        "started_utc": datetime.now(timezone.utc).isoformat(), "host": platform.node(),
        "scope": "core_only_single_outstanding_sram_target", "measurements": [],
        "source_sha256": {source: hashlib.sha256((ROOT / source).read_bytes()).hexdigest() for source in SOURCES},
        "compile_wall_seconds": {}, "checks": [],
    }
    binaries = {}
    for mode in PATHS:
        binaries[mode], elapsed = compile_mode(mode, args, build)
        report["compile_wall_seconds"][PATHS[mode]] = elapsed

    profiles = [(beats, count, []) for beats in [1, 16, 64] for count in args.counts]
    profiles += [(1, args.counts[1], ["+RANDOM_ADDR"]), (16, args.counts[1], ["+STALL"])]
    for mode in [0, 1]:
        for index, (beats, count, extra) in enumerate(profiles):
            binary = binaries[mode]
            log = binary.parent / f"run-{index}.log"
            command = [binary, f"+CLOCK_NS={args.clock_ns}", f"+BEATS={beats}", f"+COUNT={count}", *extra]
            code, output, elapsed = execute(command, binary.parent, log, 120)
            rows = json_records(output, "BENCH_RESULT ")
            if code or "Fatal:" in output or "BENCH_PASS:" not in output or len(rows) != 2:
                raise RuntimeError(f"Traffic test failed: {log}\n{output[-4000:]}")
            for row in rows:
                if row["payload_bytes"] != count * beats * 64:
                    raise RuntimeError(f"Incorrect payload accounting: {log}")
                row.update(log=str(log.relative_to(build)), simulation_wall_seconds=elapsed)
            report["measurements"].extend(rows)
            print(f"PASS {PATHS[mode]} beats={beats} count={count} {' '.join(extra)}", flush=True)

    for mode in [0, 1]:
        for option, marker in [("BLOCK_BACKEND", "BENCH_TIMEOUT:"), ("CORRUPT_READ", "BENCH_DATA:")]:
            binary = binaries[mode]
            log = binary.parent / f"negative-{option.lower()}.log"
            code, output, _ = execute([binary, "+" + option, "+COUNT=8"], binary.parent, log, 120)
            # VCS can return zero after $fatal; require the simulator fatal and
            # the expected bench marker, never just a nonzero process status.
            if "Fatal:" not in output or marker not in output or "BENCH_PASS:" in output:
                raise RuntimeError(f"Negative control did not fail as intended: {log}")
            report["checks"].append({"path": PATHS[mode], "control": option, "detected": True,
                                     "simulator_exit_code": code, "log": str(log.relative_to(build))})
            print(f"PASS negative control {PATHS[mode]} {option}", flush=True)

    binary = binaries[2]
    log = binary.parent / "probe.log"
    code, output, _ = execute([binary, "+COUNT=1"], binary.parent, log, 120)
    blocked = json_records(output, "BENCH_BLOCKED ")
    if "Fatal:" not in output or "PF0_ADDRESS_CONTRACT:" not in output or len(blocked) != 1:
        raise RuntimeError(f"PF0 probe produced an unexpected result: {log}\n{output[-4000:]}")
    report["pf0"] = dict(blocked[0], status="blocked", log=str(log.relative_to(build)))
    write_report(build, report)
    print(f"Results: {build / 'results.md'}", flush=True)
    print("PF0 BLOCKED: no successful payload traffic; returning status 2.", flush=True)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, subprocess.TimeoutExpired) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
