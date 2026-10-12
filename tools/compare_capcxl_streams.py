#!/usr/bin/env python3
"""Validate saved stream evidence and compare matched retirement experiments."""

import argparse
import hashlib
import json
from pathlib import Path

from bench_capcxl_core import ROOT, json_records
from bench_capcxl_stream import validate_row


KEYS = ("variant", "mode", "mc_frontend", "clock_ns", "count_per_direction",
        "direction", "offered_qd", "backpressure", "backend_delay_cycles")
INTERCEPTOR = "rtl/capcxl_sat_interceptor.sv"
LATENCY_METRICS = tuple(direction + suffix for direction in ("read", "write") for suffix in
                        ("_latency_mean_ns", "_latency_p99_ns", "_present_to_response_max_ns"))


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_evidence(directory):
    report = json.loads((directory / "streams.json").read_text())
    indexed = {}
    for row in report["measurements"]:
        validate_row(row, row["direction"], row["count_per_direction"], row["offered_qd"],
                     bool(row["mc_frontend"]), row["backend_delay_cycles"])
        key = tuple(row[k] for k in KEYS)
        require(key not in indexed, "Duplicate measurement")
        output = (directory / row["log"]).read_text()
        require("Fatal:" not in output and "STREAM_FAIL:" not in output and
                sum(line.startswith("STREAM_PASS:") for line in output.splitlines()) == 1,
                "Missing or failed data check: " + row["log"])
        observed = {}
        for prefix in ("STREAM_RESULT ", "STREAM_WAIT ", "STREAM_CYCLES "):
            records = json_records(output, prefix)
            require(len(records) == 1, "Missing/duplicate evidence: " + row["log"])
            observed.update(records[0])
        require({k: v for k, v in row.items() if k not in ("variant", "log")} == observed,
                "JSON disagrees with simulation log: " + row["log"])
        indexed[key] = row
    configs = {c["name"]: c["source_sha256"] for c in report["configurations"]}
    require(len(configs) == len(report["configurations"]), "Duplicate configurations")
    require(set(configs) == {r["variant"] for r in indexed.values()}, "Configuration coverage mismatch")
    return configs, indexed


def compare(before_dir, after_dir, cross_dir=None):
    before_sources, before = read_evidence(before_dir)
    after_sources, after = read_evidence(after_dir)
    require(before.keys() == after.keys(), "Workload/clock profile mismatch")
    require(before_sources.keys() == after_sources.keys(), "Configuration mismatch")
    for name, hashes in after_sources.items():
        require(hashes.keys() == before_sources[name].keys(), "Compiled source list changed")
        changed = {source for source in hashes if hashes[source] != before_sources[name][source]}
        require(changed == {INTERCEPTOR}, "Comparison changed sources beyond the interceptor")
        for source, sha in hashes.items():
            if name == "no_bank_register" and source == "rtl/capcxl_access_control.sv":
                continue
            require(hashlib.sha256((ROOT / source).read_bytes()).hexdigest() == sha,
                    "Optimized result has stale source: " + source)
    rows = []
    for key, new in after.items():
        old = before[key]
        if not new["mc_frontend"]:
            require({k: v for k, v in new.items() if k != "log"} ==
                    {k: v for k, v in old.items() if k != "log"},
                    "Ordinary AXI or SRAM behavior changed")
        elif not new["backpressure"]:
            require(old["measured_cycles"] - new["measured_cycles"] == new["retire_admit_cycles"],
                    "Unstalled cycle saving does not equal overlap count")
            for direction in ("read", "write"):
                require(old[direction + "_latency_mean_ns"] == new[direction + "_latency_mean_ns"],
                        "Unstalled accepted-request latency changed")
        rows.append(dict({k: new[k] for k in KEYS},
                         before_gb_s=old["aggregate_gb_s"], after_gb_s=new["aggregate_gb_s"],
                         improvement_pct=100 * (new["aggregate_gb_s"] / old["aggregate_gb_s"] - 1),
                         saved_cycles=old["measured_cycles"] - new["measured_cycles"],
                         retire_admit_cycles=new["retire_admit_cycles"],
                         latency_delta_ns={m: round(new[m] - old[m], 6) for m in LATENCY_METRICS}))
    result = {"scope": "Checked core simulation; no hardware performance claim",
              "before": str(before_dir), "after": str(after_dir),
              "matched_profiles": len(rows),
              "throughput_regressions": sum(r["improvement_pct"] < 0 for r in rows),
              "latency_increases": {m: {"profiles": sum(r["latency_delta_ns"][m] > 0 for r in rows),
                  "maximum_increase_ns": max(0, max(r["latency_delta_ns"][m] for r in rows))}
                  for m in LATENCY_METRICS},
              "ordinary_profiles_unchanged": sum(not r["mc_frontend"] for r in rows),
              "measurements": rows}
    if cross_dir:
        cross_sources, cross = read_evidence(cross_dir)
        require(after_sources == cross_sources, "Cross-simulator source mismatch")
        require(after.keys() == cross.keys(), "Cross-simulator coverage mismatch")
        for key, row in after.items():
            require({k: v for k, v in row.items() if k != "log"} ==
                    {k: v for k, v in cross[key].items() if k != "log"}, "Simulator disagreement")
        result["cross_simulator_matched_profiles"] = len(cross)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path, required=True)
    parser.add_argument("--after", type=Path, required=True)
    parser.add_argument("--cross-check", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = compare(args.before.resolve(), args.after.resolve(), args.cross_check)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(f"Validated {result['matched_profiles']} matched profiles; "
          f"{result['throughput_regressions']} throughput regressions")


if __name__ == "__main__":
    main()
