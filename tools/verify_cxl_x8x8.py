#!/usr/bin/env python3
"""CXL x8+x8 / two-PF CXL topology and build-artifact verifier.

This checks that the repo and VIP example are configured for two Gen5 x8 links,
512-bit HDM data, Type 2 shadow C-bit control, and Type 3 DDR expansion.
Most checks are static. Quartus STA/SOF freshness is also checked when those
artifacts exist; use the VIP log hook to confirm negotiated link width after the
DUT is connected to a two-link VIP simulation.

When CAPCXL_USE_CXL_T3_2PF_HACK=1 is set, the target is different: one CXLx16
cxl_t3_2slice endpoint with two host-visible PF/functions.
"""

import argparse
import os
import re
import sys


PASS = "PASS"
FAIL = "FAIL"
WARN = "WARN"
INFO = "INFO"


class Result(object):
    def __init__(self, status, name, detail, evidence=None):
        self.status = status
        self.name = name
        self.detail = detail
        self.evidence = evidence or []


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except IOError:
        return None


def rel(path, root):
    try:
        return os.path.relpath(path, root)
    except ValueError:
        return path


def rel_evidence(entry, root):
    parts = entry.split(":", 2)
    if len(parts) == 3 and os.path.isabs(parts[0]):
        abs_root = os.path.abspath(root)
        abs_path = os.path.abspath(parts[0])
        if abs_path == abs_root or abs_path.startswith(abs_root + os.sep):
            return "%s:%s:%s" % (rel(abs_path, abs_root), parts[1], parts[2])
    return entry


def line_matches(path, pattern, limit=4, flags=0):
    text = read_text(path)
    if text is None:
        return []
    regex = re.compile(pattern, flags)
    matches = []
    for lineno, line in enumerate(text.splitlines(), 1):
        if regex.search(line):
            matches.append("%s:%d: %s" % (path, lineno, line.strip()))
            if len(matches) >= limit:
                break
    return matches


def parse_qsf_macros(qsf_text):
    macros = {}
    if not qsf_text:
        return macros
    pattern = re.compile(r'set_global_assignment\s+-name\s+VERILOG_MACRO\s+"([^"=]+)(?:=([^"]+))?"')
    for match in pattern.finditer(qsf_text):
        macros[match.group(1)] = "1" if match.group(2) is None else match.group(2)
    return macros


def find_qsf_assignment(qsf_text, name):
    if not qsf_text:
        return None
    pattern = re.compile(r"set_global_assignment\s+-name\s+%s\s+(.+)" % re.escape(name))
    match = pattern.search(qsf_text)
    if not match:
        return None
    return match.group(1).strip().strip('"{}')


def find_qsf_assignments(qsf_text, name):
    if not qsf_text:
        return []
    pattern = re.compile(r"^\s*set_global_assignment\s+-name\s+%s\s+(.+)$" % re.escape(name))
    values = []
    for line in qsf_text.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        match = pattern.search(line)
        if match:
            values.append(match.group(1).strip().strip('"{}'))
    return values


def sv_port_declared(text, signal_prefix):
    if not text:
        return False
    pattern = re.compile(
        r"\b(?:input|output|inout)\s+(?:wire|logic|reg)?\s*(?:\[[^\]]+\])?\s*%s"
        % re.escape(signal_prefix)
    )
    return pattern.search(text) is not None


def sv_port_width(text, signal):
    if not text:
        return None
    pattern = re.compile(
        r"\b(?:input|output|inout)\s+(?:wire|logic|reg)?\s*(?:\[(\d+)\s*:\s*(\d+)\])?\s*%s\b"
        % re.escape(signal)
    )
    match = pattern.search(text)
    if not match:
        return None
    if match.group(1) is None:
        return 1
    high = int(match.group(1))
    low = int(match.group(2))
    return abs(high - low) + 1


def find_define_value(text, name):
    if not text:
        return None
    pattern = re.compile(r"`define\s+%s\s+(\d+)" % re.escape(name))
    match = pattern.search(text)
    if match:
        return int(match.group(1))
    return None


def find_parameter_value(text, name):
    if not text:
        return None
    patterns = [
        r'<ipxact:parameter[^>]*parameterId="%s"[^>]*>.*?<ipxact:value>(.*?)</ipxact:value>' % re.escape(name),
        r'<parameter\s+name="%s"[^>]*>.*?<value>(.*?)</value>' % re.escape(name),
        r'<parameter\s+name="%s"[^>]*\svalue="([^"]+)"' % re.escape(name),
    ]
    for pattern in patterns:
        match = re.search(pattern, text, re.DOTALL)
        if match:
            return match.group(1).strip()
    return None


def interface_has_port_mapping(ip_text, interface_name):
    if not ip_text:
        return False
    escaped = re.escape(interface_name)
    block_pattern = re.compile(
        r'<altera:interface_mapping[^>]*altera:name="%s"[^>]*(?:/>|>.*?</altera:interface_mapping>)'
        % escaped,
        re.DOTALL,
    )
    match = block_pattern.search(ip_text)
    if not match:
        return False
    return "port_mapping" in match.group(0)


def first_existing(paths):
    for path in paths:
        if path and os.path.exists(path):
            return path
    return None


def uniq(paths):
    seen = set()
    out = []
    for path in paths:
        if not path:
            continue
        norm = os.path.abspath(path)
        if norm in seen:
            continue
        seen.add(norm)
        out.append(norm)
    return out


def text_has_all(text, needles):
    if not text:
        return False
    return all(needle in text for needle in needles)


def find_file_containing(root, filename, needle, max_files=10000):
    if not root or not os.path.isdir(root):
        return None
    searched = 0
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [
            name for name in dirnames
            if name not in (".git", "output_files", "db", "incremental_db")
        ]
        if filename not in filenames:
            continue
        path = os.path.join(dirpath, filename)
        text = read_text(path)
        searched += 1
        if text and needle in text:
            return path
        if searched >= max_files:
            break
    return None


def check_qsf(repo):
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    text = read_text(qsf)
    expected = {
        "CAPCXL_LINK_2X8_GEN5": "1",
        "CAPCXL_AXI_DATA_WIDTH_512": "1",
        "CAPCXL_TYPE2_SHADOW_CBIT": "1",
        "CAPCXL_TYPE3_DDR_EXPANDER": "1",
    }
    macros = parse_qsf_macros(text)
    missing = [
        "%s=%s" % (name, value)
        for name, value in sorted(expected.items())
        if macros.get(name) != value
    ]
    if text is None:
        return Result(FAIL, "Quartus target macros", "Missing %s" % qsf)
    evidence = line_matches(qsf, r"CAPCXL_LINK_2X8_GEN5|CAPCXL_AXI_DATA_WIDTH_512|CAPCXL_TYPE2_SHADOW_CBIT|CAPCXL_TYPE3_DDR_EXPANDER|CAPCXL_USE_CXL_T3_2PF_HACK", 10)
    if missing:
        return Result(FAIL, "Quartus target macros", "Missing or wrong macros: %s" % ", ".join(missing), evidence)
    if macros.get("CAPCXL_USE_CXL_T3_2PF_HACK") == "1":
        detail = "Requested 512-bit, Type2 shadow C-bit, Type3 DDR expander, and cxl_t3_2slice two-PF hack macros are set."
    else:
        detail = "Requested 2x8 Gen5, 512-bit, Type2 shadow C-bit, and Type3 DDR expander macros are set."
    return Result(PASS, "Quartus target macros", detail, evidence)


def check_quartus_signoff(repo):
    project = "ia780i_golden_top_bbrev1"
    qsf = os.path.join(repo, project + ".qsf")
    output = os.path.join(repo, "output_files")
    sta = os.path.join(output, project + ".sta.rpt")
    sof = os.path.join(output, project + ".sof")
    sta_text = read_text(sta)

    if sta_text is None:
        return Result(
            WARN,
            "Quartus timing signoff",
            "STA report is missing; topology checks can continue, but no image is timing-qualified.",
        )

    evidence = line_matches(
        sta,
        r"Timing requirements not met|Worst-case Slack|Design-wide TNS",
        6,
    )
    failures = []
    if re.search(r"Timing requirements not met", sta_text, re.IGNORECASE):
        failures.append("timing requirements are not met")

    summary = re.search(
        r"^\s*;\s*Worst-case Slack\s*;(.*)$", sta_text, re.MULTILINE
    )
    if summary:
        slacks = [float(value) for value in re.findall(r"-?\d+(?:\.\d+)?", summary.group(1))]
        negative = [value for value in slacks if value < 0]
        if negative and not failures:
            failures.append("negative worst-case slack is present")
    else:
        return Result(
            WARN,
            "Quartus timing signoff",
            "STA report has no multicorner worst-case slack summary; timing signoff is unproven.",
            evidence,
        )

    if not os.path.exists(sof):
        failures.append("SOF is missing")

    if os.path.exists(qsf):
        qsf_mtime = os.path.getmtime(qsf)
        stale = []
        if qsf_mtime > os.path.getmtime(sta):
            stale.append("STA")
        if os.path.exists(sof) and qsf_mtime > os.path.getmtime(sof):
            stale.append("SOF")
        if stale:
            failures.append("%s artifact%s stale relative to QSF" % (
                "/".join(stale), " is" if len(stale) == 1 else "s are"
            ))

    if failures:
        return Result(
            FAIL,
            "Quartus timing signoff",
            "; ".join(failures) + ". Do not program this image.",
            evidence,
        )

    return Result(
        PASS,
        "Quartus timing signoff",
        "STA worst-case slacks are non-negative and the SOF/STA artifacts are fresh relative to the QSF.",
        evidence,
    )


