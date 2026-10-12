#!/usr/bin/env python3
"""Measure independent 64-byte read/write streams and actual accepted concurrency."""

import argparse
from datetime import datetime, timezone
import json
from itertools import product
import math
from pathlib import Path
import sys

from ablate_capcxl_core import compile_binary, materialize
from bench_capcxl_core import execute, json_records


CONFIGURATIONS = {"sram_baseline": (0, False), "full_sat": (1, False),
                  "no_bank_register": (1, False), "board_frontend": (1, True)}


def validate_row(row, direction, count, credit, mc, delay):
    for channel in ("read", "write"):
        expected = 0 if direction not in (channel, "mixed") else count * 64
        if row[channel + "_bytes"] != expected:
            raise ValueError("Incorrect checked payload count")
    total = row["read_bytes"] + row["write_bytes"]
    if not math.isfinite(row["duration_ns"]) or row["duration_ns"] <= 0:
        raise ValueError("Invalid measurement duration")
    if not math.isfinite(row["aggregate_gb_s"]) or abs(
            total / row["duration_ns"] - row["aggregate_gb_s"]) > 0.000001:
        raise ValueError("Throughput does not match bytes / time")
    if (row["direction"], row["count_per_direction"], row["offered_qd"],
        row["mc_frontend"], row["backend_delay_cycles"]) != (direction, count, credit, int(mc), delay):
        raise ValueError("Measurement profile mismatch")
    if mc:
        if row["max_accepted_total"] != 1:
            raise ValueError("Board outstanding capacity changed")
        buckets = ("idle", "authorization", "forward", "backend_wait", "response_stall", "completion")
        if any(row[b + "_cycles"] < 0 for b in buckets) or sum(
                row[b + "_cycles"] for b in buckets) != row["measured_cycles"]:
            raise ValueError("Cycle attribution does not reconcile")
        if not 0 <= row["retire_admit_cycles"] <= row["completion_cycles"]:
            raise ValueError("Invalid retirement/admission overlap count")
        if row["completion_cycles"] != total // 64:
            raise ValueError("Completion cycles do not match checked transactions")
        if abs(row["duration_ns"] - (row["measured_cycles"] - 0.5) * row["clock_ns"]) > 0.001:
            raise ValueError("Cycle count does not match the timed window")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", choices=["vcs", "verilator"], default="verilator")
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--configurations", nargs="+", choices=list(CONFIGURATIONS),
                        default=list(CONFIGURATIONS))
    parser.add_argument("--backend-delays", nargs="+", type=int, default=[0],
                        help="Extra response-delay cycles for the board frontend only; not DDR timing")
    parser.add_argument("--counts", nargs="+", type=int, default=[128, 512])
    parser.add_argument("--credits", nargs="+", type=int, default=[1, 4, 16, 64])
    parser.add_argument("--interceptor-source", type=Path,
                        help="Use a saved interceptor for a matched baseline; recorded by hash")
    args = parser.parse_args()
    if any(n < 1 or n > 4096 for n in args.counts) or any(n < 1 for n in args.credits):
        parser.error("Counts must be 1..4096 and credits positive")
    if any(n < 0 or n > 1000 for n in args.backend_delays):
        parser.error("Backend delays must be 0..1000 cycles")
    if any(len(values) != len(set(values)) for values in
           (args.configurations, args.backend_delays, args.counts, args.credits)):
        parser.error("Duplicate profile selections are not allowed")
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=False)
    report = {"utc": datetime.now(timezone.utc).isoformat(), "simulator": args.simulator,
              "scope": "core only; board frontend uses a minimal memory responder, not DDR",
              "configurations": [], "measurements": []}
    for name in args.configurations:
        mode, mc = CONFIGURATIONS[name]
        directory = build / name
        directory.mkdir(parents=True, exist_ok=True)
        overrides = materialize(name, directory) if name == "no_bank_register" else {}
        if args.interceptor_source:
            saved = directory / "baseline_interceptor.sv"
            saved.write_bytes(args.interceptor_source.read_bytes())
            overrides["rtl/capcxl_sat_interceptor.sv"] = saved
        print("Compiling streams: " + name, flush=True)
        binary, hashes = compile_binary(args.simulator, directory, "tb_capcxl_core_stream", mode, overrides, mc)
        report["configurations"].append({"name": name, "source_sha256": hashes})
        profiles = 0
        for delay, count, direction, credit, stalled in product(
                args.backend_delays if mc else [0], args.counts,
                ("read", "write", "mixed"), args.credits, (False, True)):
            label = f"{direction}_n{count}_qd{credit}_delay{delay}" + ("_stalled" if stalled else "")
            command = [binary, "+EXTERNAL_DRIVER", f"+COUNT={count}", "+BEATS=1",
                       "+DIRECTION=" + direction, f"+QD={credit}", f"+BACKEND_DELAY={delay}"]
            if stalled:
                command.append("+STALL")
            code, output, _ = execute(command, directory, directory / (label + ".log"), 60)
            if (code or "Fatal:" in output or "STREAM_FAIL:" in output or
                    sum(line.startswith("STREAM_PASS:") for line in output.splitlines()) != 1):
                raise RuntimeError(f"Stream failure: {directory}/{label}.log\n{output[-2000:]}")
            rows = json_records(output, "STREAM_RESULT ")
            if len(rows) != 1:
                raise RuntimeError("Missing or duplicate stream result")
            row = rows[0]
            waits = json_records(output, "STREAM_WAIT ")
            if len(waits) != 1:
                raise RuntimeError("Missing admission-wait measurements")
            row.update(waits[0])
            attribution = json_records(output, "STREAM_CYCLES ")
            if len(attribution) != 1:
                raise RuntimeError("Missing or duplicate cycle attribution")
            row.update(attribution[0])
            validate_row(row, direction, count, credit, mc, delay)
            row.update(variant=name, log=f"{name}/{label}.log")
            report["measurements"].append(row)
            profiles += 1
        print(f"PASS {name}: {profiles} stream profiles", flush=True)
        (build / "streams.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
