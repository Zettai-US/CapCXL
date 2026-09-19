#!/usr/bin/env python3
"""Fail closed on missing native acquisition clocks or unconstrained paths."""
import argparse
import csv
import json
from collections import Counter
from decimal import Decimal
from pathlib import Path


PROPERTIES = {
    "Illegal Clocks", "Unconstrained Clocks", "Unconstrained Input Ports",
    "Paths from Unconstrained Input Ports (Pairs-Only)",
    "Unconstrained Output Ports", "Paths to Unconstrained Output Ports (Pairs-Only)",
}


def review(manifest, clocks, sta):
    errors = []
    expected = {item["name"]: item for item in manifest["instances"]}
    count = 9 if manifest.get("profile") == "native_cfg_packets" else 4
    if set(expected) != {f"cfg_path_{index}" for index in range(count)} or len(expected) != len(manifest["instances"]):
        errors.append(f"Require {count} unique standard-configuration collectors")
    counts = {name: Counter() for name in expected}
    seen = set()
    for row in clocks:
        name, reg = row["instance"], row["register"]
        if name not in expected:
            errors.append(f"Unexpected collector: {name}")
            continue
        if not reg or (name, reg) in seen:
            errors.append(f"Empty or duplicate register: {name}/{reg}")
        seen.add((name, reg))
        domain, period = row["clock_domain"], Decimal(row["constraint_period_ns"])
        target = expected[name]
        if domain == target["clock_domain"] and period == Decimal(target["constraint_period_ns"]):
            counts[name]["native"] += 1
        elif domain == "altera_reserved_tck" and period == Decimal("62.500"):
            counts[name]["jtag"] += 1
        else:
            errors.append(f"Wrong acquisition clock: {name}/{domain}/{period}")
    for name, count in counts.items():
        if count["native"] < 32:
            errors.append(f"Insufficient native-clock evidence: {name}")

    tables, active, values = 0, False, {}
    for row in csv.reader(sta.splitlines(), delimiter=";"):
        fields = [cell.strip() for cell in row if cell.strip()]
        if fields == ["Unconstrained Paths Summary"]:
            tables += 1
            active = True
            continue
        if active and len(fields) == 3 and fields[0] in PROPERTIES:
            prop = fields[0]
            if prop in values:
                errors.append(f"Duplicate unconstrained property: {prop}")
            values[prop] = [int(fields[1]), int(fields[2])]
            if values[prop] != [0, 0]:
                errors.append(f"Unconstrained paths: {prop}={values[prop]}")
    if tables != 1 or set(values) != PROPERTIES:
        errors.append("Missing or repeated complete Unconstrained Paths Summary")
    return {"passed": not errors, "errors": errors, "clock_register_counts": counts,
            "unconstrained_paths": values, "hardware_positive_control": False,
            "wire_completion_verified": False}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--clocks", type=Path, required=True)
    parser.add_argument("--sta", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    with args.clocks.open() as stream:
        clocks = list(csv.DictReader(stream, delimiter="\t"))
    result = review(json.loads(args.manifest.read_text()), clocks, args.sta.read_text())
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    raise SystemExit(0 if result["passed"] else 1)


if __name__ == "__main__":
    main()
