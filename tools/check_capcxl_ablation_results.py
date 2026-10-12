#!/usr/bin/env python3
"""Independently reconcile ablation evidence, source hashes, and payload rates."""

import argparse
import hashlib
import json
from pathlib import Path

from ablate_capcxl_core import VARIANTS
from check_capcxl_core_correctness import applicable_cases
from bench_capcxl_core import ROOT


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read(path):
    return json.loads(path.read_text())


def check_rate(row, numerator, rate):
    require(row["duration_ns"] > 0, "Nonpositive duration")
    require(abs(numerator / row["duration_ns"] - row[rate]) <= 0.000001,
            "Rate disagrees with checked bytes / simulation time")


def validate_ablation(report, directory):
    require({v["name"] for v in report["variants"]} == set(VARIANTS), "Incomplete variant coverage")
    require(len(report["variants"]) == len(VARIANTS), "Duplicate variants")
    for source, expected in report["production_source_sha256"].items():
        require(hashlib.sha256((ROOT / source).read_bytes()).hexdigest() == expected,
                "Stale source: " + source)
    for variant in report["variants"]:
        witness = VARIANTS[variant["name"]][1]
        cases = variant["cases"]
        expected_cases = applicable_cases(variant["name"].startswith("board_"),
                                          latency_trace=variant["name"] != "no_bank_register")
        expected_names = {case + ("_stalled" if stalled else "") for case in expected_cases
                          for stalled in ([False] if case == "latency_trace" else [False, True])}
        require(len(cases) == len(expected_names) and {c["name"] for c in cases} == expected_names,
                "Incomplete or duplicate correctness profiles")
        for case in cases:
            log = (directory / variant["name"] / case["log"]).read_text()
            positive = "AUDIT_PASS:" in log and "Fatal:" not in log
            require(positive == case["passed"], "Case JSON disagrees with simulator log")
        if witness:
            chosen = [case for case in cases if case["name"] in (witness, witness + "_stalled")]
            require(len(chosen) == 2 and all(not c["passed"] and c["failure_detected"] and
                    c["evidence"] for c in chosen), "Missing targeted fault detection")
        else:
            require(all(c["passed"] for c in cases), "Protected design failed")
    require({p["variant"] for p in report["performance"]} ==
            {"full_sat", "no_bank_register", "sram_baseline"}, "Incomplete performance configurations")
    for experiment in report["performance"]:
        rows = experiment["measurements"]
        require(len(rows) == 16, "Incomplete bulk performance profiles")
        keys = {(r["direction"], r["count"], r["burst_beats"], r["random_addr"], r["backpressure"]) for r in rows}
        require(len(keys) == 16, "Duplicate performance profiles")
        for row in rows:
            require(row["payload_bytes"] == row["count"] * row["burst_beats"] * 64,
                    "Wrong payload count")
            check_rate(row, row["payload_bytes"], "gb_s")
            log = (directory / row["log"]).read_text()
            require("BENCH_PASS:" in log and "Fatal:" not in log, "Unverified payload measurement")
        require(len(experiment["negative_controls"]) == 2 and
                {c["flag"] for c in experiment["negative_controls"]} ==
                {"+BLOCK_BACKEND", "+CORRUPT_READ"}, "Missing negative control")
        for control in experiment["negative_controls"]:
            log = (directory / control["log"]).read_text()
            marker = "BENCH_TIMEOUT:" if control["flag"] == "+BLOCK_BACKEND" else "BENCH_DATA:"
            require(marker in log and "BENCH_PASS:" not in log, "Negative control did not fail")
    require(report["pf0"]["status"] == "BLOCKED", "PF0 blocker was hidden")
    require(len(report["pf0"]["evidence"]) == 1 and
            report["pf0"]["evidence"][0]["backend_bytes"] == 0 and
            report["pf0"]["evidence"][0]["check_requests"] > 0, "Invalid PF0 fail-closed evidence")


