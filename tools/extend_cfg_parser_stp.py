"""Add adjacent RX parser stages to the existing native packet collectors.

Register discovery is connectivity-only. A new fit must qualify every added
register against its acquisition clock before this image is used on hardware.
"""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET
from set_cfg_packet_trigger import conditions, configure


def select_nodes(rows, segment, boundary_only=False):
    selected = set()
    for row in rows:
        node = row["rtl_alias"]
        parent, leaf = node.rsplit("|", 1)
        if parent.endswith("|cxl_io_rx_multi_segment"):
            keep = ((leaf.startswith(f"rx_st_{segment}_") and
                     not leaf.startswith(f"rx_st_{segment}_data_d[")) or
                    leaf.startswith(f"dup_rx_st_{segment}_") or
                    leaf in {"next_cc_en", "temp_hvalid"})
        elif parent.endswith(f"|cxl_io_rx_avst_parser_inst{segment}"):
            keep = (leaf.startswith("rx_st_") or leaf.startswith("usr_") or
                    leaf in {"parse_trg", "pass_through_trg", "bus_device_trg",
                             "first_mem_packet", "rcrb_detected_o", "rcrb_addr_size_4DW_o"})
            # Retain full payload at EHP, parser input and parser dispatch.
            # The downstream memory-return duplicate is outside CfgWr dispatch.
            if leaf.startswith("rx_st_data_mrrip_o["):
                keep = False
            # These aliases were registers in the discovery fit, but became
            # combinational/merged signals in the instrumented fit. Capture
            # their registered stage outputs, not an unqualified alias.
            if (leaf.startswith("rx_st_hdr_mrrip_c[") or
                    leaf in {"rx_st_hvalid_mrrip_c", "rx_st_sop_c"}):
                keep = False
        else:
            keep = False
        if boundary_only and keep:
            if parent.endswith("|cxl_io_rx_multi_segment"):
                keep = bool(re.fullmatch(
                    rf"dup_rx_st_{segment}_(hvalid|hdr\[\d+\])|rx_st_{segment}_(dvalid|sop|eop|passthrough|empty)_d(\[\d+\])?", leaf))
            else:
                # Internal decision-register taps can prevent useful retiming
                # and add fanout to the cross-segment RCRB comparator path.
                keep = bool(re.fullmatch(
                    r"rx_st_(hvalid|dvalid|sop|eop|passthrough|hdr|data|empty)_[dpo](\[\d+\])?", leaf))
        if keep:
            if "~" in node:
                raise ValueError("physical duplicate supplied as RTL alias")
            selected.add(node)
    required = (f"dup_rx_st_{segment}_hvalid", f"rx_st_{segment}_dvalid_d",
                 "rx_st_hvalid_d", "rx_st_hvalid_p", "rx_st_hvalid_o",
                 "rx_st_dvalid_d", "rx_st_dvalid_p", "rx_st_dvalid_o")
    if not boundary_only:
        required += ("parse_trg", "pass_through_trg")
    for leaf in required:
        if sum(n.endswith("|" + leaf) for n in selected) != 1:
            raise ValueError(f"missing or ambiguous parser stage {segment}: {leaf}")
    return selected


def align_tx_to_rx0(tree, manifest):
    rx = next(p for p in manifest["instances"] if p["name"] == "cfg_path_4")
    desired = conditions(rx["trigger_node"], "read-id")
    for name in ("cfg_path_2", "cfg_path_3"):
        profiles = [p for p in manifest["instances"] if p["name"] == name]
        if len(profiles) != 1:
            raise ValueError("missing full TX snapshot collector")
        entry = profiles[0]
        if (not entry["trigger_scope"].startswith("native_tx_snapshot_segment") or
                entry["clock_domain"] != rx["clock_domain"] or
                entry["constraint_period_ns"] != rx["constraint_period_ns"]):
            raise ValueError("TX and RX trigger clocks/topology must match")
        sigset = tree.getroot().find(f"instance[@name='{name}']/signal_set")
        trigger = sigset.find("signal_vec/trigger_input_vec")
        trigger.clear()
        for index, node in enumerate(desired):
            ET.SubElement(trigger, "wire", {"name": node, "tap_mode": "classic"})
            for section in sigset.find("presentation"):
                if section.tag not in {"unified_setup_data_view", "setup_view", "data_view"}:
                    continue
                if any(item.get("name") == node for item in section):
                    raise ValueError("RX trigger unexpectedly present in TX snapshot")
                ET.SubElement(section, "net" if section.tag == "data_view" else "node", {
                    "name": node, "tap_mode": "classic", "type": "unknown",
                    "duplicate_name_allowed": "false", "is_data_input": "false",
                    "is_trigger_input": "true", "is_storage_input": "false",
                    "is_node_valid": "true", "data_index": "0",
                    "trigger_index": str(index), "storage_index": "0",
                    "is_selected": "false", "level-0": "dont_care",
                    "pwr_level-0": "dont_care"})
        configure(sigset, desired)
        entry["trigger_node"] = rx["trigger_node"]
        entry["trigger_nodes"] = list(desired)
        entry["trigger_match"] = dict(rx["trigger_match"])
        entry["trigger_scope"] += "_rx0_request"
    manifest["limits"].append(
        "TX windows trigger on an exact RX segment-0 request, not TX activity. "
        "Requests on RX segments 1-3 are not TX-window qualified by this profile. "
        "All native TX segments remain sampled; finite post-trigger depth is not a timeout bound.")


