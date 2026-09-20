"""Add the fitted EHP pre-unpack boundary to the native RX0 collector."""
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
    "o_rx_st_data": set(range(1024)) - {96},
    "o_rx_st_valid": {0},
    "o_rx_st_sop": {0, 1},
    "o_rx_st_eop": {0, 1},
    "o_rx_st_sop_position": set(range(4)),
    "o_rx_st_eop_position": set(range(9)) - {5},
    "o_rx_st_eop_DWposition": set(range(6)),
}
UNKNOWN_BITS = {"o_rx_st_data": [96], "o_rx_st_eop_position": [5]}


def load_inventory(path, clock, period):
    with path.open(newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        if reader.fieldnames != ["physical_register", "rtl_alias", "clock_domain", "period_ns"]:
            raise ValueError("invalid digest-boundary inventory header")
        rows = list(reader)
    aliases = {}
    for row in rows:
        aliases.setdefault(row["rtl_alias"], []).append(row)
    bases = set()
    for alias in aliases:
        match = re.fullmatch(r"(.+\|u_rnr_cxl_ehp_wrapper)\|o_rx_st_data\[(\d+)\]", alias)
        if match:
            bases.add(match[1])
    if len(bases) != 1:
        raise ValueError("ambiguous or missing fitted EHP hierarchy")
    base = bases.pop()
    selected = set()
    for vector, expected in VECTOR_BITS.items():
        found = set()
        for alias, copies in aliases.items():
            match = re.fullmatch(re.escape(base + "|" + vector) + r"\[(\d+)\]", alias)
            if not match:
                continue
            bit = int(match[1])
            found.add(bit)
            if any(row["clock_domain"] != clock or float(row["period_ns"]) != float(period)
                   for row in copies):
                raise ValueError("unqualified digest-boundary clock: " + alias)
            selected.add(alias)
        if found != expected:
            raise ValueError(f"unexpected fitted coverage for {vector}: {sorted(found ^ expected)}")
    return base, selected


def extend(stp, manifest_path, inventory, register_clocks, output):
    targets = [output, output.with_suffix(".manifest.json"),
               output.with_suffix(".parser-clocks.tsv"), output.with_suffix(".digest-clocks.tsv")]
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
    if len(added) != sum(len(bits) for bits in VECTOR_BITS.values()):
        raise ValueError("digest-boundary nodes unexpectedly overlap existing collector")
    manifest.update(status="generated_not_fitted", hardware_positive_control_passed=False,
                    wire_completion_proven=False)
    manifest["digest_boundary_capture"] = {
        "collector": "cfg_path_4",
        "hierarchy": base,
        "stage": "EHP output before native segment unpack",
        "added_bits": len(added),
        "collector_bits_before": old_bits,
        "collector_bits_after": entry["sample_bits"],
        "clock_qualified": False,
        "fitted_connections_verified": False,
        "board_capture_verified": False,
        "vector_coverage": {
            name: {"width": max(bits) + 1, "observed_bits": sorted(bits),
                   "unknown_bits": UNKNOWN_BITS.get(name, [])}
            for name, bits in VECTOR_BITS.items()
        },
    }
    manifest["limits"].extend([
        "EHP data bit 96 and EOP-position bit 5 have no fitted register alias; decoders must preserve them as unknown.",
        "The upstream EHP data layout is retained raw and is not assumed to be a PCIe wire byte order.",
        "A shared HIP acquisition clock gives one sample axis but does not prove the protected unpack transform latency.",
        "Fitted connectivity, clocks, a matched live request, and completion correlation remain separate gates.",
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
            "known_data_bits": len(VECTOR_BITS["o_rx_st_data"]),
            "fitted_or_board_qualified": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("stp", "manifest", "inventory", "register-clocks", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(extend(args.stp, args.manifest, args.inventory,
                            args.register_clocks, args.output)))
