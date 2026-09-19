"""Report observable bit coverage without guessing encrypted packet semantics."""
import argparse
import json
from pathlib import Path
import re


def review(manifest):
    nodes = {node for instance in manifest["instances"] for node in instance["nodes"]}
    collectors = {}
    for instance in manifest["instances"]:
        match = re.search(r"\|cxl_io_rx_avst_parser_inst([0-3])\|rx_st_hvalid_o$", instance["trigger_node"])
        if match:
            collectors.setdefault(int(match[1]), []).append(instance["name"])
    segments = []
    for segment in range(4):
        prefix = f"|cxl_io_rx_avst_parser_inst{segment}|"
        bits = sorted({int(match[1]) for node in nodes
            if prefix in node and (match := re.search(r"\|rx_st_hdr_o\[(\d+)\]$", node))})
        segments.append({"segment": segment, "collectors": collectors.get(segment, []),
            "observed_header_bits": bits,
            "all_128_header_bits_named": bits == list(range(128)),
            "header_valid_named": any(node.endswith(prefix + "rx_st_hvalid_o") for node in nodes)})
    candidates = {}
    for node in nodes:
        match = re.search(r"(.*\|pdecode1\|p_data[^\[]*)\[(\d+)\]$", node)
        if match:
            candidates.setdefault(match[1], set()).add(int(match[2]))
    return {"rx_segments": segments,
        "all_segments_have_collectors": all(segment["collectors"] for segment in segments),
        "all_rx_header_bits_named": all(segment["all_128_header_bits_named"] for segment in segments),
        "decode_data_candidates": [{"node": name, "observed_bits": sorted(bits),
            "semantics": "vendor mapping not established; not decoded as write payload"}
            for name, bits in sorted(candidates.items())],
        "connectivity_proven": False, "hardware_request_captured": False,
        "note": "Name coverage only. Use the separate exact fitted-connection receipt; a complete vector is not a matched or wire-level packet."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(json.loads(args.manifest.read_text()))
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"all_segments_have_collectors": result["all_segments_have_collectors"],
        "all_rx_header_bits_named": result["all_rx_header_bits_named"],
        "rx_segments": [{key: value for key, value in segment.items() if key != "observed_header_bits"}
            for segment in result["rx_segments"]]}, indent=2))
