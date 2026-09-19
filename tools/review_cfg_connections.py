"""Check every requested debug input against Quartus semicolon report tables."""
import argparse
import csv
import json
from pathlib import Path
import re

HEADER = ["Name", "Type", "Status", "Partition Name", "Actual Connection", "Debug Port", "Details"]


def review(manifest, report):
    tables = {}
    current = None
    header_seen = False
    for line in report.splitlines():
        if not line.startswith(";"):
            continue
        fields = [field.strip() for field in next(csv.reader([line], delimiter=";"))][1:-1]
        title = re.fullmatch(r'Connections to In-System Debugging Instance "([^"]+)"', fields[0]) if fields else None
        if title:
            current = title[1]
            if current in tables:
                raise ValueError(f"duplicate connection table: {current}")
            tables[current] = {}
            header_seen = False
        elif fields == HEADER and current:
            header_seen = True
        elif current and header_seen and len(fields) == len(HEADER):
            row = dict(zip(HEADER, fields))
            port = row["Debug Port"]
            if port in tables[current]:
                raise ValueError(f"duplicate debug port: {current}/{port}")
            tables[current][port] = row
        elif current and header_seen:
            current = None
    results = []
    for instance in manifest["instances"]:
        name = instance["name"]
        expected = {f"acq_data_in[{index}]": node for index, node in enumerate(instance["nodes"])}
        expected["acq_clk"] = instance["clock_node"]
        for index, node in enumerate(instance.get("trigger_nodes", [instance["trigger_node"]])):
            expected[f"acq_trigger_in[{index}]"] = node
        master = manifest["cross_trigger_master"]
        if master is not None and name != master:
            expected["trigger_in"] = f"{master}|trigger_out"
        rows = tables.get(name, {})
        failures = []
        for port, node in expected.items():
            row = rows.get(port)
            if row is None or row["Name"] != node or row["Status"] != "Connected" or not row["Actual Connection"]:
                failures.append({"port": port, "expected_node": node, "actual": row})
        extra = sorted(set(rows) - set(expected))
        if extra:
            failures.append({"unexpected_ports": extra})
        results.append({"name": name, "requested_inputs": len(expected), "reported_inputs": len(rows),
            "all_inputs_connected": not failures, "failures": failures})
    return {"all_inputs_connected": all(item["all_inputs_connected"] for item in results),
        "instances": results, "timing_proven": False, "hardware_capture_proven": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    receipt = review(json.loads(args.manifest.read_text()), args.report.read_text())
    args.output.write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"all_inputs_connected": receipt["all_inputs_connected"], "instances": [
        {key: value for key, value in item.items() if key != "failures"} | {"failed_inputs": len(item["failures"])}
        for item in receipt["instances"]]}, indent=2))
    raise SystemExit(0 if receipt["all_inputs_connected"] else 1)
