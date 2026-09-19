"""Signal Tap OR serialization matching installed Intel basic_or templates."""
import xml.etree.ElementTree as ET


def set_or_condition(level, nodes, high=False):
    if not nodes or len(nodes) != len(set(nodes)):
        raise ValueError("empty or duplicate OR trigger inputs")
    if any("'" in node for node in nodes):
        raise ValueError("unsupported quote in trigger name")
    level.set("type", "advanced")
    level.set("editor", "basic_or")
    level.text = None
    for tag in ("expression", "op_node"):
        for child in level.findall(tag):
            level.remove(child)
    pattern = "1" if high else "X"
    terms = [f"(mbpm('{pattern}', '{node}') && variable(1))" for node in nodes]
    ET.SubElement(level, "expression").text = "alt_reduction(alt_or, {" + ", ".join(terms) + "})\n"
    ET.SubElement(level, "op_node")
