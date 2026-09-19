"""Generate independent basic-trigger native CSB and SBR read collectors."""
import argparse
import copy
import csv
import hashlib
import json
import re
from pathlib import Path
import xml.etree.ElementTree as ET


def native_packet_groups(rows, reference_groups):
    if not rows or any(r["qualification"] != "single_clock_candidate_only" for r in rows):
        raise ValueError("native packet inventory has unresolved clocks")
    cam, hip, _, external = reference_groups
    def group(selected, reference, trigger, scope):
        if not selected or any(r["clock_domains"] != reference[0] or
                               float(r["periods_ns"]) != reference[2] for r in selected):
            raise ValueError(f"native clock mismatch for {scope}")
        nodes = sorted({r["rtl_alias"] for r in selected})
        matches = [n for n in nodes if n.endswith(trigger)]
        if len(matches) != 1:
            raise ValueError(f"missing/ambiguous trigger for {scope}")
        return (*reference[:3], nodes, matches[0], scope)
    decode_pattern = re.compile(r"\|pdecode1\|(p_slcfg.*|p_tag[012]|p_reqid[012]|"
        r"p_3gioaddr.*|p_3giodata_i|p_3giordy_i|p_data[12]_g|p_addr.*|p_fbe.*|p_lbe.*|"
        r"p_length.*|p_PQopcode.*|p_PQcmdld.*|PQtag_i|PQreqid|PQaddr|PQfbe|PQlbe|"
        r"PQlength|PQcmdld_i|PQwr_rd_i|PGstatus)(\[\d+\])?$")
    decode = [r for r in rows if decode_pattern.search(r["rtl_alias"]) or
              r["candidate_group"] == "cfg_response_candidate" and float(r["periods_ns"]) == cam[2]]
    for suffix, width in (("p_tag1", 10), ("p_reqid1", 16)):
        bits = {int(m[1]) for r in decode if
                (m := re.search(r"\|" + suffix + r"\[(\d+)\]$", r["rtl_alias"]))}
        if bits != set(range(width)):
            raise ValueError(f"incomplete request field: {suffix}")
    groups = [group(decode, cam, "|p_slcfgrd1", "native_cfg_read_decode_candidate"),
              group(decode, cam, "|p_slcfgwr1", "native_cfg_write_decode_candidate")]
    rx_groups = []
    wrapper_roots = set()
    for segment in range(4):
        selected = [r for r in rows if re.search(
            rf"\|u_rnr_cxl_ehp_wrapper\|rx_st{segment}_[^|]+$", r["rtl_alias"])]
        for signal, width in (("hdr", 128), ("data", 256)):
            bits = {int(m[1]) for r in selected if
                    (m := re.search(rf"\|rx_st{segment}_{signal}\[(\d+)\]$", r["rtl_alias"]))}
            if bits != set(range(width)):
                raise ValueError(f"incomplete native RX {segment} {signal}")
        for r in selected:
            if "|u_rtile_mdx1|" not in r["rtl_alias"]:
                raise ValueError("unrecognized native wrapper hierarchy")
            wrapper_roots.add(r["rtl_alias"].split("|u_rtile_mdx1|")[0])
        rx_groups.append(group(selected, hip, f"|rx_st{segment}_hvalid",
                               f"native_ehp_rx_segment{segment}_candidate"))
    if len(wrapper_roots) != 1:
        raise ValueError("ambiguous native TX observer parent")
    prefix = next(iter(wrapper_roots)) + "|u_native_tx_observer"
    widths = {"hdr": 512, "data": 1024, "prefix": 128, "control": 32,
              "credit": 48, "empty": 12, "ready_history": 32, "cycles": 64}
    nodes = sorted(f"{prefix}|{signal}[{bit}]" for signal, width in widths.items()
                   for bit in range(width))
    for segment in (0, 2):
        groups.append((*hip[:3], nodes, f"{prefix}|control[{segment}]",
                       f"native_tx_snapshot_segment{segment}"))
    cycles = [f"{prefix}|cycles[{bit}]" for bit in range(64)]
    rx_groups = [(*g[:3], sorted(set(g[3]) | set(cycles)), *g[4:]) for g in rx_groups]
    return groups + rx_groups + [external]


