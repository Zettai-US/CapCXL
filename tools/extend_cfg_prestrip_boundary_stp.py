"""Add the fitted AIB-to-EHP pre-strip TLP boundary to native RX0 capture."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET

from extend_cfg_receive_stp import add_nodes


VECTOR_BITS = {
    "st_bar": set(range(3)),
    "st_data": set(range(512)),
    "st_eop_dwposition": set(range(2)),
    "st_eop_p_dwposition": set(range(2)),
    "st_eop_p_position": set(range(2)),
    "st_eop_position": set(range(2)),
    "st_passthrough": {0},
    "st_pfnum": set(range(3)),
    "st_prefix": set(range(32)),
    "st_prefix_valid": {0},
    "st_pt_parity": {0},
    "st_sop_position": set(range(2)),
}
SCALARS = {"st_begin", "st_end", "st_eop", "st_eop_p", "st_sop"}
EXPECTED_BITS = sum(map(len, VECTOR_BITS.values())) + len(SCALARS)


def load_inventory(path, clock, period):
    with path.open(newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        if reader.fieldnames != ["physical_register", "rtl_alias", "clock_domain", "period_ns"]:
            raise ValueError("invalid pre-strip inventory header")
        rows = list(reader)

    pattern = re.compile(
        r"(.+\|u_rnr_full_aib2ehp\|pend_sopeop_ff)\."
        r"(st_[A-Za-z0-9_]+)(?:\[(\d+)\])?$")
    matches = []
    for row in rows:
        match = pattern.fullmatch(row["rtl_alias"])
        if match:
            matches.append((row, match))
    bases = {match.group(1) for _, match in matches}
    if len(bases) != 1:
        raise ValueError("ambiguous or missing fitted pre-strip hierarchy")
    base = bases.pop()

    selected = set()
    for vector, expected in VECTOR_BITS.items():
        copies = [(row, match) for row, match in matches if match.group(2) == vector]
        found = {int(match.group(3)) for _, match in copies if match.group(3) is not None}
        if found != expected or any(match.group(3) is None for _, match in copies):
            raise ValueError(f"unexpected fitted coverage for {vector}: {sorted(found ^ expected)}")
        for row, _ in copies:
            if row["clock_domain"] != clock or float(row["period_ns"]) != float(period):
                raise ValueError("unqualified pre-strip clock: " + row["rtl_alias"])
            selected.add(row["rtl_alias"])

    for scalar in SCALARS:
        copies = [(row, match) for row, match in matches if match.group(2) == scalar]
        aliases = {row["rtl_alias"] for row, _ in copies}
        if len(aliases) != 1 or any(match.group(3) is not None for _, match in copies):
            raise ValueError("unexpected fitted scalar coverage for " + scalar)
        for row, _ in copies:
            if row["clock_domain"] != clock or float(row["period_ns"]) != float(period):
                raise ValueError("unqualified pre-strip clock: " + row["rtl_alias"])
            selected.add(row["rtl_alias"])

    if len(selected) != EXPECTED_BITS:
        raise ValueError(f"expected {EXPECTED_BITS} unique pre-strip aliases, got {len(selected)}")
    return base, selected


def extend(stp, manifest_path, inventory, register_clocks, output):
    targets = [output, output.with_suffix(".manifest.json"),
               output.with_suffix(".parser-clocks.tsv"), output.with_suffix(".prestrip-clocks.tsv")]
    if any(path.exists() for path in targets):
        raise ValueError("refusing to overwrite diagnostic evidence")
    tree = ET.parse(stp)
    manifest = json.loads(manifest_path.read_text())
    entries = {entry["name"]: entry for entry in manifest["instances"]}
    if len(entries) != 9 or set(entries) != {f"cfg_path_{i}" for i in range(9)}:
        raise ValueError("expected nine unique native collectors")
    entry = entries["cfg_path_4"]
    base, selected = load_inventory(
        inventory, entry["clock_domain"], entry["constraint_period_ns"])
    sigset = tree.getroot().find("instance[@name='cfg_path_4']/signal_set")
    if sigset is None:
        raise ValueError("missing native RX0 collector")
    old_bits = entry["sample_bits"]
    added = add_nodes(sigset, entry, selected)
    if len(added) != EXPECTED_BITS:
        raise ValueError("pre-strip nodes unexpectedly overlap existing collector")

    manifest.update(status="generated_not_fitted", hardware_positive_control_passed=False,
                    wire_completion_proven=False)
    manifest["prestrip_boundary_capture"] = {
        "collector": "cfg_path_4",
        "hierarchy": base,
        "stage": "AIB-to-EHP pending packet before digest strip or normalization",
        "added_bits": len(added),
        "collector_bits_before": old_bits,
        "collector_bits_after": entry["sample_bits"],
        "clock_qualified": False,
        "fitted_connections_verified": False,
        "board_capture_verified": False,
        "vector_coverage": {name: sorted(bits) for name, bits in VECTOR_BITS.items()},
        "scalar_coverage": sorted(SCALARS),
    }
    manifest["limits"].extend([
        "This is a read-only diagnostic tap and does not repair packet handling.",
        "Raw pre-strip bit order is preserved; no PCIe wire byte order is assumed.",
        "Clock qualification, fitted Signal Tap connectivity, and matched live attribution are separate gates.",
        "A valid digest must be checked against the exact captured request before any functional RTL change.",
    ])
    for path in (stp, manifest_path, inventory, register_clocks):
        manifest["source_sha256"][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    targets[1].write_text(json.dumps(manifest, indent=2) + "\n")
    shutil.copyfile(register_clocks, targets[2])
    with targets[3].open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(("rtl_alias", "clock_domain", "period_ns"))
        for node in sorted(selected):
            writer.writerow((node, entry["clock_domain"], entry["constraint_period_ns"]))
    return {"added_bits": len(added), "collector_bits": entry["sample_bits"],
            "data_bits": len(VECTOR_BITS["st_data"]), "fitted_or_board_qualified": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("stp", "manifest", "inventory", "register-clocks", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(extend(args.stp, args.manifest, args.inventory,
                            args.register_clocks, args.output)))
