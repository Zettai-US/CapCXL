#!/usr/bin/env python3
"""Fail closed on unusable SignalTap builds; never certify board behavior."""
import argparse
import json
from pathlib import Path
import re


def check(manifest, log):
    failures = []
    if "Quartus Prime Synthesis was successful" not in log:
        failures.append("no successful completed synthesis receipt")
    for line in log.splitlines():
        if re.search(r"Error\s*\(|Warning\s*\(267010\)|Condition expression.*syntax error|sld_reserved_error_marker|advanced trigger conditions.*do not use|Ignoring Signal Tap instance|(?:partially|not) connected Signal Tap|Signal Tap.*(?:not found|missing|ignored)", line, re.I):
            failures.append(line.strip())
    for instance in manifest["instances"]:
        name = re.escape(instance["name"])
        records = re.findall(r'sld_signaltap\([^\n]*sld_section_id="' + name + r'"[^\n]*', log)
        depths = {int(value) for record in records for value in re.findall(r"sld_sample_depth=(\d+)", record)}
        if depths != {manifest["depth"]}:
            failures.append(f"{instance['name']}: actual depths {sorted(depths)} != requested {manifest['depth']}")
        widths = {int(value) for record in records for value in re.findall(r"sld_data_bits=(\d+)", record)}
        if widths != {instance["sample_bits"]}:
            failures.append(f"{instance['name']}: actual data widths {sorted(widths)} != requested {instance['sample_bits']}")
    return {"usable_synthesis": not failures, "failures": failures,
        "fitter_timing_proven": False, "tap_connectivity_proven": False,
        "board_capture_proven": False,
        "note": "This negative gate cannot replace resolved-node reports, fitter timing or hardware capture."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--log", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    receipt = check(json.loads(args.manifest.read_text()), args.log.read_text())
    args.output.write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps(receipt, indent=2))
    raise SystemExit(0 if receipt["usable_synthesis"] else 1)
