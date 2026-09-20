"""Capture RX FIFO and internal error boundaries without changing packet logic."""
import argparse
import csv
import hashlib
import json
import re
from pathlib import Path
import xml.etree.ElementTree as ET

from extend_cfg_parser_stp import align_tx_to_rx0
from set_cfg_packet_trigger import conditions, configure


def require_vector(nodes, suffix, width):
    expected = set(range(width)) if isinstance(width, int) else set(width)
    matches = [(n.rsplit("[", 1)[0], int(m[1])) for n in nodes
               if (m := re.search(re.escape(suffix) + r"\[(\d+)\]$", n))]
    if len({base for base, _ in matches}) != 1 or {b for _, b in matches} != expected:
        raise ValueError("incomplete or ambiguous receive vector: " + suffix)


def add_nodes(sigset, entry, nodes):
    old = {w.get("name") for w in sigset.findall("signal_vec/data_input_vec/wire")}
    if old != set(entry["nodes"]):
        raise ValueError("manifest/data topology mismatch")
    new = sorted(set(nodes) - old)
    if len(old) + len(new) > 2048:
        raise ValueError("collector exceeds 2048-bit budget")
    for index, name in enumerate(new, len(old)):
        ET.SubElement(sigset.find("signal_vec/data_input_vec"), "wire",
                      {"name": name, "tap_mode": "classic"})
        for section in sigset.find("presentation"):
            if section.tag not in {"unified_setup_data_view", "setup_view", "data_view"}:
                continue
            ET.SubElement(section, "net" if section.tag == "data_view" else "node", {
                "name": name, "tap_mode": "classic", "type": "unknown",
                "duplicate_name_allowed": "false", "is_data_input": "true",
                "is_trigger_input": "false", "is_storage_input": "false",
                "is_node_valid": "true", "data_index": str(index),
                "trigger_index": "0", "storage_index": "0", "is_selected": "false",
                "level-0": "dont_care", "pwr_level-0": "dont_care"})
    entry["nodes"] += new
    entry["sample_bits"] = len(entry["nodes"])
    return new


def select(rows, group, entry):
    found = [r for r in rows if r["candidate_group"] == group
             and r["clock_domains"] == entry["clock_domain"]]
    if not found:
        raise ValueError("missing receive stage: " + group)
    if any(r["qualification"] != "single_clock_candidate_only" or
           float(r["periods_ns"]) != float(entry["constraint_period_ns"]) for r in found):
        raise ValueError("unqualified receive stage clock")
    return {r["rtl_alias"] for r in found}


def trigger(sigset, entry, desired):
    if not set(desired) <= set(entry["nodes"]):
        raise ValueError("trigger must be included in sampled data")
    vec = sigset.find("signal_vec/trigger_input_vec")
    vec.clear()
    for node in desired:
        ET.SubElement(vec, "wire", {"name": node, "tap_mode": "classic"})
    configure(sigset, desired)
    entry["trigger_nodes"] = list(desired)