def qsf_two_pf_hack(repo):
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    text = read_text(qsf)
    macros = parse_qsf_macros(text)
    return macros.get("CAPCXL_USE_CXL_T3_2PF_HACK") == "1"


def qsf_cxl_t3_qip(repo):
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    text = read_text(qsf)
    if not text:
        return None
    match = re.search(r"set_global_assignment\s+-name\s+QIP_FILE\s+(.*/cxl_t3_2slice(?:_noipmeta)?\.qip)", text)
    if match:
        return match.group(1).strip()
    return None


def check_ip_topology(repo):
    if qsf_two_pf_hack(repo):
        qip = qsf_cxl_t3_qip(repo)
        if not qip:
            return Result(FAIL, "Intel CXL IP topology", "Two-PF hack is enabled, but QSF does not include cxl_t3_2slice*.qip.")
        ip_dir = os.path.dirname(qip)
        synth = os.path.join(ip_dir, "synth", "cxl_t3_2slice.v")
        sim = os.path.join(ip_dir, "sim", "cxl_t3_2slice.v")
        xml = os.path.join(ip_dir, "cxl_t3_2slice.xml")
        synth_text = read_text(synth)
        sim_text = read_text(sim)
        evidence = []
        evidence.extend(line_matches(os.path.join(repo, "ia780i_golden_top_bbrev1.qsf"), r"CAPCXL_USE_CXL_T3_2PF_HACK|cxl_t3_2slice.*qip", 4))
        evidence.extend(line_matches(xml, r"CXL_LANE_WIDTH|hssi_ctr_topology|hssi_ctr_independent_pcie_x8x8", 10))
        evidence.extend(line_matches(synth, r"PF[01]_CCRID_(RID|PI|SUBCC|BCC)", 12))
        evidence.extend(line_matches(sim, r"PF[01]_CCRID_(RID|PI|SUBCC|BCC)", 12))
        if not synth_text:
            return Result(FAIL, "Intel CXL IP topology", "Missing cxl_t3_2slice synthesized wrapper %s" % synth, evidence)
        if not sim_text:
            return Result(FAIL, "Intel CXL IP topology", "Missing cxl_t3_2slice simulation wrapper %s" % sim, evidence)
        native = 'CAPCXL_NATIVE_MEMORY=1' in read_text(os.path.join(repo, 'ia780i_golden_top_bbrev1.qsf'))
        if native:
            expected = {0: {'RID': '00000011', 'PI': '00010000', 'SUBCC': '00000010', 'BCC': '00000101'},
                        1: {'RID': '00000011', 'PI': '00000000', 'SUBCC': '00000000', 'BCC': '00010010'}}
            good = all(re.search(rf"\.PF{pf}_CCRID_{field}\s+\(8'b{value}\)", body)
                       for body in (synth_text, sim_text) for pf, fields in expected.items()
                       for field, value in fields.items())
            return Result(PASS if good else FAIL, "Intel CXL IP topology",
                          "Native memory requires PF0 Type3 and PF1 management, both revision 3, in both wrappers.", evidence)
        pf0_type2_needles = [
            ".PF0_CCRID_RID               (8'b00000010)",
            ".PF0_CCRID_PI                (8'b00000000)",
            ".PF0_CCRID_SUBCC             (8'b00000000)",
            ".PF0_CCRID_BCC               (8'b00010010)",
        ]
        pf1_type3_needles = [
            ".PF1_CCRID_RID               (8'b00000001)",
            ".PF1_CCRID_PI                (8'b00010000)",
            ".PF1_CCRID_SUBCC             (8'b00000010)",
            ".PF1_CCRID_BCC               (8'b00000101)",
        ]
        pf0_type2 = text_has_all(synth_text, pf0_type2_needles) and text_has_all(sim_text, pf0_type2_needles)
        pf1_type3 = text_has_all(synth_text, pf1_type3_needles) and text_has_all(sim_text, pf1_type3_needles)
        if pf0_type2 and pf1_type3:
            return Result(PASS, "Intel CXL IP topology", "Two-PF hack uses cxl_t3_2slice: PF0 is Type2-like and PF1 is Type3 on one CXLx16 endpoint in synth and sim wrappers.", evidence)
        return Result(FAIL, "Intel CXL IP topology", "Two-PF hack is enabled, but PF0/PF1 class-code patch is incomplete or differs between synth and sim wrappers.", evidence)

    paths = [
        os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed.ip"),
        os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed", "intel_rtile_cxl_top_cxltyp2_ed.xml"),
        os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed", "intel_rtile_cxl_top_cxltyp2_ed.sopcinfo"),
    ]
    texts = []
    for path in paths:
        text = read_text(path)
        if text:
            texts.append((path, text))
    if not texts:
        return Result(FAIL, "Intel CXL IP topology", "No Intel R-tile CXL IP metadata files were found.")
    evidence = []
    single_x16 = False
    independent_disabled = False
    pipe_direct_cxl_x8 = False
    two_cxl_x8_hint = False
    for path, text in texts:
        if "CXLx16" in text:
            single_x16 = True
        if "cxl_x16_up" in text:
            single_x16 = True
        if re.search(r"hssi_ctr_independent_pcie_x8x8[^<>\n]*[>\"]disable", text):
            independent_disabled = True
        if "PIPE Directx8 + CXLx8" in text:
            pipe_direct_cxl_x8 = True
        if re.search(r"CXLx8\s*\+\s*CXLx8|CXLx8x2|two\s+CXL\s+x8", text, re.IGNORECASE):
            two_cxl_x8_hint = True
        evidence.extend(line_matches(
            path,
            r"CXL_LANE_WIDTH|top_topology_hwtcl|hssi_ctr_topology|hssi_ctr_independent_pcie_x8x8|CXLx16|PIPE Directx8",
            8,
        ))
    if single_x16 or independent_disabled:
        reasons = []
        if single_x16:
            reasons.append("single CXL x16 topology")
        if independent_disabled:
            reasons.append("independent x8x8 disabled")
        return Result(
            FAIL,
            "Intel CXL IP topology",
            "Generated IP is %s, not two independent CXL x8 endpoints." % " and ".join(reasons),
            evidence[:14],
        )
    if pipe_direct_cxl_x8:
        return Result(
            FAIL,
            "Intel CXL IP topology",
            "Generated IP references PIPE Directx8 + CXLx8; that is one PIPE link plus one CXL link, not two CXL endpoints.",
            evidence[:14],
        )
    if two_cxl_x8_hint:
        return Result(PASS, "Intel CXL IP topology", "IP metadata contains two-CXL-x8 topology hints and no x16 blocker.", evidence[:14])
    return Result(WARN, "Intel CXL IP topology", "No x16 blocker found, but no clear two-CXL-x8 endpoint marker was found either.", evidence[:14])


def check_imported_ip_device_target(repo):
    if not qsf_two_pf_hack(repo):
        return Result(INFO, "Imported CXL IP device target", "Skipped because the active QSF is not using imported cxl_t3_2slice two-PF collateral.")

    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    qsf_text = read_text(qsf)
    qsf_device = find_qsf_assignment(qsf_text, "DEVICE")
    qip = qsf_cxl_t3_qip(repo)
    if not qip:
        return Result(WARN, "Imported CXL IP device target", "Could not locate imported cxl_t3_2slice QIP in the active QSF.")

    ip_dir = os.path.dirname(qip)
    xml = os.path.join(ip_dir, "cxl_t3_2slice.xml")
    xml_text = read_text(xml)
    ip_device = (
        find_parameter_value(xml_text, "device")
        or find_parameter_value(xml_text, "part_trait_device")
        or find_parameter_value(xml_text, "gui_device_component")
        or find_parameter_value(xml_text, "system_info_device_component")
    )
    evidence = []
    evidence.extend(line_matches(qsf, r"set_global_assignment\s+-name\s+DEVICE", 2))
    evidence.extend(line_matches(xml, r'part_trait_device|<parameter name="device"|gui_device_component|system_info_device_component', 8))

    if not qsf_device or not ip_device:
        return Result(WARN, "Imported CXL IP device target", "Could not compare QSF target device (%s) with imported IP target device (%s)." % (qsf_device, ip_device), evidence)
    if qsf_device == ip_device:
        return Result(PASS, "Imported CXL IP device target", "Imported CXL IP device matches active QSF target %s." % qsf_device, evidence)
    return Result(
        WARN,
        "Imported CXL IP device target",
        "Active QSF targets %s, but imported cxl_t3_2slice metadata targets %s. This can fit accidentally but is a high-risk R-tile/link-training mismatch." % (qsf_device, ip_device),
        evidence,
    )


