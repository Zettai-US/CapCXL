#!/usr/bin/env python3
"""Review exact scalar tap columns; retain unknowns and native sample axes."""
import argparse
import csv
import json
from pathlib import Path


def scalar(value):
    token = value.strip().lower()
    if token in ("0", "1"):
        return int(token)
    if token in ("x", "z", "?", "", "unknown"):
        return None
    raise ValueError(f"Unsupported scalar encoding: {value!r}; export individual binary tap columns")


def review(source, profile, sample_column, required_high_nodes=()):
    nodes = set(profile["nodes"])
    required_high_nodes = set(required_high_nodes)
    unknown_required_nodes = required_high_nodes - nodes
    if unknown_required_nodes:
        raise ValueError(
            f"Required-high nodes are absent from the profile: {sorted(unknown_required_nodes)}"
        )
    with source.open(newline="") as stream:
        reader = csv.reader(stream)
        header = None
        for _ in range(200):
            row = next(reader, None)
            if row is None:
                break
            if sample_column in row and nodes.intersection(row):
                header = row
                break
        if header is None:
            raise ValueError("No exact tap/sample header found; inspect the real CSV before specifying its sample column")
        if len(header) != len(set(header)):
            raise ValueError("Duplicate CSV column names")
        missing = nodes - set(header)
        if missing:
            raise ValueError(f"Incomplete export: {len(missing)} tap columns missing, e.g. {sorted(missing)[:3]}")
        positions = {name: header.index(name) for name in nodes}
        sample_position = header.index(sample_column)
        previous = None
        changes = []
        rows = 0
        unknown_values = 0
        observed_high = set()
        for row in reader:
            if not row:
                continue
            if len(row) != len(header):
                raise ValueError(f"Row {rows + 1} has wrong column count")
            current = {node: scalar(row[index]) for node, index in positions.items()}
            observed_high.update(node for node, value in current.items() if value == 1)
            unknown_values += sum(value is None for value in current.values())
            delta = current if previous is None else {node: value for node, value in current.items() if previous[node] != value}
            if delta:
                changes.append({"native_sample": row[sample_position], "changed_taps": delta})
            previous = current
            rows += 1
        if not rows:
            raise ValueError("Empty capture data")
        missing_high = required_high_nodes - observed_high
        if missing_high:
            raise ValueError(
                "Capture exported but required trigger/handshake nodes never went high: "
                f"{sorted(missing_high)}"
            )
    return {"version": 1, "instance": profile["name"], "clock_domain": profile["clock_domain"],
        "constraint_period_ns": profile["constraint_period_ns"], "samples": rows,
        "unknown_scalar_values": unknown_values, "native_axis_column": sample_column,
        "wire_completion_proven": False, "cross_clock_latency_proven": False,
        "semantics": "Exact tap changes only; no fabricated packet bytes, acceptance or missing-completion inference.",
        "changes": changes}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--instance", required=True)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--sample-column", required=True)
    parser.add_argument(
        "--require-high",
        action="append",
        default=[],
        help="exact tap name that must be observed high at least once; repeat as needed",
    )
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    manifest = json.loads(args.manifest.read_text())
    matching = [item for item in manifest["instances"] if item["name"] == args.instance]
    if len(matching) != 1:
        raise ValueError("Instance must match exactly one manifest entry")
    result = review(args.csv, matching[0], args.sample_column, args.require_high)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: value for key, value in result.items() if key != "changes"}))
