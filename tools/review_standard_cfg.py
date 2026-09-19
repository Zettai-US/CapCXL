"""Compare fitted configuration candidates with the existing capture topology."""
import argparse
import csv
from collections import Counter
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET


def review(inventory, stp):
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    tree = ET.parse(stp)
    captured = {wire.get("name") for wire in tree.findall("instance/signal_set/signal_vec/data_input_vec/wire")}
    triggers = {wire.get("name") for wire in tree.findall("instance/signal_set/signal_vec/trigger_input_vec/wire")}
    scopes = {}
    for scope in ("p0_csb2wire_inst", "p1_csb2wire_inst", "csb2wire_cdc_bridge_inst", "csb2wire_adapter_inst"):
        selected = [row for row in rows if f"|{scope}|" in row["physical_register"]]
        aliases = {row["rtl_alias"] for row in selected}
        controls = []
        for row in selected:
            alias = row["rtl_alias"]
            leaf = alias.rsplit("|", 1)[-1]
            if "[" in leaf or not any(word in leaf.lower() for word in ("valid", "ready", "rdy", "done", "prog", "pulse", "take", "req", "eom")):
                continue
            controls.append({"node": alias, "physical_register": row["physical_register"],
                "clock_domain": row["clock_domains"], "period_ns": row["periods_ns"],
                "qualification": row["qualification"], "data_input_named": alias in captured,
                "trigger_input_named": alias in triggers})
        scopes[scope] = {"physical_register_count": len(selected), "distinct_alias_count": len(aliases),
            "clock_membership": dict(Counter(f'{row["clock_domains"]} / {row["periods_ns"]} ns' for row in selected)),
            "unresolved_clock_count": sum(row["qualification"] != "single_clock_candidate_only" for row in selected),
            "existing_named_data_alias_count": len(aliases & captured),
            "existing_named_trigger_alias_count": len(aliases & triggers), "control_candidates": controls}
    return {"inventory_sha256": hashlib.sha256(inventory.read_bytes()).hexdigest(),
        "stp_sha256": hashlib.sha256(stp.read_bytes()).hexdigest(), "scopes": scopes,
        "external_read_trigger_coverage": {str(bit): {
            "data_input_named": f"u_capcxl|trace_cfg_detail_pf0[{bit}]" in captured,
            "trigger_input_named": f"u_capcxl|trace_cfg_detail_pf0[{bit}]" in triggers}
            for bit in (482, 484, 485, 486)},
        "hardware_positive_control_passed": False, "wire_completion_proven": False,
        "limits": ["Fitted register existence and clock membership do not prove protocol semantics.",
            "Alias overlap measures named STP inputs, not dynamic transaction coverage.",
            "Configuration offsets may select different internal paths; a successful read is not write-path proof."]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--stp", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.inventory, args.stp)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: {k: v for k, v in value.items() if k != "control_candidates"}
        for key, value in result["scopes"].items()}, indent=2))