def check_ia780i_active_device(repo):
    expected = "AGIB023R18A1E2VR0"
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    device_tcl = os.path.join(repo, "ia780i_device_bbrev1.tcl")
    qsf_device = find_qsf_assignment(read_text(qsf), "DEVICE")
    tcl_device = find_qsf_assignment(read_text(device_tcl), "DEVICE")
    evidence = []
    evidence.extend(line_matches(qsf, r"set_global_assignment\s+-name\s+DEVICE", 4))
    evidence.extend(line_matches(device_tcl, r"set_global_assignment\s+-name\s+DEVICE|populated part", 4))

    if qsf_device == expected and tcl_device == expected:
        return Result(PASS, "IA780I active device", "Active QSF and board pinout Tcl target populated IA-780I part %s." % expected, evidence)
    return Result(
        FAIL,
        "IA780I active device",
        "Expected IA-780I populated part %s; active QSF has %s and board Tcl has %s." % (expected, qsf_device, tcl_device),
        evidence,
    )


def check_ia780i_ddr_single_rank_pins(repo):
    top = os.path.join(repo, "ia780i_golden_top.v")
    pinout = os.path.join(repo, "ia780i_device_bbrev1.tcl")
    top_text = read_text(top) or ""
    pinout_text = read_text(pinout) or ""
    evidence = []
    evidence.extend(line_matches(top, r"P[01]_DDR4_(CLK_[PN]|CKE|CS_L|ODT)", 12))
    evidence.extend(line_matches(pinout, r"P[01]_DDR4_(CLK_[PN]|CKE|CS_L|ODT)\[1\]", 12))

    rank1_top = re.findall(r"P[01]_DDR4_(?:CLK_[PN]|CKE|CS_L|ODT)\[1\]", top_text)
    rank1_pins = re.findall(r"P[01]_DDR4_(?:CLK_[PN]|CKE|CS_L|ODT)\[1\]", pinout_text)
    wide_ports = re.findall(r"output\s+\[1:0\]\s+P[01]_DDR4_(?:CLK_[PN]|CKE|CS_L|ODT)", top_text)
    if rank1_top or rank1_pins or wide_ports:
        return Result(
            FAIL,
            "IA780I DDR single-rank pins",
            "IA780I EMIF exposes one CK/CKE/CS/ODT bit per channel; remove unused rank1 GPIO pins to avoid IO_LANE placement conflicts.",
            evidence,
        )
    return Result(PASS, "IA780I DDR single-rank pins", "Top-level DDR CK/CKE/CS/ODT ports and pin assignments are single-rank for IA780I.", evidence)


def quartus_base_candidates():
    roots = []
    for var in ("QUARTUS_ROOTDIR", "QUARTUS_HOME"):
        value = os.environ.get(var)
        if not value:
            continue
        root = os.path.abspath(value)
        if os.path.basename(root) == "quartus":
            root = os.path.dirname(root)
        roots.append(root)
    roots.extend([
        "/opt/altera_pro/25.1",
        "/opt/intelFPGA_pro/25.1",
        "/opt/intelFPGA/25.1",
    ])
    return uniq(roots)


def check_quartus_cxl_generator():
    top_tcl = None
    common_tcl = None
    for root in quartus_base_candidates():
        top = os.path.join(root, "ip", "altera", "intel_rtile_cxl_top", "top", "intel_rtile_cxl_top_hw.tcl")
        common = os.path.join(root, "ip", "altera", "intel_rtile", "cxl", "io", "common", "tcl", "intel_rtile_cxl_common_parameters.tcl")
        if top_tcl is None and os.path.exists(top):
            top_tcl = top
        if common_tcl is None and os.path.exists(common):
            common_tcl = common
    if top_tcl is None and common_tcl is None:
        return Result(
            WARN,
            "Quartus CXL generator options",
            "Could not find installed Intel R-tile CXL generator Tcl; set QUARTUS_ROOTDIR to check available hard-IP topologies.",
        )

    texts = []
    if top_tcl:
        texts.append((top_tcl, read_text(top_tcl) or ""))
    if common_tcl:
        texts.append((common_tcl, read_text(common_tcl) or ""))

    joined = "\n".join(text for _, text in texts)
    evidence = []
    for path, _ in texts:
        evidence.extend(line_matches(path, r"CXL_LANE_WIDTH|top_topology_hwtcl|ALLOWED_RANGES|PIPE Directx8|CXLx16", 10))

    capcxl_patched = any(
        path and os.path.exists(path + ".capcxl.bak")
        for path in (top_tcl, common_tcl)
    )
    two_cxl_x8 = re.search(r"CXLx8\s*\+\s*CXLx8|CXLx8x2|two\s+CXL\s+x8", joined, re.IGNORECASE)
    pipe_direct = "PIPE Directx8 + CXLx8" in joined
    top_level_x16_only = re.search(r'CXL_LANE_WIDTH[^\n]*"CXLx16"', joined) and not two_cxl_x8

    if two_cxl_x8:
        if capcxl_patched:
            return Result(
                WARN,
                "Quartus CXL generator options",
                "Installed CXL generator currently advertises a CapCXL-injected fake CXLx8 + CXLx8 option; this is not vendor-supported evidence.",
                evidence[:16],
            )
        return Result(PASS, "Quartus CXL generator options", "Installed CXL generator advertises a two-CXL-x8 topology option.", evidence[:16])
    if top_level_x16_only or pipe_direct:
        detail = "Installed CXL generator does not advertise two independent CXL x8 endpoints."
        if pipe_direct:
            detail += " The only split option found is PIPE Directx8 + CXLx8."
        return Result(FAIL, "Quartus CXL generator options", detail, evidence[:16])
    return Result(WARN, "Quartus CXL generator options", "Could not prove whether installed CXL generator supports two independent CXL x8 endpoints.", evidence[:16])


def check_hdm_ports(repo):
    if qsf_two_pf_hack(repo):
        qip = qsf_cxl_t3_qip(repo)
        synth = os.path.join(os.path.dirname(qip), "synth", "cxl_t3_2slice.v") if qip else None
        synth_text = read_text(synth) if synth else None
        evidence = line_matches(synth, r"ip2hdm_aximm[01]_awvalid|ip2hdm_aximm[01]_wdata|ip2hdm_aximm[01]_arvalid", 8) if synth else []
        if synth_text and sv_port_declared(synth_text, "ip2hdm_aximm0_") and sv_port_declared(synth_text, "ip2hdm_aximm1_"):
            return Result(PASS, "HDM AXI-MM interfaces", "cxl_t3_2slice exposes both HDM0 and HDM1 AXI-MM channels.", evidence)
        return Result(FAIL, "HDM AXI-MM interfaces", "Two-PF hack enabled, but cxl_t3_2slice HDM0/HDM1 ports were not found.", evidence)

    synth = os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed", "synth", "intel_rtile_cxl_top_cxltyp2_ed.v")
    ip = os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed.ip")
    synth_text = read_text(synth)
    ip_text = read_text(ip)
    evidence = []
    if synth_text is None:
        return Result(FAIL, "HDM AXI-MM interfaces", "Missing synthesized Intel CXL wrapper %s" % synth)
    hdm0 = sv_port_declared(synth_text, "ip2hdm_aximm0_")
    hdm1 = sv_port_declared(synth_text, "ip2hdm_aximm1_")
    hdm1_mapping = interface_has_port_mapping(ip_text, "ip2hdm_aximm1")
    evidence.extend(line_matches(synth, r"ip2hdm_aximm[01]_awvalid|ip2hdm_aximm[01]_wdata|ip2hdm_aximm[01]_arvalid", 8))
    evidence.extend(line_matches(ip, r'interface_mapping altera:name="ip2hdm_aximm1"|port_mapping altera:name="ip2hdm_aximm1', 4))
    if hdm0 and hdm1 and hdm1_mapping:
        return Result(PASS, "HDM AXI-MM interfaces", "Both HDM AXI-MM channels are exposed by the generated IP.", evidence)
    detail = []
    if not hdm0:
        detail.append("HDM0 is missing")
    if not hdm1:
        detail.append("HDM1 ports are missing from synthesized wrapper")
    if not hdm1_mapping:
        detail.append("HDM1 interface mapping has no port mappings")
    return Result(FAIL, "HDM AXI-MM interfaces", "; ".join(detail), evidence)


