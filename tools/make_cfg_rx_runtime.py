#!/usr/bin/env python3
"""Change runtime conditions only, retaining the fitted debug input topology."""
import argparse
import copy
from pathlib import Path
import xml.etree.ElementTree as ET


def generate(source, output):
    tree = ET.parse(source)
    matching = [item.find("signal_set") for item in tree.getroot().findall("instance")
        if any(node.get("name", "").endswith("|rx_st_hvalid_o")
            for node in item.findall("signal_set/signal_vec/trigger_input_vec/wire"))]
    if not matching:
        raise ValueError("Expected at least one HIP receive instance")
    for signal_set in matching:
        set_receive_condition(signal_set)
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)


def set_receive_condition(signal_set):
    nodes = signal_set.findall("signal_vec/trigger_input_vec/wire")
    if len(nodes) != 1 or not nodes[0].get("name", "").endswith("|rx_st_hvalid_o"):
        raise ValueError("HIP input topology does not match the fitted receive trigger")
    signal_set.find("trigger").set("trigger_in", "dont_care")
    levels = signal_set.findall("trigger/events/level")
    if len(levels) != 1 or levels[0].get("type") != "basic":
        raise ValueError("Expected one runtime-configurable basic trigger level")
    levels[0].text = f"'{nodes[0].get('name')}' == high\n"
    presentation = signal_set.find("presentation")
    if presentation.find("setup_view") is None:
        setup = copy.deepcopy(presentation.find("data_view"))
        setup.tag = "setup_view"
        presentation.append(setup)
    for section in ("unified_setup_data_view", "data_view", "setup_view"):
        items = signal_set.findall(f"presentation/{section}/*")
        selected = [item for item in items if item.get("name") == nodes[0].get("name")]
        if len(selected) != 1 or selected[0].get("is_trigger_input") != "true":
            raise ValueError("Missing HIP runtime trigger presentation")
        selected[0].set("level-0", "high")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("Refusing to overwrite runtime definition")
    generate(args.source, args.output)