def extend(stp, manifest_path, inventory, output, align_tx=False, rx0_boundaries_only=False):
    out_manifest = output.with_suffix(".manifest.json")
    out_clocks = output.with_suffix(".parser-clocks.tsv")
    if output.exists() or out_manifest.exists() or out_clocks.exists():
        raise ValueError("refusing to overwrite diagnostic evidence")
    tree = ET.parse(stp)
    manifest = json.loads(manifest_path.read_text())
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    additions = {}
    for segment in range(4):
        name = f"cfg_path_{4 + segment}"
        matches = [i for i in manifest["instances"] if i["name"] == name]
        if len(matches) != 1:
            raise ValueError(f"missing native RX collector {name}")
        entry = matches[0]
        if entry["trigger_scope"] != f"native_ehp_rx_segment{segment}_candidate":
            raise ValueError("unexpected base topology")
        instance = tree.getroot().find(f"instance[@name='{name}']")
        sigset = instance.find("signal_set")
        data = sigset.find("signal_vec/data_input_vec")
        old = {wire.get("name") for wire in data}
        if old != set(entry["nodes"]):
            raise ValueError("manifest does not match base STP")
        selected = (set() if rx0_boundaries_only and segment != 0 else
                    select_nodes(rows, segment, boundary_only=rx0_boundaries_only))
        new = sorted(selected - old)
        if len(old) + len(new) > 2048:
            raise ValueError(f"collector {name} exceeds the 2048-bit diagnostic budget")
        for index, node in enumerate(new, len(old)):
            ET.SubElement(data, "wire", {"name": node, "tap_mode": "classic"})
            attrs = {"name": node, "tap_mode": "classic", "type": "unknown",
                     "duplicate_name_allowed": "false", "is_data_input": "true",
                     "is_trigger_input": "false", "is_storage_input": "false",
                     "is_node_valid": "true", "data_index": str(index),
                     "trigger_index": "0", "storage_index": "0",
                     "is_selected": "false", "level-0": "dont_care",
                     "pwr_level-0": "dont_care"}
            for section in sigset.find("presentation"):
                if section.tag in {"unified_setup_data_view", "setup_view", "data_view"}:
                    ET.SubElement(section, "net" if section.tag == "data_view" else "node", attrs)
        entry["nodes"] += new
        entry["sample_bits"] = len(entry["nodes"])
        desired = conditions(entry["trigger_node"], "read-id")
        triggers = sigset.find("signal_vec/trigger_input_vec")
        triggers.clear()
        for node in desired:
            if node not in entry["nodes"]:
                raise ValueError("request filter field absent from capture")
            ET.SubElement(triggers, "wire", {"name": node, "tap_mode": "classic"})
        configure(sigset, desired)
        entry["trigger_nodes"] = list(desired)
        entry["trigger_match"] = {"probe": "read-id", "bdf": "01:00.0", "offset": "000"}
        additions[name] = new
    if align_tx:
        align_tx_to_rx0(tree, manifest)
    manifest["status"] = "generated_not_fitted"
    manifest["hardware_positive_control_passed"] = False
    manifest["wire_completion_proven"] = False
    manifest["parser_added_nodes"] = additions
    if rx0_boundaries_only:
        manifest["limits"].append(
            "Only RX0 parser register boundaries are instrumented. Internal RCRB/parse decision "
            "registers and RX1-3 parser stages are not observed. Native RX1-3 remain observable. "
            "This smaller profile is not timing-qualified until a new fit and STA pass.")
    manifest["limits"].append("Added parser aliases are clock-unqualified candidates until post-fit clock verification.")
    for path in (stp, manifest_path, inventory):
        manifest["source_sha256"][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    out_manifest.write_text(json.dumps(manifest, indent=2) + "\n")
    with out_clocks.open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(("rtl_alias", "clock_domain", "period_ns"))
        for entry in manifest["instances"]:
            for node in additions.get(entry["name"], []):
                writer.writerow((node, entry["clock_domain"], entry["constraint_period_ns"]))
    return {name: len(nodes) for name, nodes in additions.items()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("stp", "manifest", "inventory", "output"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    parser.add_argument("--align-tx-to-rx0", action="store_true")
    parser.add_argument("--rx0-boundaries-only", action="store_true")
    args = parser.parse_args()
    print(json.dumps(extend(args.stp, args.manifest, args.inventory, args.output,
                           args.align_tx_to_rx0, args.rx0_boundaries_only)))