def check_cxl_io_user_path(repo):
    top = os.path.join(repo, "rtl", "capcxl_g5x8x2_top.sv")
    bridge = os.path.join(repo, "rtl", "capcxl_cxl_io_bridge.sv")
    adapter = os.path.join(repo, "rtl", "capcxl_avmm_256to64.sv")
    pio_top = os.path.join(repo, "rtl", "cxl_pio", "capcxl_cxl_pio_ed_top.sv")
    bam = os.path.join(
        repo, "rtl", "cxl_pio", "generated",
        "intel_pcie_bam_v2_avmm_intf.sv",
    )
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    top_text = read_text(top)
    bridge_text = read_text(bridge)
    adapter_text = read_text(adapter)
    pio_text = read_text(pio_top)
    bam_text = read_text(bam)
    qsf_text = read_text(qsf)
    if top_text is None:
        return Result(FAIL, "CXL.io user completion path", "Missing %s" % top)

    evidence = []
    evidence.extend(line_matches(top, r"u_cxl_io_bridge|u_bar_width_adapter|u_csr_fabric|bar_avmm_", 14))
    evidence.extend(line_matches(bridge, r"capcxl_cxl_pio_ed_top|bar_avmm_", 12))
    evidence.extend(line_matches(pio_top, r"module capcxl_cxl_pio_ed_top|pio_rx_pfnum|bam_(address|read|write)|bar_avmm_", 10))
    evidence.extend(line_matches(bam, r"address_out_of_range|bam_burstcount_o|avmm_write_advance", 8))
    evidence.extend(line_matches(qsf, r"rtl/cxl_pio|capcxl_avmm_256to64", 10))

    inert_patterns = [
        r"\.uio2ip_tx_st0_dvalid\s*\(\s*1'b0\s*\)",
        r"\.uio2ip_tx_st_Hcrdt_init_ack\s*\(\s*3'b0\s*\)",
        r"\.uio2ip_tx_st_Dcrdt_init_ack\s*\(\s*3'b0\s*\)",
        r"\.ip2uio_rx_st0_dvalid\s*\(\s*\)",
        r"\.uio2ip_rx_st_Hcrdt_init\s*\(\s*3'b0\s*\)",
        r"\.uio2ip_rx_st_Dcrdt_init\s*\(\s*3'b0\s*\)",
    ]
    inert_count = sum(
        1 for pattern in inert_patterns if re.search(pattern, top_text)
    )

    missing = []
    if inert_count:
        missing.append("UIO TX/RX or credit-init signals are still tied off")
    if not text_has_all(top_text, [
        "capcxl_cxl_io_bridge u_cxl_io_bridge",
        "capcxl_avmm_256to64 u_bar_width_adapter",
        ".bar_avmm_address",
        ".m_address",
        "bar_csr_address",
    ]) or not has_csr_fabric(top_text):
        missing.append("top-level BAR bridge/adapter/shared CSR fabric chain")
    if not text_has_all(bridge_text, [
        "capcxl_cxl_pio_ed_top",
        "bar_avmm_address",
        "bar_avmm_readdatavalid",
        "bar_avmm_writeresponsevalid",
    ]):
        missing.append("CXL.io bridge BAR Avalon-MM export")
    if not text_has_all(adapter_text, [
        "module capcxl_avmm_256to64",
        "AVMM_DECERR",
        "exactly_one_lane",
        "WAIT_READ_DATA",
    ]):
        missing.append("256-bit to 64-bit BAR adapter")
    if not text_has_all(pio_text, [
        "module capcxl_cxl_pio_ed_top",
        ".BAM_DATAWIDTH",
        ".bam_address_o",
        ".bam_writeresponsevalid_i",
    ]) or "pcie_ed_MEM0" in (pio_text or ""):
        missing.append("local PIO top without the empty RAM backend")
    if not re.search(
        r"assign\s+pio_rx_pfnum\s*=\s*2'h0\s*;",
        pio_text or "",
    ):
        missing.append("PF0 function ownership for private BAR completions")
    if not text_has_all(bam_text, [
        "assign address_out_of_range = |avmm_address_reg[63:pf1_bar0_address_width_hwtcl];",
        "avmm_write_advance",
        "output logic [4:0]",
    ]):
        missing.append("full-aperture 256-bit BAM implementation")
    if not text_has_all(qsf_text, [
        "rtl/cxl_pio/capcxl_cxl_pio_ed_top.sv",
        "rtl/cxl_pio/generated/intel_pcie_bam_v2_avmm_intf.sv",
        "rtl/capcxl_avmm_256to64.sv",
    ]):
        missing.append("active QSF local PIO/BAM/adapter assignments")
    if qsf_text and re.search(
        r"set_global_assignment\s+-name\s+SYSTEMVERILOG_FILE\s+"
        r"/root/.*/cxl_pio/(?:intel_cxl_pio_ed_top|intel_pcie_bam_v2_avmm_intf)\.sv",
        qsf_text,
    ):
        missing.append("active QSF still selects the old vendor PIO top or BAM")

    if missing:
        return Result(
            FAIL,
            "CXL.io user completion path",
            "Missing or unsafe BAR completion path: %s" % "; ".join(missing),
            evidence,
        )

    return Result(
        PASS,
        "CXL.io user completion path",
        "UIO completions use the local 256-bit PIO, and its full 2 MiB BAR master reaches the shared 64-bit CSR fabric through a checked adapter.",
        evidence,
    )


def has_csr_fabric(text):
    return re.search(r'\bcapcxl_csr_fabric(?:\s*#\s*\([^;]*?\))?\s+u_csr_fabric\s*\(', text or '') is not None


def native_memory_profile(repo):
    return 'CAPCXL_NATIVE_MEMORY=1' in (read_text(os.path.join(repo, 'ia780i_golden_top_bbrev1.qsf')) or '')


def check_capcxl_identity_contract(repo):
    router = os.path.join(repo, "rtl", "capcxl_cafu_avmm_router.sv")
    top = os.path.join(repo, "rtl", "capcxl_g5x8x2_top.sv")
    text = read_text(router) or ""
    top_text = read_text(top) or ""
    evidence = line_matches(
        router,
        r"CAPCXL_(ID|CAPS)|capcxl_(id|caps)_sel|SAT_CFG_BASE|write32\[12\]",
        14,
    )
    evidence.extend(line_matches(
        top,
        r"u_cxl_io_bridge|u_bar_width_adapter|u_csr_fabric|bar_csr_address",
        10,
    ))
    missing = []
    for marker in (
        "22'h1C0FF0",
        "22'h1C0FF8",
        "64'h43415043584C0001",
        "64'h000000000000000F",
        "!capcxl_id_sel && !capcxl_caps_sel",
        "SAT_CFG_BYTES",
        "ctrl_write[12]",
    ):
        if marker not in text:
            missing.append(marker)

    id_before_ceu = re.search(
        r"if\s*\(capcxl_id_sel\).*?else if\s*\(capcxl_caps_sel\).*?else if\s*\(cap_sel\).*?else if\s*\(hdm_sel\).*?else if\s*\(ceu_sel\)",
        text,
        re.DOTALL,
    )
    if not id_before_ceu:
        missing.append("identity read priority ahead of CEU")
    if not text_has_all(top_text, [
        "capcxl_cxl_io_bridge u_cxl_io_bridge",
        "capcxl_avmm_256to64 u_bar_width_adapter",
        ".m_address              (bar_csr_address)",
        ".pio_address            (bar_csr_address)",
    ]) or not has_csr_fabric(top_text):
        missing.append("BAR connection from CXL.io PIO through adapter to identity router")
    if native_memory_profile(repo) and not text_has_all(text, ["64'h43415043584c0002", "64'h1f", "memory_cap", "dvsec_sel"]):
        missing.append("native ABI-2 identity and memory policy/DVSEC implementation")

    if missing:
        return Result(
            FAIL,
            "CapCXL BAR identity contract",
            "Missing identity/routing markers: %s" % ", ".join(missing),
            evidence,
        )
    return Result(
        PASS,
        "CapCXL BAR identity contract",
        "PF0 BAR0 exposes the versioned CapCXL ID/capabilities, excludes them from CEU, preserves the SAT module base, and retains Type3 HOSTONLY in HDM control.",
        evidence,
    )


def check_capcxl_driver_contract(kernel_tree):
    if not kernel_tree:
        return Result(INFO, "CapCXL dual-PF driver contract", "No kernel tree was supplied.")

    driver = os.path.join(kernel_tree, "drivers", "cxl", "cxl_type2_accel.c")
    identity = os.path.join(kernel_tree, "drivers", "cxl", "capcxl_identity.h")
    hdm = os.path.join(kernel_tree, "drivers", "cxl", "core", "hdm.c")
    driver_text = read_text(driver) or ""
    identity_text = read_text(identity) or ""
    hdm_text = read_text(hdm) or ""
    evidence = []
    evidence.extend(line_matches(identity, r"CAPCXL_(ID_VALUE|CAPS_REQUIRED|ROLE_TYPE[23])", 8))
    evidence.extend(line_matches(driver, r"capcxl_(detect_role|probe_type[23])|skip_dvsec_range_decode|CAPCXL_HPA_BASE|shared component", 12))
    evidence.extend(line_matches(hdm, r"software commit for Type-3|CXL_DECODER_HOSTONLYMEM", 4))

    missing = []
    identity_markers = [
        "CAPCXL_ID_VALUE",
        "CAPCXL_CAPS_REQUIRED",
        "CAPCXL_PF0_CLASS",
        "CAPCXL_PF1_CLASS",
        "capcxl_role_for_pair",
    ]
    driver_markers = [
        "capcxl_read_identity",
        "capcxl_detect_role",
        "capcxl_probe_type2",
        "capcxl_probe_type3",
        "cxlds->skip_dvsec_range_decode = true",
        "cxlds->reg_map.host = &pdev->dev",
        "CXL_HDM_DECODER0_CTRL_HOSTONLY",
        "devm_cxl_add_cachedev",
        "devm_cxl_add_memdev",
    ]
    for marker in identity_markers:
        if marker not in identity_text:
            missing.append("identity:%s" % marker)
    for name, value in (
        ("CAPCXL_PF0_CLASS", "0x120000"),
        ("CAPCXL_PF1_CLASS", "0x120000"),
        ("CAPCXL_PF0_REVISION", "0x02"),
        ("CAPCXL_PF1_REVISION", "0x02"),
    ):
        if not re.search(
            r"#define\s+%s\s+%s\b" % (re.escape(name), re.escape(value)),
            identity_text,
        ):
            missing.append("identity:%s=%s" % (name, value))
    for marker in driver_markers:
        if marker not in driver_text:
            missing.append("driver:%s" % marker)
    if "using software commit for Type-3 component HDM decoder" not in hdm_text:
        missing.append("core:Type3 manual decoder classification")

    if missing:
        return Result(
            FAIL,
            "CapCXL dual-PF driver contract",
            "Missing driver markers: %s" % ", ".join(missing),
            evidence,
        )
    return Result(
        PASS,
        "CapCXL dual-PF driver contract",
        "The explicit BAR identity and live 120000/rev02 pair select PF0 Type2 cachedev and PF1 Type3 memdev roles; PF1 owns mappings while PF0 supplies the shared component locator.",
        evidence,
    )


