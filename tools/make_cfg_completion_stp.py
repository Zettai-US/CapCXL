#!/usr/bin/env python3
"""Adapt the installed Intel template using reviewed native-clock netlist taps."""
import argparse
import copy
import csv
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET

REQUIRED = {
    "rx_parser", "request_decode", "cfg_write", "cfg_register_access",
    "cfg_response", "completion_arbiter", "completion_build",
    "completion_queue", "tx_fifo", "tx_credit", "tx_hip_boundary", "error",
}


def generate(inventory, template, output, depth=4096, clock_aliases=None):
    if depth not in (1024, 2048, 4096, 8192, 16384):
        raise ValueError("unsupported capture depth")
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    if not rows or any(not row.get("clock_domain") for row in rows):
        raise ValueError("empty/incomplete native-clock inventory")
    missing = REQUIRED - {row["stage"] for row in rows}
    if missing:
        raise ValueError(f"missing required stages: {sorted(missing)}")
    groups = {}
    for row in rows:
        domain = row["clock_domain"]
        group = groups.setdefault(domain, {"clock": row["clock_input"],
            "period_ns": row["period_ns"], "nodes": {}})
        if group["clock"] != row["clock_input"]:
            raise ValueError(f"ambiguous capture clock in {domain}")
        group["nodes"][row["node"]] = row["stage"]
    if clock_aliases is not None:
        with clock_aliases.open(newline="") as stream:
            aliases = list(csv.DictReader(stream, delimiter="\t"))
        for domain, group in groups.items():
            matching = [row for row in aliases if row["clock_domain"] == domain]
            if len(matching) != 1 or float(matching[0]["constraint_period_ns"]) != float(group["period_ns"]):
                raise ValueError(f"missing/ambiguous/inconsistent clock alias for {domain}")
            group["clock"] = matching[0]["node"]
    # Add registered detail buses in the clock domain proven by the existing
    # per-PF lifetime monitor. Never guess that CAM/AVMM/HIP clocks are equal.
    for pf in (0, 1):
        matching = [row for row in rows if f"|u_cfg_trace_pf{pf}|" in row["node"]]
        if not matching:
            raise ValueError(f"no verified native clock for PF{pf} detail")
        domains = {row["clock_domain"] for row in matching}
        if len(domains) != 1:
            raise ValueError(f"PF{pf} has ambiguous native clocks")
        prefix = matching[0]["node"].split(f"|u_cfg_trace_pf{pf}|")[0]
        nodes = groups[next(iter(domains))]["nodes"]
        for bit in range(512):
            nodes[f"{prefix}|trace_cfg_detail_pf{pf}[{bit}]"] = "user_avmm_detail"
        request = "ip2cafu_avmm" if pf == 0 else "ip2csr_avmm"
        response = "cafu2ip_avmm" if pf == 0 else "csr2ip_avmm"
        widths = {f"{request}_address": 22, f"{request}_writedata": 64,
            f"{request}_byteenable": 8, f"{response}_readdata": 64}
        for signal, width in widths.items():
            for bit in range(width):
                nodes[f"{prefix}|{signal}[{bit}]"] = "user_avmm_raw"
        for signal in (f"{request}_read", f"{request}_write", f"{request}_rstn",
                f"{response}_waitrequest", f"{response}_readdatavalid"):
            nodes[f"{prefix}|{signal}"] = "user_avmm_raw"
    tree = ET.parse(template)
    root = tree.getroot()
    model = root.find("instance")
    if model is None:
        raise ValueError("Intel template contains no instance")
    root.remove(model)
    display = root.find("display_tree")
    display.clear()
    display.set("gui_logging_enabled", "0")
    manifest = {"version": 1, "status": "generated_not_fitted", "depth": depth,
        "inventory_sha256": hashlib.sha256(inventory.read_bytes()).hexdigest(),
        "template_sha256": hashlib.sha256(template.read_bytes()).hexdigest(),
        "instances": [], "limits": [
            "Classic tap aliases require Quartus synthesis/fitter resolution; no success-by-name assumption.",
            "HIP acceptance is not physical wire transmission or host receipt.",
            "Independent clock domains are not a synchronized latency measurement.",
            "4096 samples bound the retained interval; absence after the window is unknown, not timeout proof.",
            "Native header bit ordering and internal signal semantics require vendor validation before packet decoding."]}
    if clock_aliases is not None:
        manifest["clock_aliases_sha256"] = hashlib.sha256(clock_aliases.read_bytes()).hexdigest()
    for index, (domain, group) in enumerate(sorted(groups.items())):
        name = f"cfg_path_{index}"
        nodes = sorted(group["nodes"])
        write_triggers = [node for node in nodes if node.endswith("|p_slcfgwr1")]
        rx_triggers = [node for node in nodes if node.endswith("|rx_st_hvalid_o")]
        detail_triggers = [node for node in nodes if node.endswith("trace_cfg_detail_pf0[482]")]
        choices = write_triggers or rx_triggers or detail_triggers
        if not choices:
            raise ValueError(f"no meaningful request trigger in {domain}")
        trigger_node = choices[0]
        instance = copy.deepcopy(model)
        instance.set("name", name)
        instance.find("node_ip_info").set("instance_id", str(index))
        signal_set = instance.find("signal_set")
        signal_set.set("name", "signal_set_1")
        signal_set.find("clock").set("name", group["clock"])
        config = signal_set.find("config")
        config.set("sample_depth", str(depth))
        config.set("pipeline_level", "1")
        for tag in ("trigger_input_vec", "data_input_vec", "storage_qualifier_input_vec"):
            vec = signal_set.find(f"signal_vec/{tag}")
            vec.clear()
            selected = [trigger_node] if tag == "trigger_input_vec" else nodes if tag == "data_input_vec" else []
            for node in selected:
                ET.SubElement(vec, "wire", {"name": node, "tap_mode": "classic"})
        # The installed AVMM template includes setup-view metadata as well as
        # vectors. Retain explicit indices; compiler resolution is still required.
        presentation = signal_set.find("presentation")
        if presentation is not None:
            signal_set.remove(presentation)
        presentation = ET.SubElement(signal_set, "presentation")
        setup = ET.SubElement(presentation, "unified_setup_data_view")
        data_view = ET.SubElement(presentation, "data_view")
        for bit, node in enumerate(nodes):
            attrs = {"name": node, "tap_mode": "classic", "type": "unknown",
                "duplicate_name_allowed": "false", "is_data_input": "true",
                "is_trigger_input": "true" if node == trigger_node else "false",
                "is_storage_input": "false", "is_node_valid": "true",
                "data_index": str(bit), "trigger_index": "0", "storage_index": "0",
                "is_selected": "false",
                "level-0": "high" if write_triggers and node == trigger_node else "dont_care",
                "pwr_level-0": "dont_care"}
            ET.SubElement(setup, "node", attrs)
            ET.SubElement(data_view, "net", attrs)
        ET.SubElement(presentation, "trigger_in_editor")
        ET.SubElement(presentation, "trigger_out_editor")
        trigger = signal_set.find("trigger")
        trigger.set("name", "trigger_1")
        trigger.set("position", "center")
        trigger.set("storage_mode", "off")
        trigger.set("storage_qualifier_port_is_pin", "false")
        events = trigger.find("events")
        if len(events.findall("level")) != 1:
            raise ValueError("template must have exactly one trigger level")
        events.set("use_custom_flow_control", "no")
        for custom in events.findall("custom_flow_control"):
            events.remove(custom)
        level = trigger.find("events/level")
        for child in list(level):
            level.remove(child)
        level.attrib.pop("editor", None)
        level.set("type", "basic")
        level.text = f"'{trigger_node}' == high\n" if write_triggers else None
        ET.SubElement(level, "power_up", {"enabled": "yes"})
        ET.SubElement(level, "op_node")
        # Templates may contain storage expressions for unrelated example nodes.
        # An empty storage vector must not inherit those advanced IP conditions.
        for qualifier in trigger.findall("storage_qualifier_events/storage_qualifier_level"):
            qualifier.clear()
            qualifier.set("type", "basic")
            ET.SubElement(qualifier, "power_up")
            ET.SubElement(qualifier, "op_node")
        root.append(instance)
        ET.SubElement(display, "display_branch", {"instance": name,
            "signal_set": "USE_GLOBAL_TEMP", "trigger": "USE_GLOBAL_TEMP"})
        stages = {}
        for stage in group["nodes"].values():
            stages[stage] = stages.get(stage, 0) + 1
        manifest["instances"].append({"name": name, "clock_domain": domain,
            "clock_node": group["clock"], "constraint_period_ns": group["period_ns"],
            "trigger_node": trigger_node, "trigger_scope": "cfg_write_decode" if write_triggers else "any_rx_header" if rx_triggers else "user_write_offer",
            "sample_bits": len(nodes), "stages": stages, "nodes": nodes})
    # Retain a separate, proven basic trigger for each RX parser segment. This
    # avoids relying on advanced-expression serialization not accepted by 25.1.
    extra_instances = []
    for profile in list(manifest["instances"]):
        if profile["trigger_scope"] != "any_rx_header":
            continue
        triggers = [node for node in profile["nodes"] if node.endswith("|rx_st_hvalid_o")]
        profile["trigger_scope"] = "rx_segment_header"
        profile["rx_segment"] = 0
        original = next(item for item in root.findall("instance") if item.get("name") == profile["name"])
        for segment, node in enumerate(triggers[1:], start=1):
            name = f"{profile['name']}_rx{segment}"
            instance = copy.deepcopy(original)
            instance.set("name", name)
            instance.find("node_ip_info").set("instance_id", str(len(manifest["instances"]) + len(extra_instances)))
            trigger_vec = instance.find("signal_set/signal_vec/trigger_input_vec")
            trigger_vec.clear()
            ET.SubElement(trigger_vec, "wire", {"name": node, "tap_mode": "classic"})
            for section in ("unified_setup_data_view", "data_view"):
                for item in instance.findall(f"signal_set/presentation/{section}/*"):
                    item.set("is_trigger_input", "true" if item.get("name") == node else "false")
            root.append(instance)
            ET.SubElement(display, "display_branch", {"instance": name,
                "signal_set": "USE_GLOBAL_TEMP", "trigger": "USE_GLOBAL_TEMP"})
            cloned_profile = copy.deepcopy(profile)
            cloned_profile.update(name=name, trigger_node=node, rx_segment=segment)
            extra_instances.append(cloned_profile)
    manifest["instances"].extend(extra_instances)
    manifest["rx_capture_method"] = "Independent basic single-node trigger per parser segment; arm every instance together. Generate receive runtime conditions before acquisition. No unqualified advanced OR expression."
    # A single configuration-write decode fans out to the other native-clock
    # analyzers. Queue all instances with the supported multi-run Tcl interface.
    masters = [item for item in manifest["instances"] if item["trigger_scope"] == "cfg_write_decode"]
    if len(masters) != 1:
        raise ValueError("exactly one configuration-write trigger domain required")
    master = masters[0]["name"]
    receivers = [item["name"] for item in manifest["instances"] if item["name"] != master]
    for instance in root.findall("instance"):
        name = instance.get("name")
        config = instance.find("signal_set/config")
        trigger = instance.find("signal_set/trigger")
        if name == master:
            config.set("trigger_out_enable", "yes")
            config.set("trigger_out_node", f"{receivers[0]}|trigger_in")
            config.set("trigger_out_pin", "")
            trigger.set("trigger_out", "active high")
        else:
            config.set("trigger_in_enable", "yes")
            config.set("trigger_in_node", f"{master}|trigger_out")
            config.set("trigger_in_tap_mode", "classic")
            trigger.set("trigger_in", "rising edge")
            # No unrelated RX or absent external AVMM event may freeze early.
    manifest["arm_method"] = "Quartus STP run_multiple_start; enqueue each instance with run; run_multiple_end starts all instances together. GUI select-all/Run Analysis is also supported. Never use independent sequential run calls."
    manifest["cross_trigger_master"] = master
    mnemonics = root.find("mnemonics")
    if mnemonics is not None:
        root.remove(mnemonics)
        root.append(mnemonics)
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    output.with_suffix(".manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--template", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--depth", type=int, default=4096)
    parser.add_argument("--clock-aliases", type=Path)
    args = parser.parse_args()
    result = generate(args.inventory, args.template, args.output, args.depth, args.clock_aliases)
    print(json.dumps({"instances": [{k: v for k, v in item.items() if k != "nodes"}
        for item in result["instances"]]}, indent=2))
