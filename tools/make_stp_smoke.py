"""Minimal canonical Intel-template fixture, compiled on the real toolchain."""
from pathlib import Path
import argparse
import xml.etree.ElementTree as ET
from cfg_trigger_expression import set_or_condition

parser = argparse.ArgumentParser()
parser.add_argument("template", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--mnemonics-first", action="store_true")
parser.add_argument("--saved-settings", action="store_true")
parser.add_argument("--tap-mode", choices=("classic", "probeonly", "both"), default="classic")
parser.add_argument("--presentation", action="store_true")
parser.add_argument("--high-bit-trigger", action="store_true")
parser.add_argument("--or-trigger", action="store_true")
parser.add_argument("--signal", default="count")
args = parser.parse_args()
tree = ET.parse(args.template)
root = tree.getroot()
instance = root.find("instance")
signals = instance.find("signal_set")
signals.set("name", "signal_set_1")
signals.find("clock").set("name", "clk")
signals.find("clock").set("tap_mode", args.tap_mode)
signals.find("config").set("sample_depth", "4096")
for tag in ("trigger_input_vec", "data_input_vec", "storage_qualifier_input_vec"):
    vec = signals.find(f"signal_vec/{tag}")
    vec.clear()
    if tag != "storage_qualifier_input_vec":
        for bit in range(8):
            ET.SubElement(vec, "wire", {"name": f"{args.signal}[{bit}]", "tap_mode": args.tap_mode})
signals.find("trigger").set("name", "trigger_1")
if args.or_trigger:
    set_or_condition(signals.find("trigger/events/level"),
        [f"{args.signal}[{bit}]" for bit in range(8)], high=True)
if args.presentation:
    presentation = ET.SubElement(signals, "presentation")
    unified = ET.SubElement(presentation, "unified_setup_data_view")
    data = ET.SubElement(presentation, "data_view")
    for bit in range(8):
        attrs = {"name": f"{args.signal}[{bit}]", "tap_mode": args.tap_mode,
            "type": "register", "data_index": str(bit), "trigger_index": str(bit),
            "storage_index": "0", "duplicate_name_allowed": "false",
            "is_data_input": "true", "is_trigger_input": "true",
            "is_storage_input": "false", "is_node_valid": "true",
            "is_selected": "false", "level-0": "dont_care",
            "pwr_level-0": "dont_care"}
        if args.or_trigger or (args.high_bit_trigger and bit == 0):
            attrs["level-0"] = "high"
        ET.SubElement(unified, "node", attrs)
        ET.SubElement(data, "net", attrs)
    ET.SubElement(presentation, "trigger_in_editor")
    ET.SubElement(presentation, "trigger_out_editor")
if args.saved_settings:
    signals.set("global_temp", "0")
    signals.find("trigger").set("global_temp", "0")
    branch = root.find("display_tree/display_branch")
    branch.set("signal_set", "signal_set_1")
    branch.set("trigger", "trigger_1")
if args.mnemonics_first:
    root.remove(instance)
    root.append(instance)
ET.indent(tree, space="  ")
tree.write(args.output, encoding="utf-8", xml_declaration=True)