def check_cafu_hdm_csr_path(repo):
    top = os.path.join(repo, "rtl", "capcxl_g5x8x2_top.sv")
    router = os.path.join(repo, "rtl", "capcxl_cafu_avmm_router.sv")
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    top_text = read_text(top)
    router_text = read_text(router)
    qsf_text = read_text(qsf)
    fabric_text = read_text(os.path.join(repo, "rtl", "capcxl_csr_fabric.sv")) or ""
    cdc_text = read_text(os.path.join(repo, "rtl", "capcxl_csr_cdc.sv")) or ""
    arbiter_text = read_text(os.path.join(repo, "rtl", "capcxl_csr_arbiter.sv")) or ""

    evidence = []
    evidence.extend(line_matches(top, r"capcxl_cafu_avmm_router|cafu2ip_csr0_cfg_if|ceu_avmm_|sat_cfg_", 12))
    evidence.extend(line_matches(router, r"CXL_CM_CAP_BASE|CXL_HDM_BASE|HDM|cafu2ip_csr0_cfg_if|ip_readdata", 12))
    evidence.extend(line_matches(qsf, r"capcxl_cafu_avmm_router", 2))

    missing = []
    if router_text is None:
        missing.append("missing rtl/capcxl_cafu_avmm_router.sv")
    elif not text_has_all(router_text, [
        "module capcxl_cafu_avmm_router",
        "CXL_CM_CAP_ARRAY_HDR",
        "CXL_CM_HDM_CAP_ENTRY",
        "hdm_gbl_ctrl",
        "hdm_base_low",
        "hdm_size_low",
        "hdm_ctrl",
    ]):
        missing.append("router does not implement the component capability array and HDM decoder CSRs")

    if qsf_text is None or "rtl/capcxl_cafu_avmm_router.sv" not in qsf_text:
        missing.append("QSF does not include rtl/capcxl_cafu_avmm_router.sv")

    for filename in ("capcxl_csr_fabric.sv", "capcxl_csr_cdc.sv", "capcxl_csr_guard.sv", "capcxl_csr_arbiter.sv"):
        if "rtl/" + filename not in (qsf_text or ""):
            missing.append("QSF missing " + filename)
    if "constraints/capcxl_csr_cdc.sdc" not in (qsf_text or ""):
        missing.append("QSF missing CSR mailbox physical constraints")
    if not text_has_all(fabric_text, ["u_cafu_cdc", "u_cafu_guard", "u_arbiter", "u_router",
                                     "cafu_local_address", "hdm_enable_sync_q",
                                     ".ceu_readdata, .ceu_readdatavalid",
                                     ".sat_readdata, .sat_readdatavalid"]):
        missing.append("CAFU/PIO do not share real CEU/SAT routing and HDM state")
    if not text_has_all(cdc_text, ["request_hold_q", "response_hold_q", "request_sync_q",
                                  "acknowledge_sync_q", "TIMEOUT_CYCLES"]):
        missing.append("CAFU mailbox CDC/watchdog missing")
    if not text_has_all(arbiter_text, ["owner_q", "WAIT_DATA", "TIMEOUT_CYCLES"]):
        missing.append("CSR response ownership/watchdog missing")

    if top_text is None:
        missing.append("missing rtl/capcxl_g5x8x2_top.sv")
    else:
        if re.search(r"assign\s+cafu2ip_csr0_cfg_if\s*=\s*(?:'0|96'b0|96'h0)", top_text):
            missing.append("top still ties cafu2ip_csr0_cfg_if to zero")
        if not has_csr_fabric(top_text):
            missing.append("top does not instantiate the shared CSR fabric")
        direct_ceu = re.search(
            r"\.avmm_(?:address|read|write|writedata|byteenable)\s*\(\s*ip2cafu_avmm_",
            top_text,
        )
        direct_ceu_rsp = re.search(
            r"\.avmm_(?:readdata|readdatavalid|waitrequest)\s*\(\s*cafu2ip_avmm_",
            top_text,
        )
        if direct_ceu or direct_ceu_rsp:
            missing.append("CEU is still wired directly to the full CAFU AVMM bus")
        direct_sat = re.search(r"assign\s+sat_cfg_(?:read|write)\s*=\s*ip2cafu_avmm_", top_text)
        if direct_sat:
            missing.append("SAT still decodes the full CAFU AVMM bus in top-level glue")

    if missing:
        return Result(
            FAIL,
            "CAFU HDM CSR path",
            "; ".join(missing),
            evidence,
        )

    return Result(
        PASS,
        "CAFU HDM CSR path",
        "CAFU crosses a request/response mailbox into the shared PIO/CAFU arbiter and real CEU/SAT router; local HDM offsets and sideband are translated/synchronized.",
        evidence,
    )


def check_top_wrapper(repo):
    top = os.path.join(repo, "rtl", "capcxl_g5x8x2_top.sv")
    text = read_text(top)
    if text is None:
        return Result(FAIL, "CapCXL x8+x8 wrapper", "Missing %s" % top)
    rx_width = sv_port_width(text, "cxl_rx_p")
    tx_width = sv_port_width(text, "cxl_tx_p")
    tieoff = re.search(r"assign\s+ip2hdm1_(?:awvalid|wvalid|arvalid)\s*=\s*(?:1'b0|'0)", text) is not None
    cxlx16_note = "CXLx16 IP" in text
    evidence = line_matches(top, r"cxl_rx_p|cxl_tx_p|ip2hdm1_awvalid|ip2hdm1_arvalid|CXLx16 IP|HDM AXI-MM Channel 1", 10)
    if tieoff or cxlx16_note:
        return Result(FAIL, "CapCXL x8+x8 wrapper", "Wrapper still treats HDM1/second path as absent or tied off; rx/tx total lane widths are %s/%s." % (rx_width, tx_width), evidence)
    if rx_width == 16 and tx_width == 16:
        return Result(PASS, "CapCXL x8+x8 wrapper", "Wrapper has 16 total physical lanes and no HDM1 tie-off marker.", evidence)
    return Result(WARN, "CapCXL x8+x8 wrapper", "Could not confirm expected 16 total physical lanes; rx/tx widths are %s/%s." % (rx_width, tx_width), evidence)


def check_type2_sram_backend(repo):
    if native_memory_profile(repo):
        from pathlib import Path
        from check_capcxl_board_backend import check_native_wiring
        try:
            result = check_native_wiring(Path(repo))
        except ValueError as exc:
            return Result(FAIL, "Native two-channel DDR wiring", str(exc))
        return Result(PASS, "Native two-channel DDR wiring",
                      "%d AXI ports connect both protected stripes to DDR; physical retention is checked separately." % result['axi_ports_checked'])
    top = os.path.join(repo, "rtl", "capcxl_g5x8x2_top.sv")
    sram = os.path.join(repo, "rtl", "capcxl_axi_sram.sv")
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    top_text = read_text(top)
    sram_text = read_text(sram)
    qsf_text = read_text(qsf)
    evidence = []
    evidence.extend(line_matches(top, r"capcxl_axi_sram|mc2ip_0_sr_status|ip2hdm_aximm_awvalid|Port 0 Type 2", 10))
    evidence.extend(line_matches(qsf, r"capcxl_axi_sram", 2))
    evidence.extend(line_matches(sram, r"module capcxl_axi_sram|ramstyle|SRAM_ADDR_BITS", 4))

    missing = []
    if sram_text is None:
        missing.append("missing rtl/capcxl_axi_sram.sv")
    elif "module capcxl_axi_sram" not in sram_text:
        missing.append("capcxl_axi_sram module not declared")
    if not text_has_all(top_text, ["capcxl_axi_sram u_p0_sram", "assign mc2ip_0_sr_status"]):
        missing.append("top does not instantiate Type2 SRAM/status path")
    if top_text and re.search(r"\.ip2hdm_aximm_awvalid\s*\(\{mc1_awvalid,\s*mc0_awvalid\}\)", top_text):
        missing.append("mc_top channel0 still receives Type2 write address traffic")
    if top_text and re.search(r"\.ip2hdm_aximm_arvalid\s*\(\{mc1_arvalid,\s*mc0_arvalid\}\)", top_text):
        missing.append("mc_top channel0 still receives Type2 read address traffic")
    if qsf_text is None or "rtl/capcxl_axi_sram.sv" not in qsf_text:
        missing.append("Quartus project does not include capcxl_axi_sram.sv")

    if missing:
        return Result(FAIL, "Type2 SRAM/no-DDR backend", "; ".join(missing), evidence)
    return Result(PASS, "Type2 SRAM/no-DDR backend", "Port 0 Type2 HDM0 terminates in SRAM and mc_top channel0 is inactive.", evidence)


