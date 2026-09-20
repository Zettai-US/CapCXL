#!/usr/bin/env python3
"""Enable PF0 ECRC checking consistently in a generated R-Tile CXL tree."""

from __future__ import annotations

import argparse
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


USER_PARAM = "cxlio_pf0_aer_ecrc_chk_cap_enable_user_hwtcl"
DERIVED_PARAM = (
    "hssi_ctr_u_ial_top_rnr_ialup_icm_inst_rnr_pialup_inst_"
    "pf0_aer_cntrl_reg_aer_ecrc_chk_capable"
)
FALSE_DERIVED = "pf0_aer_cntrl_reg_aer_ecrc_chk_capable_false"
TRUE_DERIVED = "pf0_aer_cntrl_reg_aer_ecrc_chk_capable_true"
AST_FILE = (
    "intel_rtile_cxl_ast_2331/synth/"
    "cxl_t3_2slice_intel_rtile_cxl_ast_2331_m5duvkq.sv"
)


def replace_xml_value(text: str, name: str, old: str, new: str, expected: int) -> str:
    pattern = re.compile(
        rf"(<name>{re.escape(name)}</name>\s*<value>){re.escape(old)}(</value>)"
    )
    desired = re.compile(
        rf"<name>{re.escape(name)}</name>\s*<value>{re.escape(new)}</value>"
    )
    old_count = len(pattern.findall(text))
    new_count = len(desired.findall(text))
    if old_count + new_count != expected:
        raise ValueError(
            f"{name}: expected {expected} values, found old={old_count}, new={new_count}"
        )
    return pattern.sub(rf"\g<1>{new}\g<2>", text)


def replace_attribute_value(
    text: str, name: str, old: str, new: str, expected: int
) -> str:
    pattern = re.compile(
        rf'(<parameter\s+name="{re.escape(name)}"\s+value="){re.escape(old)}("\s*/>)'
    )
    desired = re.compile(
        rf'<parameter\s+name="{re.escape(name)}"\s+value="{re.escape(new)}"\s*/>'
    )
    old_count = len(pattern.findall(text))
    new_count = len(desired.findall(text))
    if old_count + new_count != expected:
        raise ValueError(
            f"{name}: expected {expected} attributes, found old={old_count}, new={new_count}"
        )
    return pattern.sub(rf"\g<1>{new}\g<2>", text)


def replace_named_parameter_value(
    text: str, name: str, old: str, new: str, expected: int
) -> str:
    pattern = re.compile(
        rf'(<parameter name="{re.escape(name)}">\s*<type>[^<]+</type>\s*<value>)'
        rf'{re.escape(old)}(</value>)'
    )
    desired = re.compile(
        rf'<parameter name="{re.escape(name)}">\s*<type>[^<]+</type>\s*'
        rf'<value>{re.escape(new)}</value>'
    )
    old_count = len(pattern.findall(text))
    new_count = len(desired.findall(text))
    if old_count + new_count != expected:
        raise ValueError(
            f"{name}: expected {expected} named values, "
            f"found old={old_count}, new={new_count}"
        )
    return pattern.sub(rf"\g<1>{new}\g<2>", text)


def update_file(path: Path, transform, check: bool) -> bool:
    ET.parse(path)
    original = path.read_text()
    updated = transform(original)
    if updated == original:
        return False
    if not check:
        path.write_text(updated)
    return True


def update_ast(path: Path, check: bool) -> bool:
    original = path.read_text()
    old = f'{DERIVED_PARAM}                                                                           = "{FALSE_DERIVED}",'
    new = f'{DERIVED_PARAM}                                                                           = "{TRUE_DERIVED}",'
    old_count = original.count(old)
    new_count = original.count(new)
    if old_count + new_count != 1:
        raise ValueError(
            f"{path}: expected one AST default, found old={old_count}, new={new_count}"
        )
    updated = original.replace(old, new)
    if updated == original:
        return False
    if not check:
        path.write_text(updated)
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("generated_dir", type=Path)
    parser.add_argument("--check", action="store_true", help="report pending changes only")
    args = parser.parse_args()

    root = args.generated_dir
    changed: list[Path] = []
    qgsynthc_path = root / "cxl_t3_2slice.qgsynthc"

    def transform_qgsynthc(text: str) -> str:
        text = replace_xml_value(text, USER_PARAM, "0", "1", 2)
        return replace_xml_value(text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2)

    if update_file(qgsynthc_path, transform_qgsynthc, args.check):
        changed.append(qgsynthc_path)

    sopcinfo_path = root / "cxl_t3_2slice.sopcinfo"

    def transform_sopcinfo(text: str) -> str:
        text = replace_named_parameter_value(text, USER_PARAM, "0", "1", 2)
        return replace_named_parameter_value(
            text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2
        )

    if update_file(sopcinfo_path, transform_sopcinfo, args.check):
        changed.append(sopcinfo_path)

    xml_path = root / "cxl_t3_2slice.xml"

    def transform_xml(text: str) -> str:
        text = replace_attribute_value(text, USER_PARAM, "0", "1", 2)
        return replace_attribute_value(
            text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2
        )

    if update_file(xml_path, transform_xml, args.check):
        changed.append(xml_path)

    ast_path = root / AST_FILE
    if update_ast(ast_path, args.check):
        changed.append(ast_path)

    mode = "would update" if args.check else "updated"
    for path in changed:
        print(f"{mode}: {path}")
    if args.check and changed:
        return 1
    print("PF0 ECRC checker generated-tree contract is consistent")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ET.ParseError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(2)