def validate_streams(report, directory, check_current_sources=True):
    require(len(report["configurations"]) == 4, "Missing stream configurations")
    names = {c["name"] for c in report["configurations"]}
    expected = {(name, count, direction, qd, stall) for name in names
                for count in (128, 512) for direction in ("read", "write", "mixed")
                for qd in (1, 4, 16, 64) for stall in (0, 1)}
    actual = set()
    for row in report["measurements"]:
        key = (row["variant"], row["count_per_direction"], row["direction"],
               row["offered_qd"], row["backpressure"])
        require(key not in actual, "Duplicate stream profile")
        actual.add(key)
        for direction in ("read", "write"):
            size = 0 if row["direction"] not in (direction, "mixed") else row["count_per_direction"] * 64
            require(row[direction + "_bytes"] == size, "Wrong stream byte count")
            check_rate(row, size, direction + "_gb_s")
        check_rate(row, row["read_bytes"] + row["write_bytes"], "aggregate_gb_s")
        log = (directory / row["log"]).read_text()
        require("STREAM_PASS:" in log and "Fatal:" not in log, "Failed stream presented as a result")
    require(actual == expected, "Incomplete stream coverage")
    if not check_current_sources:
        return
    for config in report["configurations"]:
        if config["name"] == "no_bank_register":
            continue
        for source, expected_hash in config["source_sha256"].items():
            require(hashlib.sha256((ROOT / source).read_bytes()).hexdigest() == expected_hash,
                    "Stale stream source: " + source)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--vcs", type=Path, required=True)
    parser.add_argument("--verilator", type=Path, required=True)
    parser.add_argument("--vcs-streams", type=Path, required=True)
    parser.add_argument("--verilator-streams", type=Path, required=True)
    parser.add_argument("--baseline-streams", type=Path,
                        help="Optional preserved pre-fix stream directory for before/after comparison")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    a, b = read(args.vcs / "ablation.json"), read(args.verilator / "ablation.json")
    sa, sb = read(args.vcs_streams / "streams.json"), read(args.verilator_streams / "streams.json")
    validate_ablation(a, args.vcs)
    validate_ablation(b, args.verilator)
    require(a["production_source_sha256"] == b["production_source_sha256"], "Source mismatch")
    require([v["source_sha256"] for v in a["variants"]] ==
            [v["source_sha256"] for v in b["variants"]], "Mutant source mismatch")
    require([[(c["name"], c["passed"]) for c in v["cases"]] for v in a["variants"]] ==
            [[(c["name"], c["passed"]) for c in v["cases"]] for v in b["variants"]], "Verdict mismatch")
    require([p["measurements"] for p in a["performance"]] ==
            [p["measurements"] for p in b["performance"]], "Bulk measurement mismatch")
    validate_streams(sa, args.vcs_streams)
    validate_streams(sb, args.verilator_streams)
    require(sa["configurations"] == sb["configurations"], "Stream source mismatch")
    require(sa["measurements"] == sb["measurements"], "Stream measurement mismatch")
    rows = sa["measurements"]
    indexed = {(r["variant"], r["direction"], r["offered_qd"], r["backpressure"], r["count_per_direction"]): r
               for r in rows}
    drift = max(100 * abs(r["aggregate_gb_s"] - indexed[(r["variant"], r["direction"],
                r["offered_qd"], r["backpressure"], 128)]["aggregate_gb_s"]) / r["aggregate_gb_s"]
                for r in rows if r["count_per_direction"] == 512)
    result = {"validated": True, "scope": "core only; not full PCIe/CXL integration",
              "correctness_profiles_per_simulator": sum(len(v["cases"]) for v in a["variants"]),
              "fault_variants_detected": sum(VARIANTS[v["name"]][1] is not None for v in a["variants"]),
              "matched_bulk_measurements": sum(len(p["measurements"]) for p in a["performance"]),
              "matched_stream_measurements": len(rows), "max_stream_window_change_pct": drift,
              "simulated_clock_ns": 4, "timing_closure_established": False,
              "pf0_status": "BLOCKED", "full_integration_passed": False}
    if args.baseline_streams:
        baseline = read(args.baseline_streams / "streams.json")
        validate_streams(baseline, args.baseline_streams, check_current_sources=False)
        def profile(row):
            return (row["variant"], row["count_per_direction"], row["direction"],
                    row["offered_qd"], row["backpressure"])
        old = {profile(row): row for row in baseline["measurements"]}
        require(set(old) == {profile(row) for row in rows}, "Before/after profile mismatch")
        require(all(old[profile(row)]["clock_ns"] == row["clock_ns"] for row in rows),
                "Before/after clock mismatch")
        result["before_after"] = {
            "baseline": str(args.baseline_streams),
            "baseline_is_historical_not_current_source": True,
            "aggregate_throughput_unchanged_all_profiles": all(
                old[profile(r)]["aggregate_gb_s"] == r["aggregate_gb_s"] for r in rows),
            "accepted_mean_latency_unchanged_all_profiles": all(
                old[profile(r)][key] == r[key] for r in rows
                for key in ("read_latency_mean_ns", "write_latency_mean_ns")),
            "board_mixed_512_qd64": [
                {"backpressure": r["backpressure"],
                 "read_wait_before_ns": old[profile(r)]["read_admission_max_ns"],
                 "read_wait_after_ns": r["read_admission_max_ns"],
                 "write_wait_before_ns": old[profile(r)]["write_admission_max_ns"],
                 "write_wait_after_ns": r["write_admission_max_ns"]}
                for r in rows if r["variant"] == "board_frontend" and r["direction"] == "mixed"
                and r["count_per_direction"] == 512 and r["offered_qd"] == 64]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