def check_type2_sram_resource_guard(repo):
    if native_memory_profile(repo):
        from pathlib import Path
        from check_capcxl_board_backend import check_backend
        if not Path(repo, 'output_files/ia780i_golden_top_bbrev1.syn.rpt').exists():
            return Result(WARN, "Native DDR/SAT/CEU retention", "A full-board synthesis report is required.")
        try:
            result = check_backend(Path(repo))
        except ValueError as exc:
            return Result(FAIL, "Native DDR/SAT/CEU retention", str(exc))
        return Result(PASS if result['passed'] else FAIL, "Native DDR/SAT/CEU retention",
                      "Both protected slices and their complete DDR payload FIFOs must survive synthesis.")
    sram = os.path.join(repo, "rtl", "capcxl_axi_sram.sv")
    syn_rpt = os.path.join(repo, "output_files", "ia780i_golden_top_bbrev1.syn.rpt")
    sram_text = read_text(sram) or ""
    rpt_text = read_text(syn_rpt) or ""
    evidence = []
    evidence.extend(line_matches(sram, r"rd_data_q|mem_rd_en|rdata\s*=|sram\[", 10))
    evidence.extend(line_matches(syn_rpt, r"u_p0_sram|uninferred due to asynchronous read logic|Logic utilization estimate", 8))

    direct_output_read = re.search(r"\brdata\s*<=\s*sram\s*\[", sram_text) is not None
    has_registered_read = text_has_all(sram_text, ["rd_data_q", "mem_rd_en", "assign rdata = rd_data_q"])
    report_uninferred = "uninferred due to asynchronous read logic" in rpt_text and "u_capcxl|u_p0_sram|sram" in rpt_text

    p0_alms = None
    p0_match = re.search(r"\|u_p0_sram\|\s*;?\s*(\d+)\s*\(", rpt_text)
    if p0_match:
        p0_alms = int(p0_match.group(1))

    problems = []
    if direct_output_read:
        problems.append("SRAM read data is assigned directly from sram[] instead of a dedicated synchronous read register")
    if not has_registered_read:
        problems.append("SRAM module does not expose the expected rd_data_q/mem_rd_en synchronous read structure")
    if report_uninferred:
        problems.append("latest synthesis report still shows u_p0_sram uninferred due to asynchronous read logic")
    if p0_alms is not None and p0_alms > 100000:
        problems.append("latest synthesis report shows u_p0_sram at %d ALMs" % p0_alms)

    if problems:
        return Result(FAIL, "Type2 SRAM resource guard", "; ".join(problems), evidence)
    return Result(PASS, "Type2 SRAM resource guard", "Type2 SRAM uses a synchronous read structure and the latest report does not show the SRAM resource explosion.", evidence)


def check_ia780i_ddr_emif_backend(repo):
    qsf = os.path.join(repo, "ia780i_golden_top_bbrev1.qsf")
    pkg = os.path.join(repo, "rtl", "mc_top", "ddr_mc_top_common_pkg.sv")
    qsf_text = read_text(qsf)
    pkg_text = read_text(pkg)
    macros = parse_qsf_macros(qsf_text)
    sv_files = find_qsf_assignments(qsf_text, "SYSTEMVERILOG_FILE")
    qip_files = find_qsf_assignments(qsf_text, "QIP_FILE")
    ip_files = find_qsf_assignments(qsf_text, "IP_FILE")
    evidence = []
    evidence.extend(line_matches(qsf, r"mc_emif_avmm|emif_cal_two_ch|emif_ddr4|ENABLE_1_SLICE|IA780I", 12))
    evidence.extend(line_matches(pkg, r"ENABLE_1_SLICE|`ifdef IA780I|MCTOP_EMIF_AMM_(ADDR|DATA|BE)_WIDTH", 12))

    missing = []
    if qsf_text is None:
        missing.append("missing active QSF")
    if pkg_text is None:
        missing.append("missing rtl/mc_top/ddr_mc_top_common_pkg.sv")

    has_real_emif = any(value.endswith("rtl/mc_top/mc_emif_avmm.sv") for value in sv_files)
    has_old_shim = any("rtl/mc_emif_avmm_shim.sv" in value for value in sv_files)
    has_emif_qip = any(value.endswith("rtl/mc_top/emif_ddr4_gen/emif_ddr4/emif_ddr4.qip") for value in qip_files)
    has_cal_ip = any(value.endswith("rtl/mc_top/emif_ip/emif_cal_two_ch.ip") for value in ip_files)
    has_ia780i_macro = macros.get("IA780I") == "1"
    has_one_slice_macro = "ENABLE_1_SLICE" in macros
    has_ia780i_512 = text_has_all(
        pkg_text,
        [
            "`ifdef IA780I",
            "localparam MCTOP_EMIF_AMM_ADDR_WIDTH      = 28;",
            "localparam MCTOP_EMIF_AMM_DATA_WIDTH      = 512;",
            "localparam MCTOP_EMIF_AMM_BE_WIDTH        = (MCTOP_EMIF_AMM_DATA_WIDTH/8);",
        ],
    )

    if not has_real_emif:
        missing.append("QSF does not include rtl/mc_top/mc_emif_avmm.sv")
    if has_old_shim:
        missing.append("QSF still includes old rtl/mc_emif_avmm_shim.sv")
    if not has_emif_qip:
        missing.append("QSF does not include real emif_ddr4.qip")
    if not has_cal_ip:
        missing.append("QSF does not include emif_cal_two_ch.ip")
    if not has_ia780i_macro:
        missing.append("QSF does not define IA780I=1")
    if has_one_slice_macro:
        missing.append("QSF defines ENABLE_1_SLICE, which breaks the two-channel HDM1 memory path")
    if not has_ia780i_512:
        missing.append("ddr_mc_top_common_pkg.sv does not expose the expected IA780I 512-bit EMIF AVMM width")

    if missing:
        return Result(FAIL, "IA780I DDR EMIF backend", "; ".join(missing), evidence)
    return Result(PASS, "IA780I DDR EMIF backend", "Active project uses real two-channel IA780I EMIF collateral with 512-bit AVMM and no one-slice macro.", evidence)


def check_vip_example(repo, vip, vip_example):
    if not vip_example:
        vip_example = first_existing([
            os.path.join(repo, "vip_work", "examples", "sverilog", "cxl_subsystem_svt", "tb_cxl_subsystem_uvm_basic_sys"),
            os.path.join(vip or "", "vip", "svt", "cxl_subsystem_svt", "X-2025.06", "examples", "sverilog", "tb_cxl_subsystem_uvm_basic_sys"),
        ])
    if not vip_example:
        return [
            Result(FAIL, "Synopsys VIP example", "No VIP example path found. Pass --vip-example or run dw_vip_setup first.")
        ]

    user_defines = os.path.join(vip_example, "env", "svt_cxl_subsystem_user_defines.svi")
    topology = os.path.join(vip_example, "topology_snps_vip_cxl_b2b.svi")
    topology_alias = os.path.join(vip_example, "svt_cxl_subsystem_topology_file.svi")
    testlist = os.path.join(vip_example, "env", "cxl_io_testlist.svi")
    two_env_test = os.path.join(vip_example, "tests", "ts.cxl_x8x8_two_env_smoke.sv")
    define_text = read_text(user_defines)
    topology_text = read_text(topology)
    topology_alias_text = read_text(topology_alias)
    testlist_text = read_text(testlist)
    two_env_test_text = read_text(two_env_test)
    results = []

    max_links = find_define_value(define_text, "SVT_CXL_SUBSYSTEM_MAX_NUM_LINKS")
    max_width = find_define_value(define_text, "SVT_PCIE_TEST_SUITE_MAX_LINK_WIDTH")
    two_env_mode = (
        max_links == 1
        and max_width == 8
        and text_has_all(
            define_text,
            [
                "SNPS_CXL_MULTI_LINK_ENV",
                "SVT_CXL_SUBSYSTEM_ENABLE_EXPERIMENTAL_2X8_TOPOLOGY",
            ],
        )
        and text_has_all(testlist_text, ["ts.cxl_x8x8_two_env_smoke.sv"])
        and text_has_all(two_env_test_text, ["env1", "cust_cfg1", "link_1_vif_0", "link_1_vif_1"])
    )
    evidence = []
    evidence.extend(line_matches(user_defines, r"SNPS_CXL_MULTI_LINK_ENV|SVT_CXL_SUBSYSTEM_ENABLE_EXPERIMENTAL_2X8_TOPOLOGY|SVT_CXL_SUBSYSTEM_MAX_NUM_LINKS|SVT_PCIE_TEST_SUITE_MAX_LINK_WIDTH", 8))
    evidence.extend(line_matches(testlist, r"ts\.cxl_x8x8_two_env_smoke\.sv", 2))
    evidence.extend(line_matches(two_env_test, r"cust_cfg1|env1|link_1_vif_[01]", 6))
    if define_text is None:
        results.append(Result(FAIL, "Synopsys VIP link defines", "Missing %s" % user_defines))
    elif two_env_mode:
        results.append(Result(PASS, "Synopsys VIP link defines", "VIP uses two independent one-link subsystem envs, each capped at x8 width.", evidence))
    elif max_links is not None and max_links >= 2 and max_width == 8:
        results.append(Result(PASS, "Synopsys VIP link defines", "VIP defines request %d links at x%d maximum width." % (max_links, max_width), evidence))
    else:
        results.append(Result(FAIL, "Synopsys VIP link defines", "Expected either one two-link env or two one-link envs at max width 8; found links=%s width=%s." % (max_links, max_width), evidence))

    if topology_text is None:
        results.append(Result(FAIL, "Synopsys VIP topology", "Missing %s" % topology))
    else:
        create_links = len(re.findall(r"\bSVT_PCIE_ICM_CREATE_LINK\s*\(", topology_text))
        alias_create_links = len(re.findall(r"\bSVT_PCIE_ICM_CREATE_LINK\s*\(", topology_alias_text or ""))
        topology_evidence = line_matches(topology, r"SVT_PCIE_ICM_CREATE_LINK|CREATE_PORT|CREATE_ENDPOINT", 10)
        topology_evidence.extend(line_matches(topology_alias, r"SVT_PCIE_ICM_CREATE_LINK|CREATE_PORT|CREATE_ENDPOINT", 10))
        if create_links >= 2 and (topology_alias_text is None or alias_create_links >= 2):
            results.append(Result(PASS, "Synopsys VIP topology", "VIP topology creates two x8 links%s." % (" in both topology include files" if topology_alias_text else ""), topology_evidence))
        else:
            results.append(Result(FAIL, "Synopsys VIP topology", "Expected two VIP links for x8+x8; topology creates %d and alias creates %d." % (create_links, alias_create_links), topology_evidence))

    base_test = None
    if vip:
        base_test = find_file_containing(vip, "svt_cxl_subsystem_base_test.sv", "Negotiated Link Width")
    if base_test:
        evidence = line_matches(base_test, r"Negotiated Link Width", 4)
        results.append(Result(INFO, "VIP negotiated width hook", "VIP base test logs negotiated link width; use this in simulation for final dynamic confirmation.", evidence))
    elif vip:
        results.append(Result(WARN, "VIP negotiated width hook", "Could not find the VIP negotiated-width log hook under %s." % vip))

    return results