def extend(stp, manifest_path, inventory, output):
    targets = [output, output.with_suffix(".manifest.json"),
               output.with_suffix(".parser-clocks.tsv")]
    if any(p.exists() for p in targets):
        raise ValueError("refusing to overwrite diagnostic evidence")
    tree = ET.parse(stp)
    manifest = json.loads(manifest_path.read_text())
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    entries = {p["name"]: p for p in manifest["instances"]}
    if set(entries) != {f"cfg_path_{i}" for i in range(9)} or len(manifest["instances"]) != 9:
        raise ValueError("expected nine unique native collectors")
    additions = {}
    cam = select(rows, "receive_fifo_candidate", entries["cfg_path_0"])
    starts = [n for n in cam if n.endswith("|cmb_rx_sop")]
    if len(starts) != 1:
        raise ValueError("ambiguous CAM FIFO start")
    for name, groups in {
        "cfg_path_0": ["receive_fifo_candidate"],
        "cfg_path_1": ["receive_queue_candidate", "receive_error_candidate"],
        "cfg_path_4": ["receive_fifo_candidate"],
    }.items():
        entry = entries[name]
        selected = set().union(*(select(rows, g, entry) for g in groups))
        required = {
            "cfg_path_0": [("|cmb_rx_hdr", 128), ("|cmb_rx_data", 512)],
            "cfg_path_1": [("|hq_hdrout0_i", set(range(195)) - set(range(128, 134))),
                           ("|hq_hdrout1_i", set(range(195)) - set(range(128, 134))),
                           ("|err_hdr", range(32, 160))],
            "cfg_path_4": [("|pld_if_i_ff.rx_st_hdr_s0_o", 128), ("|pld_if_i_ff.rx_st_data_s0_o", 256)],
        }
        for suffix, width in required[name]:
            require_vector(selected, suffix, width)
        if name in {"cfg_path_0", "cfg_path_1"}:
            if entry["clock_domain"] != entries["cfg_path_0"]["clock_domain"]:
                raise ValueError("CAM trigger crossing acquisition clock")
            # Retain the actual incoming header in both CAM collectors so a
            # background packet cannot silently be attributed to the target.
            selected.update(n for n in cam if n.endswith("|cmb_rx_sop") or "|cmb_rx_hdr[" in n)
        sigset = tree.getroot().find(f"instance[@name='{name}']/signal_set")
        additions[name] = add_nodes(sigset, entry, selected)
        if name in {"cfg_path_0", "cfg_path_1"}:
            trigger(sigset, entry, {starts[0]: 1})
            entry["trigger_node"] = starts[0]
            entry["trigger_scope"] = "native_cam_receive_start_candidate"
            entry["trigger_match"] = {"probe": "any-cam-fifo-start", "not_request_filtered": True}
    for segment in range(4):
        entry = entries[f"cfg_path_{4 + segment}"]
        sigset = tree.getroot().find(f"instance[@name='{entry['name']}']/signal_set")
        trigger(sigset, entry, conditions(entry["trigger_node"], "read-id"))
        entry["trigger_match"] = {"probe": "read-id", "bdf": "01:00.0", "offset": "000"}
    align_tx_to_rx0(tree, manifest)
    manifest.update(status="generated_not_fitted", hardware_positive_control_passed=False,
                    wire_completion_proven=False, receive_added_nodes=additions)
    manifest["raw_vector_coverage"] = {
        "hq_hdrout0_i": {"observed_ranges": [[0, 127], [134, 194]], "unobserved_bits": list(range(128, 134))},
        "hq_hdrout1_i": {"observed_ranges": [[0, 127], [134, 194]], "unobserved_bits": list(range(128, 134))},
        "err_hdr": {"observed_ranges": [[32, 159]], "lower_bits_not_sampled": list(range(32))},
        "err_info": {"observed_bits": [0, 1, 8, 13], "not_a_complete_vector": True},
    }
    manifest["limits"].extend([
        "CAM collectors trigger on any FIFO SOP, not the exact native RX request. Compare raw headers before attribution.",
        "CAM and HIP clocks are independent; their sample indices are not a common latency axis.",
        "Vendor queue headers and partial error vectors are preserved raw, not decoded by assumption.",
        "RX FIFO stage 0 is sampled; other segment FIFO stages are not covered by this diagnostic.",
        "The legacy parser-clocks.tsv file now qualifies all added receive aliases in the same CXL configuration scope."])
    for path in (stp, manifest_path, inventory):
        manifest["source_sha256"][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    targets[1].write_text(json.dumps(manifest, indent=2) + "\n")
    with targets[2].open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(("rtl_alias", "clock_domain", "period_ns"))
        for name, nodes in additions.items():
            for node in nodes:
                writer.writerow((node, entries[name]["clock_domain"], entries[name]["constraint_period_ns"]))
    return {name: len(nodes) for name, nodes in additions.items()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("stp", "manifest", "inventory", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(extend(args.stp, args.manifest, args.inventory, args.output)))
