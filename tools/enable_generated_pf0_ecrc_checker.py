#!/usr/bin/env python3
"""Create an explicitly AST-only PF0 ECRC diagnostic generated tree.

This tool does not repair ECRC handling in the encrypted Type-3 soft CXL.io
parser.  Full TLP Bypass leaves standard configuration requests in that soft
parser, so callers must explicitly acknowledge the limited diagnostic scope.
"""

from __future__ import annotations

import argparse
import hashlib
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


USER_PARAM = "cxlio_pf0_aer_ecrc_chk_cap_enable_user_hwtcl"
BASE_AER_USER_PARAM = "cxlio_pf0_aer_cap_enable_user_hwtcl"
DERIVED_PARAM = (
    "hssi_ctr_u_ial_top_rnr_ialup_icm_inst_rnr_pialup_inst_"
    "pf0_aer_cntrl_reg_aer_ecrc_chk_capable"
)
FALSE_DERIVED = "pf0_aer_cntrl_reg_aer_ecrc_chk_capable_false"
TRUE_DERIVED = "pf0_aer_cntrl_reg_aer_ecrc_chk_capable_true"
BASE_AER_DERIVED_PARAM = (
    "hssi_ctr_u_ial_top_rnr_ialup_icm_inst_rnr_pialup_inst_"
    "virtual_pf0_aer_cap_enable"
)
BASE_AER_FALSE = "disable"
BASE_AER_TRUE = "enable"
SOFT_CONTRACT_FILES = (
    "cxl_io_cfg.sv",
    "cxl_io_straps.sv",
    "cxl_io_gti.sv",
    "cxl_io_gtiqc.sv",
    "cxl_io_pcfgwrite_rdl.sv",
    "cxl_io_rx_avst_parser.sv",
    "cxl_io_top.sv",
)


def find_soft_synth_dir(root: Path) -> Path:
    matches = list(root.glob("intel_rtile_cxl_top_*/synth"))
    if len(matches) != 1:
        raise ValueError(f"expected one CXL soft synth directory, found {len(matches)}")
    return matches[0]


def find_wrapper(root: Path) -> Path:
    matches = list(root.glob("intel_rtile_cxl_top_*/synth/rtile_cxl_ip.v"))
    if len(matches) != 1:
        raise ValueError(f"expected one active CXL wrapper, found {len(matches)}")
    return matches[0]


