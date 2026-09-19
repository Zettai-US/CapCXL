"""Audit STP round-trip changes without waiving functional configuration drift."""
import argparse
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET


def signature(node, parent=None):
    if (parent, node.tag) in {("session", "global_info"), ("instance", "position_info")}:
        if not node.attrib and not len(node) and not (node.text or "").strip():
            return None
    attrs = dict(node.attrib)
    if node.tag in {"signal_set", "trigger"} and attrs.get("is_expanded") in {"true", "false"}:
        del attrs["is_expanded"]
    children = [signature(child, node.tag) for child in node]
    text = node.text if (node.text or "").strip() else None
    tail = node.tail if (node.tail or "").strip() else None
    return (node.tag, sorted(attrs.items()), text, tail, [c for c in children if c is not None])


def review(before, after):
    trees = [signature(ET.parse(p).getroot()) for p in (before, after)]
    return {"functional_xml_equal": trees[0] == trees[1],
            "before_sha256": hashlib.sha256(before.read_bytes()).hexdigest(),
            "after_sha256": hashlib.sha256(after.read_bytes()).hexdigest(),
            "semantic_sha256": [hashlib.sha256(json.dumps(t).encode()).hexdigest() for t in trees],
            "ignored": "XML serialization/whitespace, signal_set/trigger is_expanded, empty session/global_info and instance/position_info only",
            "source_hash_gate_waived": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("refusing to overwrite audit evidence")
    result = review(args.before, args.after)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result))
    raise SystemExit(0 if result["functional_xml_equal"] else 2)
