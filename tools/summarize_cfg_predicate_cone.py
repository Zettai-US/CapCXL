"""Report physical D-input branches without inferring protected LUT logic."""
import argparse
import csv
import hashlib
import json
from pathlib import Path


def summarize(prefix):
    paths = [Path(str(prefix) + suffix) for suffix in
             (".nodes.tsv", ".edges.tsv", ".complete")]
    receipt = paths[2].read_text().splitlines()
    if len(receipt) != 2 or not receipt[1].startswith("CONNECTIVITY_ONLY:"):
        raise ValueError("missing connectivity-only completion receipt")
    counts = dict(field.split("=") for field in receipt[0].split())
    with paths[0].open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    nodes = {row["id"]: row for row in rows}
    with paths[1].open(newline="") as stream:
        edges = list(csv.DictReader(stream, delimiter="\t"))
    if len(nodes) != len(rows) or len(rows) != int(counts["nodes"]) or len(edges) != int(counts["edges"]):
        raise ValueError("duplicate nodes or receipt count mismatch")
    fanin = {}
    disabled = 0
    for edge in edges:
        if edge["disabled"] not in {"0", "1"}:
            raise ValueError("unknown edge enable state")
        if edge["disabled"] == "1":
            disabled += 1
            continue
        if edge["source"] not in nodes or edge["destination"] not in nodes:
            raise ValueError("unresolved enabled edge")
        fanin.setdefault(edge["destination"], []).append(edge["source"])
    seeds = [n for n, row in nodes.items()
             if row["type"] == "reg" and row["boundary"] == "0"
             and row["name"].endswith("|gti1|pp_qc_hdr[135]")]
    if len(seeds) != 1:
        raise ValueError("expected one exact seed register")
    seed = seeds[0]
    dpins = [n for n in fanin.get(seed, []) if nodes[n]["name"] == nodes[seed]["name"] + "|d"]
    if len(dpins) != 1 or len(fanin.get(dpins[0], [])) != 1:
        raise ValueError("expected one physical D driver")
    driver = fanin[dpins[0]][0]
    if not nodes[driver]["cell_type"].endswith("lcell_comb"):
        raise ValueError("D driver is not a combinational LUT")

    def leaves(start):
        queue, seen, boundaries, terminals = [start], set(), [], []
        while queue:
            node = queue.pop()
            if node in seen:
                continue
            seen.add(node)
            row = nodes[node]
            if row["boundary"] == "1":
                boundaries.append(row)
            elif not fanin.get(node):
                terminals.append(row)
            else:
                queue.extend(fanin[node])
        return {"boundaries": sorted(boundaries, key=lambda x: x["name"]),
                "unresolved_terminals": sorted(terminals, key=lambda x: x["name"])}

    branches = []
    for pin in fanin.get(driver, []):
        sources = fanin.get(pin, [])
        if len(sources) != 1:
            raise ValueError("LUT input does not have exactly one observed driver")
        branches.append({"input_pin": nodes[pin]["name"],
                         "driver": nodes[sources[0]]["name"],
                         **leaves(sources[0])})
    if not branches:
        raise ValueError("empty LUT branch query")
    controls = [nodes[n]["name"] for n in fanin[seed] if n != dpins[0]]
    return {"status": "connectivity_only_not_error_predicate",
            "seed": nodes[seed], "d_driver": nodes[driver],
            "separate_register_control_pins": controls,
            "branches": branches, "disabled_edges_not_traversed": disabled,
            "source_sha256": {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths},
            "limits": ["LUT polarity and Boolean equations are unavailable.",
                       "Physical synthesized names do not establish error semantics or a fired condition.",
                       "Clock names are evidence, not CDC or Signal Tap qualification.",
                       "No missing capture value may be assumed zero."]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix", type=Path)
    args = parser.parse_args()
    print(json.dumps(summarize(args.prefix), indent=2))
