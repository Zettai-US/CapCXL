#!/usr/bin/env python3
"""Check reported timing slacks; this is not an unconstrained-path waiver."""
import argparse
from decimal import Decimal
import json
from pathlib import Path


def review(source, manifest):
    records = []
    current = None
    for line in source.read_text().splitlines():
        key, sep, value = line.partition(":")
        key, value = key.strip(), value.strip()
        if not sep or key not in ("Type", "Slack", "TNS", "Corner"):
            continue
        if key == "Type":
            if current is not None:
                records.append(current)
            current = {"Type": value}
        elif current is None or key in current:
            raise ValueError(f"Out-of-order/duplicate timing field: {line}")
        else:
            current[key] = value
    if current is not None:
        records.append(current)
    if not records:
        raise ValueError("Empty timing summary")
    invalid = []
    for record in records:
        if not record["Type"] or "Slack" not in record:
            raise ValueError("Incomplete timing record")
        for key in ("Slack", "TNS"):
            if key in record:
                if record[key] == "Invalid clock":
                    invalid.append(record)
                    break
                number = Decimal(record[key])
                if not number.is_finite():
                    raise ValueError("Non-finite timing value")
    missing = []
    for instance in manifest["instances"]:
        for check in ("Setup", "Hold", "Recovery", "Removal"):
            expected = f"{check} '{instance['clock_domain']}'"
            matching = [record for record in records if record["Type"] == expected]
            if not matching or any(not record.get("Corner") or "TNS" not in record for record in matching):
                missing.append(expected)
    numeric = [record for record in records if record not in invalid]
    violations = [record for record in numeric
        if Decimal(record["Slack"]) < 0 or Decimal(record.get("TNS", "0")) < 0]
    return {"reported_slack_gate_passed": not missing and not violations and not invalid,
        "record_count": len(records), "minimum_reported_slack_ns":
            str(min(Decimal(record["Slack"]) for record in numeric)) if numeric else None,
        "missing_native_checks": missing, "violations": violations, "invalid_clock_records": invalid,
        "limits": "Reported slacks only. Full corner coverage, constraints, unconstrained paths and acquisition clocks require separate review."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--summary", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.summary, json.loads(args.manifest.read_text()))
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result))
    raise SystemExit(0 if result["reported_slack_gate_passed"] else 2)
