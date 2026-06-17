#!/usr/bin/env python3
"""Static CXL x8+x8 and Synopsys VIP topology verifier.

This checks that the repo and VIP example are configured for two Gen5 x8 links,
512-bit HDM data, Type 2 shadow C-bit control, and Type 3 DDR expansion.
It is intentionally static: use the reported VIP log hook to confirm negotiated
link width after the DUT is connected to a two-link VIP simulation.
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
    evidence = line_matches(qsf, r"CAPCXL_LINK_2X8_GEN5|CAPCXL_AXI_DATA_WIDTH_512|CAPCXL_TYPE2_SHADOW_CBIT|CAPCXL_TYPE3_DDR_EXPANDER", 8)
    if missing:
        return Result(FAIL, "Quartus target macros", "Missing or wrong macros: %s" % ", ".join(missing), evidence)
    return Result(PASS, "Quartus target macros", "Requested 2x8 Gen5, 512-bit, Type2 shadow C-bit, and Type3 DDR expander macros are set.", evidence)


def check_ip_topology(repo):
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
    cxlx16 = False
    x8_hints = False
    for path, text in texts:
        if "CXLx16" in text:
            cxlx16 = True
            evidence.extend(line_matches(path, r"CXL_LANE_WIDTH|top_topology_hwtcl|CXLx16", 4))
        if re.search(r"CXLx8|2x8|x8x8", text, re.IGNORECASE):
            x8_hints = True
    if cxlx16:
        return Result(FAIL, "Intel CXL IP topology", "Generated IP is configured as CXLx16, not two independent x8 links.", evidence[:8])
    if x8_hints:
        return Result(PASS, "Intel CXL IP topology", "IP metadata contains x8/x8x8 topology hints and no CXLx16 marker.")
    return Result(WARN, "Intel CXL IP topology", "No CXLx16 marker found, but no clear x8+x8 topology marker was found either.")


def check_hdm_ports(repo):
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


def check_lane_count(repo):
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
    parser = argparse.ArgumentParser(description="Verify CapCXL x8+x8 Gen5 plus Synopsys CXL VIP topology.")
    parser.add_argument("--repo", default=os.getcwd(), help="CapCXL repo root")
    parser.add_argument("--vip", default=os.environ.get("DESIGNWARE_HOME"), help="Synopsys CXL subsystem VIP root")
    parser.add_argument("--vip-example", default=None, help="Installed VIP example directory from dw_vip_setup")
    parser.add_argument("--vip-sim-log", default=None, help="Optional VCS simulation log to inspect for x8+x8 topology evidence")
    args = parser.parse_args(argv)

    repo = os.path.abspath(args.repo)
    vip = os.path.abspath(args.vip) if args.vip else None
    vip_example = os.path.abspath(args.vip_example) if args.vip_example else None

    results = [
        check_qsf(repo),
        check_ip_topology(repo),
        check_lane_count(repo),
        check_hdm_ports(repo),
        check_top_wrapper(repo),
        check_type2_sram_backend(repo),
    ]
    results.extend(check_vip_example(repo, vip, vip_example))
    results.extend(check_vip_sim_log(os.path.abspath(args.vip_sim_log) if args.vip_sim_log else None))

    failures = print_results(results, repo)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