def generate(inventory, template, clock_aliases, output, internal_inventory=None,
             internal_clock_aliases=None, packet_inventory=None):
    if output.exists() or output.with_suffix(".manifest.json").exists():
        raise ValueError("refusing to overwrite diagnostic topology")
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    with clock_aliases.open(newline="") as stream:
        clocks = list(csv.DictReader(stream, delimiter="\t"))
    csb = [row for row in rows if "|p0_csb2wire_inst|" in row["rtl_alias"]]
    if not csb or any(row["qualification"] != "single_clock_candidate_only" for row in csb):
        raise ValueError("missing or ambiguous native CSB clock evidence")
    tree = ET.parse(template)
    root = tree.getroot()
    original = root.find("instance")
    if original is None:
        raise ValueError("template has no acquisition instance")
    sbr_original = next((instance for instance in root.findall("instance")
        if any(wire.get("name", "").endswith("trace_cfg_detail_pf0[482]")
            for wire in instance.findall("signal_set/signal_vec/trigger_input_vec/wire"))), None)
    if sbr_original is None:
        raise ValueError("template has no qualified external AVMM acquisition instance")
    sbr_clock = sbr_original.find("signal_set/clock").get("name")
    sbr_nodes = {wire.get("name") for wire in sbr_original.findall("signal_set/signal_vec/data_input_vec/wire")
        if any(part in wire.get("name", "") for part in (
            "|trace_cfg_detail_pf0[", "|ip2cafu_avmm_", "|cafu2ip_avmm_", "|u_cfg_trace_pf0|"))}
    for instance in list(root.findall("instance")):
        root.remove(instance)
    display = root.find("display_tree")
    display.clear()
    display.set("gui_logging_enabled", "0")
    groups = []
    for period, trigger_suffix, scope in (
        (2.222, "|csb_ep_inst|csbendpoint|sbebase|sbcport|sbcingress|pcmsgip", "csb_ingress_candidate"),
        (4.0, "|cii_inst|cii_req_int", "cii_request_candidate"),
        (4.0, "|avmm_inst|pld_avmm_req_valid", "csb_avmm_request_candidate"),
    ):
        selected = [row for row in csb if float(row["periods_ns"]) == period]
        domains = {row["clock_domains"] for row in selected}
        if len(domains) != 1:
            raise ValueError(f"missing or ambiguous domain for {scope}")
        domain = next(iter(domains))
        nodes = sorted({row["rtl_alias"] for row in selected})
        triggers = [node for node in nodes if node.endswith(trigger_suffix)]
        if len(triggers) != 1:
            raise ValueError(f"missing or ambiguous request trigger for {scope}")
        aliases = sorted({row["node"] for row in clocks
            if row["clock_domain"] == domain and float(row["period_ns"]) == period
            and "~" not in row["node"]})
        if not aliases:
            raise ValueError(f"no observable native clock alias for {scope}")
        groups.append((domain, aliases[0], period, nodes, triggers[0], scope))
    adapter = [row for row in rows if "|csb2wire_adapter_inst|" in row["rtl_alias"]]
    if not adapter or any(row["qualification"] != "single_clock_candidate_only" or float(row["periods_ns"]) != 8.0 for row in adapter):
        raise ValueError("missing or ambiguous SBR adapter evidence")
    sbr_nodes.update(row["rtl_alias"] for row in adapter)
    read_trigger = "u_capcxl|trace_cfg_detail_pf0[484]"
    if read_trigger not in sbr_nodes:
        raise ValueError("missing source-qualified external read offer")
    groups.append((adapter[0]["clock_domains"], sbr_clock, 8.0,
        sorted(sbr_nodes), read_trigger, "external_read_offer"))
    if internal_inventory is not None:
        if internal_clock_aliases is None:
            raise ValueError("internal capture requires independent clock alias evidence")
        with internal_inventory.open(newline="") as stream:
            internal = list(csv.DictReader(stream, delimiter="\t"))
        with internal_clock_aliases.open(newline="") as stream:
            internal_clocks = list(csv.DictReader(stream, delimiter="\t"))
        if not internal or any(row["qualification"] != "single_clock_candidate_only"
                               for row in internal):
            raise ValueError("missing or ambiguous internal clock evidence")
        external_group = groups[-1]
        groups = []
        for period, suffix, scope in (
            (6.666, "|pdecode1|p_slcfgrd1", "internal_read_decode_stage1_candidate"),
            (2.222, "|core_tx_st_hvalid_s0_ii_f", "internal_tx_header_segment0_candidate"),
            (2.222, "|core_tx_st_hvalid_s2_ii_f", "internal_tx_header_segment2_candidate"),
        ):
            selected = [row for row in internal if float(row["periods_ns"]) == period]
            domains = {row["clock_domains"] for row in selected}
            if len(domains) != 1:
                raise ValueError(f"missing or ambiguous internal domain for {scope}")
            domain = next(iter(domains))
            # Preserve generation-array indices in the hierarchy, strip only
            # fitted duplicate suffixes as recorded by the inventory tool.
            nodes = sorted({row["rtl_alias"] for row in selected})
            triggers = [node for node in nodes if node.endswith(suffix)]
            aliases = {row["node"] for row in internal_clocks
                       if row["clock_domain"] == domain
                       and float(row["constraint_period_ns"]) == period}
            if len(triggers) != 1 or len(aliases) != 1:
                raise ValueError(f"missing or ambiguous internal trigger/clock for {scope}")
            groups.append((domain, next(iter(aliases)), period, nodes, triggers[0], scope))
        # Keep the previously qualified application read control, and add
        # SBR-domain internal candidates without assuming they are on its route.
        sbr_internal = [row for row in internal if float(row["periods_ns"]) == 8.0]
        if any(row["clock_domains"] != external_group[0] for row in sbr_internal):
            raise ValueError("internal SBR candidates do not match the qualified read clock")
        nodes = sorted(set(external_group[3]) | {row["rtl_alias"] for row in sbr_internal})
        groups.append((*external_group[:3], nodes, *external_group[4:]))
    if packet_inventory is not None:
        if internal_inventory is None:
            raise ValueError("packet capture requires independently verified internal clocks")
        with packet_inventory.open(newline="") as stream:
            packet_rows = list(csv.DictReader(stream, delimiter="\t"))
        # Prior fitted aliases may be merged away in a different diagnostic fit.
        # They remain candidates only; exact new synthesis connections are gated.
        packet_rows.extend(r for r in rows if "|u_rnr_cxl_ehp_wrapper|rx_st" in r["rtl_alias"])
        groups = native_packet_groups(packet_rows, groups)
    manifest = {"version": 1, "status": "generated_not_fitted", "depth": 4096,
        "cross_trigger_master": None, "instances": [], "source_sha256": {
            str(path): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in (inventory, template, clock_aliases)},
        "hardware_positive_control_passed": False, "wire_completion_proven": False,
        "limits": ["Vendor CSB/CII nodes are protocol candidates; internal encodings are not decoded.",
            "Native clocks are independent, not a synchronized end-to-end latency axis.",
            "Reinstrumentation requires exact connectivity, fit and timing qualification.",
            "Only known-successful configuration reads are authorized for this image test."]}
    if internal_inventory is not None:
        manifest["profile"] = "internal_cfg_read_control"
        for path in (internal_inventory, internal_clock_aliases):
            manifest["source_sha256"][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
        manifest["limits"].append("Internal TX valid is not a decoded completion or proof of host receipt.")
    if packet_inventory is not None:
        manifest["profile"] = "native_cfg_packets"
        manifest["source_sha256"][str(packet_inventory)] = hashlib.sha256(packet_inventory.read_bytes()).hexdigest()
        manifest["limits"].extend([
            "TX snapshot is one HIP clock after the actual ports; every field is sampled unconditionally together.",
            "Full TX bits are preserved registers driven by actual ports, including constant bits; exact fit resolution is mandatory.",
            "Ready history and credit updates are raw observations, not a fabricated packet-accepted or sent flag."])
        manifest["hip_cycle_reference"] = {
            "scope": "native_ehp_rx_and_native_tx_snapshot",
            "width": 64, "epoch": "FPGA configuration; no warm-reset erasure",
            "boundary_latency": "TX snapshots are registered one HIP clock after input ports",
            "physical_wire_latency_proven": False}
    for index, (domain, clock, period, nodes, trigger_node, scope) in enumerate(groups):
        name = f"cfg_path_{index}"
        instance = copy.deepcopy(original)
        instance.set("name", name)
        instance.find("node_ip_info").set("instance_id", str(index))
        signal_set = instance.find("signal_set")
        signal_set.set("name", "signal_set_1")
        signal_set.find("clock").set("name", clock)
        config = signal_set.find("config")
        config.set("sample_depth", "4096")
        config.set("pipeline_level", "1")
        config.set("trigger_in_enable", "no")
        config.set("trigger_in_node", "")
        config.set("trigger_out_enable", "no")
        config.set("trigger_out_node", "")
        for tag in ("trigger_input_vec", "data_input_vec", "storage_qualifier_input_vec"):
            vector = signal_set.find(f"signal_vec/{tag}")
            vector.clear()
            for node in [trigger_node] if tag == "trigger_input_vec" else nodes if tag == "data_input_vec" else []:
                ET.SubElement(vector, "wire", {"name": node, "tap_mode": "classic"})
        presentation = signal_set.find("presentation")
        signal_set.remove(presentation)
        presentation = ET.SubElement(signal_set, "presentation")
        sections = [ET.SubElement(presentation, tag) for tag in ("unified_setup_data_view", "data_view", "setup_view")]
        for data_index, node in enumerate(nodes):
            attrs = {"name": node, "tap_mode": "classic", "type": "unknown",
                "duplicate_name_allowed": "false", "is_data_input": "true",
                "is_trigger_input": "true" if node == trigger_node else "false",
                "is_storage_input": "false", "is_node_valid": "true",
                "data_index": str(data_index), "trigger_index": "0", "storage_index": "0",
                "is_selected": "false", "level-0": "high" if node == trigger_node else "dont_care",
                "pwr_level-0": "dont_care"}
            for section in sections:
                ET.SubElement(section, "node" if section.tag != "data_view" else "net", attrs)
        ET.SubElement(presentation, "trigger_in_editor")
        ET.SubElement(presentation, "trigger_out_editor")
        trigger = signal_set.find("trigger")
        trigger.set("name", "trigger_1")
        trigger.set("trigger_in", "dont_care")
        trigger.set("trigger_out", "dont_care")
        trigger.set("position", "center")
        trigger.set("storage_mode", "off")
        events = trigger.find("events")
        events.set("use_custom_flow_control", "no")
        for custom in events.findall("custom_flow_control"):
            events.remove(custom)
        levels = events.findall("level")
        if len(levels) != 1:
            raise ValueError("expected one basic trigger level")
        level = levels[0]
        level.clear()
        level.set("type", "basic")
        level.text = f"'{trigger_node}' == high\n"
        ET.SubElement(level, "power_up", {"enabled": "yes"})
        ET.SubElement(level, "op_node")
        for qualifier in trigger.findall("storage_qualifier_events/storage_qualifier_level"):
            qualifier.clear()
            qualifier.set("type", "basic")
            ET.SubElement(qualifier, "power_up")
            ET.SubElement(qualifier, "op_node")
        root.append(instance)
        ET.SubElement(display, "display_branch", {"instance": name,
            "signal_set": "USE_GLOBAL_TEMP", "trigger": "USE_GLOBAL_TEMP"})
        manifest["instances"].append({"name": name, "clock_node": clock,
            "clock_domain": domain, "constraint_period_ns": str(period),
            "nodes": nodes, "sample_bits": len(nodes), "trigger_node": trigger_node,
            "trigger_scope": scope})
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    output.with_suffix(".manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("inventory", "template", "clock-aliases", "output"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    parser.add_argument("--internal-inventory", type=Path)
    parser.add_argument("--internal-clock-aliases", type=Path)
    parser.add_argument("--packet-inventory", type=Path)
    args = parser.parse_args()
    result = generate(args.inventory, args.template, args.clock_aliases, args.output,
                      args.internal_inventory, args.internal_clock_aliases, args.packet_inventory)
    print(json.dumps({"instances": [{key: value for key, value in item.items() if key != "nodes"}
        for item in result["instances"]]}, indent=2))