def find_active_ast(root: Path, wrapper_text: str) -> Path:
    candidates = list(
        root.glob("intel_rtile_cxl_ast_2331/synth/*intel_rtile_cxl_ast_2331_*.sv")
    )
    active = [
        path
        for path in candidates
        if re.search(rf"\b{re.escape(path.stem)}\s*#\s*\(", wrapper_text)
    ]
    if len(active) != 1:
        names = ", ".join(path.name for path in candidates)
        raise ValueError(
            f"expected wrapper to select one active AST source, found {len(active)} "
            f"among: {names}"
        )
    return active[0]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def verify_soft_contract_unchanged(candidate: Path, baseline: Path) -> None:
    candidate_synth = find_soft_synth_dir(candidate)
    baseline_synth = find_soft_synth_dir(baseline)
    for name in SOFT_CONTRACT_FILES:
        candidate_path = candidate_synth / name
        baseline_path = baseline_synth / name
        if not candidate_path.is_file() or not baseline_path.is_file():
            raise ValueError(f"missing soft-contract file: {name}")
        candidate_hash = sha256(candidate_path)
        baseline_hash = sha256(baseline_path)
        if candidate_hash != baseline_hash:
            raise ValueError(
                f"unexpected soft CXL.io change in {name}: "
                f"candidate={candidate_hash} baseline={baseline_hash}"
            )
        print(f"soft core unchanged: {name} sha256={candidate_hash}")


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
        rf'(<parameter\s+name="{re.escape(name)}">\s*<type>[^<]+</type>\s*<value>)'
        rf'{re.escape(old)}(</value>)'
    )
    desired = re.compile(
        rf'<parameter\s+name="{re.escape(name)}">\s*<type>[^<]+</type>\s*'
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


def replace_hdl_value(
    text: str, name: str, operator: str, old: str, new: str, expected: int
) -> str:
    escaped_operator = re.escape(operator)
    pattern = re.compile(
        rf'({re.escape(name)}\s*{escaped_operator}\s*"){re.escape(old)}(")'
    )
    old_count = len(pattern.findall(text))
    desired = re.compile(
        rf'{re.escape(name)}\s*{escaped_operator}\s*"{re.escape(new)}"'
    )
    new_count = len(desired.findall(text))
    if old_count + new_count != expected:
        raise ValueError(
            f"{name} {operator}: expected {expected} values, "
            f"found old={old_count}, new={new_count}"
        )
    return pattern.sub(rf"\g<1>{new}\g<2>", text)


def replace_hdl_instance_value(
    text: str, name: str, old: str, new: str, expected: int
) -> str:
    pattern = re.compile(
        rf'(\.{re.escape(name)}\s*\(\s*"){re.escape(old)}("\s*\))'
    )
    desired = re.compile(
        rf'\.{re.escape(name)}\s*\(\s*"{re.escape(new)}"\s*\)'
    )
    old_count = len(pattern.findall(text))
    new_count = len(desired.findall(text))
    if old_count + new_count != expected:
        raise ValueError(
            f"{name} instance: expected {expected} values, "
            f"found old={old_count}, new={new_count}"
        )
    return pattern.sub(rf"\g<1>{new}\g<2>", text)


def update_hdl(path: Path, transform, check: bool) -> bool:
    original = path.read_text()
    updated = transform(original)
    if updated == original:
        return False
    if not check:
        path.write_text(updated)
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("generated_dir", type=Path)
    parser.add_argument("--check", action="store_true", help="report pending changes only")
    parser.add_argument(
        "--acknowledge-ast-only",
        action="store_true",
        help="allow an AST-only diagnostic mutation; this is not a soft CXL.io fix",
    )
    parser.add_argument(
        "--baseline-generated-dir",
        type=Path,
        help="verify that the encrypted soft CXL.io contract files stay unchanged",
    )
    args = parser.parse_args()

    if not args.check and not args.acknowledge_ast_only:
        raise ValueError(
            "refusing AST-only ECRC mutation without --acknowledge-ast-only; "
            "it does not repair Full TLP Bypass soft CXL.io configuration writes"
        )
    if args.acknowledge_ast_only and args.baseline_generated_dir is None:
        raise ValueError(
            "--acknowledge-ast-only requires --baseline-generated-dir so the "
            "unchanged soft CXL.io contract is attested"
        )

    root = args.generated_dir
    changed: list[Path] = []
    qgsynthc_path = root / "cxl_t3_2slice.qgsynthc"

    def transform_qgsynthc(text: str) -> str:
        text = replace_xml_value(text, BASE_AER_USER_PARAM, "0", "1", 2)
        text = replace_xml_value(
            text, BASE_AER_DERIVED_PARAM, BASE_AER_FALSE, BASE_AER_TRUE, 2
        )
        text = replace_xml_value(text, USER_PARAM, "0", "1", 2)
        return replace_xml_value(text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2)

    if update_file(qgsynthc_path, transform_qgsynthc, args.check):
        changed.append(qgsynthc_path)

    sopcinfo_path = root / "cxl_t3_2slice.sopcinfo"

    def transform_sopcinfo(text: str) -> str:
        text = replace_named_parameter_value(
            text, BASE_AER_USER_PARAM, "0", "1", 2
        )
        text = replace_named_parameter_value(
            text, BASE_AER_DERIVED_PARAM, BASE_AER_FALSE, BASE_AER_TRUE, 2
        )
        text = replace_named_parameter_value(text, USER_PARAM, "0", "1", 2)
        return replace_named_parameter_value(
            text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2
        )

    if update_file(sopcinfo_path, transform_sopcinfo, args.check):
        changed.append(sopcinfo_path)

    xml_path = root / "cxl_t3_2slice.xml"

    def transform_xml(text: str) -> str:
        text = replace_attribute_value(text, BASE_AER_USER_PARAM, "0", "1", 2)
        text = replace_attribute_value(
            text, BASE_AER_DERIVED_PARAM, BASE_AER_FALSE, BASE_AER_TRUE, 2
        )
        text = replace_attribute_value(text, USER_PARAM, "0", "1", 2)
        return replace_attribute_value(
            text, DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED, 2
        )

    if update_file(xml_path, transform_xml, args.check):
        changed.append(xml_path)

    wrapper_path = find_wrapper(root)
    wrapper_original = wrapper_path.read_text()
    ast_path = find_active_ast(root, wrapper_original)
    print(f"active AST source: {ast_path}")

    def transform_wrapper(text: str) -> str:
        for name, old, new in (
            (BASE_AER_DERIVED_PARAM, BASE_AER_FALSE, BASE_AER_TRUE),
            (DERIVED_PARAM, FALSE_DERIVED, TRUE_DERIVED),
        ):
            text = replace_hdl_value(text, name, "=", old, new, 1)
            text = replace_hdl_value(text, name, "!=", old, new, 1)
            text = replace_hdl_instance_value(text, name, old, new, 1)
        return text

    if update_hdl(wrapper_path, transform_wrapper, args.check):
        changed.append(wrapper_path)

    if args.baseline_generated_dir is not None:
        verify_soft_contract_unchanged(root, args.baseline_generated_dir)

    mode = "would update" if args.check else "updated"
    for path in changed:
        print(f"{mode}: {path}")
    if args.check and changed:
        return 1
    print(
        "PF0 AER/ECRC AST-only diagnostic contract is consistent; "
        "soft CXL.io configuration completion handling is unchanged"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ET.ParseError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(2)