def check_vip_sim_log(sim_log):
    if not sim_log:
        return []
    text = read_text(sim_log)
    if text is None:
        return [Result(FAIL, "VIP simulation log", "Missing %s" % sim_log)]

    evidence = []
    evidence.extend(line_matches(sim_log, r"test_top\.spd_[23]|link_1_vif_[01]|uvm_test_top\.env1", 10))
    evidence.extend(line_matches(sim_log, r"UVM_FATAL|UVM_ERROR|License checkout failure|Checkout denied|X8X8_TOPOLOGY", 10))
    has_topology = text_has_all(
        text,
        [
            "test_top.spd_2",
            "test_top.spd_3",
            "uvm_test_top.env1",
            "link_1_vif_0",
            "link_1_vif_1",
        ],
    )
    topology_fatal = re.search(r"UVM_FATAL.*X8X8_TOPOLOGY", text) is not None
    license_fatal = "License checkout failure" in text or "Checkout denied" in text

    results = []
    if has_topology and not topology_fatal:
        results.append(Result(PASS, "VIP sim topology evidence", "VCS built the second x8 link and second independent subsystem env before run-time exit.", evidence[:14]))
    else:
        results.append(Result(FAIL, "VIP sim topology evidence", "VCS log does not prove the second x8 link and env1 were built.", evidence[:14]))
    if license_fatal:
        results.append(Result(WARN, "VIP run-time license", "Simulation stopped at 0 ps because the Synopsys CXL VIP license feature was not available; dynamic link training/enumeration was not reached.", evidence[-10:]))
    elif re.search(r"\bUVM_FATAL\b|\bUVM_ERROR\b", text):
        results.append(Result(FAIL, "VIP run-time status", "Simulation log contains UVM errors or fatals.", evidence[-10:]))
    else:
        results.append(Result(PASS, "VIP run-time status", "Simulation log has no UVM_ERROR/UVM_FATAL markers.", evidence[-10:]))
    return results


def find_hack_ip_files(root):
    if not root or not os.path.isdir(root):
        return []
    found = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [
            name for name in dirnames
            if name not in (".git", "output_files", "db", "incremental_db")
        ]
        for filename in filenames:
            if not filename.endswith(".ip"):
                continue
            if not filename.startswith("intel_rtile_cxl_top_cxltyp"):
                continue
            if "_x8" not in filename:
                continue
            found.append(os.path.join(dirpath, filename))
    return sorted(found)


def generated_sopcinfo_for_ip(ip_path):
    variant = os.path.splitext(os.path.basename(ip_path))[0]
    candidates = [
        os.path.join(os.path.dirname(ip_path), variant, "%s.sopcinfo" % variant),
        os.path.join(os.path.dirname(ip_path), "%s.sopcinfo" % variant),
    ]
    for candidate in candidates:
        if os.path.exists(candidate):
            return candidate
    for dirpath, dirnames, filenames in os.walk(os.path.dirname(ip_path)):
        dirnames[:] = [name for name in dirnames if name not in ("output_files", "db", "incremental_db")]
        name = "%s.sopcinfo" % variant
        if name in filenames:
            return os.path.join(dirpath, name)
    return None


def generated_wrapper_for_ip(ip_path):
    variant = os.path.splitext(os.path.basename(ip_path))[0]
    candidates = [
        os.path.join(os.path.dirname(ip_path), variant, "synth", "%s.v" % variant),
        os.path.join(os.path.dirname(ip_path), "synth", "%s.v" % variant),
    ]
    for candidate in candidates:
        if os.path.exists(candidate):
            return candidate
    for dirpath, dirnames, filenames in os.walk(os.path.dirname(ip_path)):
        dirnames[:] = [name for name in dirnames if name not in ("output_files", "db", "incremental_db")]
        name = "%s.v" % variant
        if name in filenames:
            return os.path.join(dirpath, name)
    return None


def qsys_generate_log_for_ip(ip_path):
    candidates = [
        os.path.join(os.path.dirname(ip_path), "qsys_generate_synth.log"),
    ]
    for candidate in candidates:
        if os.path.exists(candidate):
            return candidate
    for dirpath, dirnames, filenames in os.walk(os.path.dirname(ip_path)):
        dirnames[:] = [name for name in dirnames if name not in ("output_files", "db", "incremental_db")]
        if "qsys_generate_synth.log" in filenames:
            return os.path.join(dirpath, "qsys_generate_synth.log")
    return None


def check_one_hack_candidate(repo, ip_path):
    ip_text = read_text(ip_path)
    sopcinfo = generated_sopcinfo_for_ip(ip_path)
    wrapper = generated_wrapper_for_ip(ip_path)
    qsys_log = qsys_generate_log_for_ip(ip_path)
    sopc_text = read_text(sopcinfo) if sopcinfo else None
    wrapper_text = read_text(wrapper) if wrapper else None
    qsys_log_text = read_text(qsys_log) if qsys_log else None

    variant = os.path.splitext(os.path.basename(ip_path))[0]
    design_type = find_parameter_value(ip_text, "DESIGN_TYPE")
    lane_width = find_parameter_value(ip_text, "CXL_LANE_WIDTH")
    hssi_topology = find_parameter_value(sopc_text, "hssi_ctr_topology")
    hssi_topology_hwtcl = find_parameter_value(sopc_text, "hssi_ctr_topology_hwtcl")
    independent_x8x8 = find_parameter_value(sopc_text, "hssi_ctr_independent_pcie_x8x8")
    true_independent = find_parameter_value(sopc_text, "hssi_ctr_true_independent_support_mode")
    rx_width = sv_port_width(wrapper_text, "cxl_rx_p")
    tx_width = sv_port_width(wrapper_text, "cxl_tx_p")

    evidence = []
    evidence.extend(line_matches(ip_path, r"DESIGN_TYPE|CXL_LANE_WIDTH|CXLIPUNIQID", 8))
    if sopcinfo:
        evidence.extend(line_matches(
            sopcinfo,
            r"CXL_LANE_WIDTH|hssi_ctr_topology|hssi_ctr_topology_hwtcl|hssi_ctr_independent_pcie_x8x8|hssi_ctr_true_independent_support_mode|pipe_direct",
            12,
        ))
    if wrapper:
        evidence.extend(line_matches(wrapper, r"\bcxl_rx_p\b|\bcxl_tx_p\b", 4))
    if qsys_log:
        evidence.extend(line_matches(
            qsys_log,
            r"Error:|Generation failed|failed in satisfying rule|pcie_x8x8|full_tlp_bypass|virtual_num_of_pf|virtual_functional_mode|CVP BAR",
            12,
        ))

    if qsys_log_text and re.search(r"Generation failed|failed in satisfying rule|^\S.*Error:", qsys_log_text, re.MULTILINE):
        return Result(
            FAIL,
            "Hack candidate %s" % variant,
            "qsys-generate failed for this candidate; residual sopcinfo/wrapper files are not usable generated IP.",
            evidence,
        )

    missing = []
    if design_type not in ("IP-cxltyp2", "IP-cxltyp3ddr"):
        missing.append("unexpected DESIGN_TYPE=%s" % design_type)
    if lane_width not in ("PIPE Directx8 + CXLx8", "CXLx8 + CXLx8"):
        missing.append("unexpected CXL_LANE_WIDTH=%s" % lane_width)
    if not sopcinfo:
        missing.append("missing generated sopcinfo")
    if not wrapper:
        missing.append("missing generated synth wrapper")
    if rx_width != 16 or tx_width != 16:
        missing.append("wrapper rx/tx width is %s/%s, expected 16/16" % (rx_width, tx_width))
    if missing:
        return Result(FAIL, "Hack candidate %s" % variant, "; ".join(missing), evidence)

    if lane_width == "PIPE Directx8 + CXLx8":
        return Result(
            FAIL,
            "Hack candidate %s" % variant,
            "Generated as %s, but lower HSSI is %s/%s with independent x8x8=%s. This is one CXL x8 plus PIPE direct, not a second CXL endpoint." % (
                lane_width,
                hssi_topology,
                hssi_topology_hwtcl,
                independent_x8x8,
            ),
            evidence,
        )

    if hssi_topology_hwtcl == "pcie_x8x8" or hssi_topology == "pcie_x8x8":
        return Result(
            WARN,
            "Hack candidate %s" % variant,
            "Forged CXLx8 + CXLx8 reached lower HSSI topology %s/%s. This is the closest static candidate, but it is still unsupported until a dual-instance Quartus fit and enumeration pass." % (
                hssi_topology,
                hssi_topology_hwtcl,
            ),
            evidence,
        )

    return Result(
        FAIL,
        "Hack candidate %s" % variant,
        "Forged CXLx8 + CXLx8 did not stick; lower HSSI is %s/%s, independent x8x8=%s, true independent=%s." % (
            hssi_topology,
            hssi_topology_hwtcl,
            independent_x8x8,
            true_independent,
        ),
        evidence,
    )


