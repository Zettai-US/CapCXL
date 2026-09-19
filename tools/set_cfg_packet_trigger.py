"""Select a Type-0 configuration request without changing fitted tap topology."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET

PROBES = {"read-id": (0x04, 0), "write-command": (0x44, 4), "write-aer": (0x44, 0x104)}


def conditions(trigger_node, probe, bdf=0x0100):
    fmt_type, offset = PROBES[probe]
    if not trigger_node.endswith("hvalid"):
        raise ValueError("expected native header-valid signal")
    prefix = trigger_node[:-len("hvalid")] + "hdr"
    result = {trigger_node: 1}
    # Native EHP 128-bit header: DW0[127:96], DW1[95:64], DW2[63:32].
    for bit in range(8):
        result[f"{prefix}[{120 + bit}]"] = (fmt_type >> bit) & 1
    for bit in range(16):
        result[f"{prefix}[{48 + bit}]"] = (bdf >> bit) & 1
    for bit in range(2, 12):
        result[f"{prefix}[{32 + bit}]"] = (offset >> bit) & 1
    return result


def configure(signal_set, desired):
    nodes = [w.get("name") for w in signal_set.findall("signal_vec/trigger_input_vec/wire")]
    if set(nodes) != set(desired) or len(nodes) != len(desired):
        raise ValueError("request filter requires exactly the fitted trigger inputs")
    levels = signal_set.findall("trigger/events/level")
    if len(levels) != 1 or levels[0].get("type") != "basic":
        raise ValueError("expected a single basic trigger level")
    levels[0].text = " &&\n".join(f"'{n}' == {'high' if desired[n] else 'low'}" for n in nodes) + "\n"
    for section in ("unified_setup_data_view", "data_view", "setup_view"):
        for item in signal_set.findall(f"presentation/{section}/*"):
            if item.get("name") not in desired:
                item.set("is_trigger_input", "false")
                item.set("level-0", "dont_care")
        for index, node in enumerate(nodes):
            matches = [item for item in signal_set.findall(f"presentation/{section}/*")
                       if item.get("name") == node]
            if len(matches) != 1:
                raise ValueError(f"missing trigger presentation: {section}/{node}")
            matches[0].set("is_trigger_input", "true")
            matches[0].set("trigger_index", str(index))
            matches[0].set("level-0", "high" if desired[node] else "low")


def generate(source, output, probe):
    if output.exists():
        raise ValueError("refusing to overwrite capture definition")
    tree = ET.parse(source)
    for segment in range(4):
        sigset = tree.getroot().find(f"instance[@name='cfg_path_{4 + segment}']/signal_set")
        if sigset is None:
            raise ValueError("missing native RX instance")
        triggers = [w.get("name") for w in sigset.findall("signal_vec/trigger_input_vec/wire")]
        hvalid = [n for n in triggers if n.endswith(f"|rx_st{segment}_hvalid")]
        if len(hvalid) != 1:
            raise ValueError("ambiguous receive trigger")
        configure(sigset, conditions(hvalid[0], probe))
    for name in ("cfg_path_2", "cfg_path_3"):
        sigset = tree.getroot().find(f"instance[@name='{name}']/signal_set")
        if sigset is None:
            continue
        triggers = [w.get("name") for w in sigset.findall("signal_vec/trigger_input_vec/wire")]
        hvalid = [n for n in triggers if n.endswith("|rx_st0_hvalid")]
        if hvalid:
            if len(hvalid) != 1:
                raise ValueError("ambiguous TX request trigger")
            configure(sigset, conditions(hvalid[0], probe))
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--probe", choices=PROBES, required=True)
    args = parser.parse_args()
    generate(args.source, args.output, args.probe)
