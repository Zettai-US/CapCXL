#!/usr/bin/env python3
"""Repair event expressions without changing any fitted input or clock wiring."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


def generate(source, output):
    tree = ET.parse(source)
    masters = 0
    for instance in tree.getroot().findall("instance"):
        signal_set = instance.find("signal_set")
        config = signal_set.find("config")
        levels = signal_set.findall("trigger/events/level")
        if len(levels) != 1 or levels[0].get("type") != "basic":
            raise ValueError("Expected one basic trigger level per instance")
        if config.get("trigger_out_enable") == "yes":
            nodes = signal_set.findall("signal_vec/trigger_input_vec/wire")
            if len(nodes) != 1 or not nodes[0].get("name", "").endswith("|p_slcfgwr1"):
                raise ValueError("Unexpected fitted configuration-write trigger")
            levels[0].text = f"'{nodes[0].get('name')}' == high\n"
            masters += 1
        else:
            if config.get("trigger_in_enable") != "yes":
                raise ValueError("Missing fitted receiver cross-trigger")
            levels[0].text = None
    if masters != 1:
        raise ValueError("Expected one fitted cross-trigger master")
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("Refusing to overwrite runtime definition")
    generate(args.source, args.output)