def check_hack_candidates(repo, hack_root):
    root = hack_root if os.path.isabs(hack_root) else os.path.join(repo, hack_root)
    ip_files = find_hack_ip_files(root)
    if not ip_files:
        return [Result(FAIL, "Hack CXL candidates", "No generated hack IP files found under %s." % root)]

    results = [check_one_hack_candidate(repo, path) for path in ip_files]
    type2 = any(find_parameter_value(read_text(path), "DESIGN_TYPE") == "IP-cxltyp2" for path in ip_files)
    type3 = any(find_parameter_value(read_text(path), "DESIGN_TYPE") == "IP-cxltyp3ddr" for path in ip_files)
    lane_values = sorted(set(
        value for value in (find_parameter_value(read_text(path), "CXL_LANE_WIDTH") for path in ip_files)
        if value
    ))
    if type2 and type3:
        results.insert(0, Result(
            PASS,
            "Hack CXL candidate pair",
            "Found generated Type2 and Type3 candidate IPs under %s with lane request(s): %s." % (rel(root, repo), ", ".join(lane_values)),
        ))
    else:
        results.insert(0, Result(
            FAIL,
            "Hack CXL candidate pair",
            "Expected both Type2 and Type3 candidates under %s; found Type2=%s Type3=%s." % (rel(root, repo), type2, type3),
        ))
    return results


def check_lane_count(repo):
    if qsf_two_pf_hack(repo):
        qip = qsf_cxl_t3_qip(repo)
        synth = os.path.join(os.path.dirname(qip), "synth", "cxl_t3_2slice.v") if qip else None
        text = read_text(synth) if synth else None
        if text is None:
            return Result(WARN, "Physical lane port width", "Missing cxl_t3_2slice wrapper for lane width check.")
        rx_width = sv_port_width(text, "cxl_rx_p")
        tx_width = sv_port_width(text, "cxl_tx_p")
        evidence = line_matches(synth, r"\bcxl_rx_p\b|\bcxl_tx_p\b", 4)
        if rx_width == 16 and tx_width == 16:
            return Result(INFO, "Physical lane port width", "cxl_t3_2slice has one 16-lane CXL endpoint for the two-PF hack.", evidence)
        return Result(WARN, "Physical lane port width", "Expected one x16 CXL endpoint for two-PF hack; found rx=%s tx=%s." % (rx_width, tx_width), evidence)

    synth = os.path.join(repo, "intel_rtile_cxl_top_cxltyp2_ed", "synth", "intel_rtile_cxl_top_cxltyp2_ed.v")
    text = read_text(synth)
    if text is None:
        return Result(WARN, "Physical lane port width", "Missing synthesized wrapper for lane width check.")
    rx_width = sv_port_width(text, "cxl_rx_p")
    tx_width = sv_port_width(text, "cxl_tx_p")
    evidence = line_matches(synth, r"\bcxl_rx_p\b|\bcxl_tx_p\b", 4)
    if rx_width == 16 and tx_width == 16:
        return Result(INFO, "Physical lane port width", "Generated wrapper has 16 total CXL lanes. This is necessary but does not prove two x8 links.", evidence)
    return Result(WARN, "Physical lane port width", "Expected 16 total CXL lanes for x8+x8; found rx=%s tx=%s." % (rx_width, tx_width), evidence)


def print_results(results, repo):
    fail_count = 0
    warn_count = 0
    for result in results:
        if result.status == FAIL:
            fail_count += 1
        elif result.status == WARN:
            warn_count += 1
        print("[%s] %s" % (result.status, result.name))
        print("  %s" % result.detail)
        for entry in result.evidence:
            print("  - %s" % rel_evidence(entry, repo))
    print("")
    if fail_count:
        print("SUMMARY: FAIL (%d failing check%s, %d warning%s)" % (
            fail_count,
            "" if fail_count == 1 else "s",
            warn_count,
            "" if warn_count == 1 else "s",
        ))
    else:
        print("SUMMARY: PASS (%d warning%s)" % (
            warn_count,
            "" if warn_count == 1 else "s",
        ))
    return fail_count


def main(argv):
    parser = argparse.ArgumentParser(description="Verify CapCXL CXL topology and host-facing integration.")
    parser.add_argument("--repo", default=os.getcwd(), help="CapCXL repo root")
    parser.add_argument("--vip", default=os.environ.get("DESIGNWARE_HOME"), help="Synopsys CXL subsystem VIP root")
    parser.add_argument("--vip-example", default=None, help="Installed VIP example directory from dw_vip_setup")
    parser.add_argument("--vip-sim-log", default=None, help="Optional VCS simulation log to inspect for x8+x8 topology evidence")
    parser.add_argument("--hack-candidates", action="store_true", help="Also inspect generated unsupported IP candidates under --hack-root")
    parser.add_argument("--hack-root", default="ip_hack", help="Directory containing generated hack candidates, relative to repo by default")
    parser.add_argument(
        "--kernel-tree",
        default=os.environ.get("CAPCXL_KERNEL_TREE", "/home/victoryang00/cxl"),
        help="Kernel tree containing the CapCXL dual-PF driver",
    )
    args = parser.parse_args(argv)

    repo = os.path.abspath(args.repo)
    vip = os.path.abspath(args.vip) if args.vip else None
    vip_example = os.path.abspath(args.vip_example) if args.vip_example else None

    two_pf_hack = qsf_two_pf_hack(repo)
    generator_result = (
        Result(INFO, "Quartus CXL generator options", "Two-PF hack uses imported cxl_t3_2slice collateral; vendor two-x8 generation support is not required for this target.")
        if two_pf_hack else
        check_quartus_cxl_generator()
    )

    results = [
        check_qsf(repo),
        check_quartus_signoff(repo),
        check_ia780i_active_device(repo),
        check_ia780i_ddr_single_rank_pins(repo),
        check_ip_topology(repo),
        check_imported_ip_device_target(repo),
        generator_result,
        check_lane_count(repo),
        check_hdm_ports(repo),
        check_cxl_io_user_path(repo),
        check_capcxl_identity_contract(repo),
        (Result(INFO, "Native memory driver", "ABI 2 uses sw/driver/capcxl_memory.c; its matching-kernel build and hardware probe are validated separately.")
         if native_memory_profile(repo) else
         check_capcxl_driver_contract(os.path.abspath(args.kernel_tree) if args.kernel_tree else None)),
        check_cafu_hdm_csr_path(repo),
        check_top_wrapper(repo),
        check_type2_sram_backend(repo),
        check_type2_sram_resource_guard(repo),
        check_ia780i_ddr_emif_backend(repo),
    ]
    if args.hack_candidates:
        results.extend(check_hack_candidates(repo, args.hack_root))
    if two_pf_hack and not vip_example and not args.vip_sim_log:
        results.append(Result(INFO, "Synopsys VIP example", "Skipped x8+x8 VIP checks because the active target is one CXLx16 endpoint with two PF/functions."))
    else:
        results.extend(check_vip_example(repo, vip, vip_example))
    results.extend(check_vip_sim_log(os.path.abspath(args.vip_sim_log) if args.vip_sim_log else None))

    failures = print_results(results, repo)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
