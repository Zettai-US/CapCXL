#!/usr/bin/env python3
"""Regression checks for the local IA-780I CXL reset/IP contract."""

import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]


class CapCXLResetContractTest(unittest.TestCase):
    def test_board_uses_hardware_enumerated_ninit_done_level(self):
        board_top = (ROOT / "ia780i_golden_top.v").read_text()
        self.assertRegex(
            board_top,
            r"intel_reset_release\s+u_intel_reset_release\s*\(\s*"
            r"\.ninit_done\s*\(\s*capcxl_ninit_done\s*\)",
            "IA-780I board top must instantiate the Reset Release IP",
        )
        self.assertRegex(
            board_top,
            r"\.nInit_done\s*\(\s*1'b0\s*\)",
            "CXL IP must use the nInit_done level that enumerated in capcxl5",
        )
        self.assertNotRegex(
            board_top, r"\.nInit_done\s*\(\s*capcxl_ninit_done\s*\)"
        )

    def test_wrapper_keeps_cxl_reset_handshake_at_enumerated_baseline(self):
        wrapper = (ROOT / "rtl/capcxl_g5x8x2_top.sv").read_text()
        self.assertRegex(wrapper, r"\.ip2usr_cxlreset_req\s*\(\s*\)")
        self.assertRegex(wrapper, r"\.usr2ip_cxlreset_ack\s*\(\s*1'b0\s*\)")
        self.assertNotRegex(wrapper, r"logic\s+ip2usr_cxlreset_req\s*;")
        self.assertNotRegex(wrapper, r"logic\s+usr2ip_cxlreset_ack\s*;")

    def test_wrapper_keeps_local_two_pf_ip(self):
        wrapper = (ROOT / "rtl/capcxl_g5x8x2_top.sv").read_text()
        self.assertRegex(wrapper, r"\bcxl_t3_2slice\s+u_cxl_ip\s*\(")
        self.assertNotRegex(
            wrapper, r"\bintel_rtile_cxl_top_cxltyp2_ed\s+u_cxl_ip\s*\("
        )

    def test_type3_boot_contract_does_not_publish_legacy_memsize(self):
        wrapper = (ROOT / "rtl/capcxl_g5x8x2_top.sv").read_text()
        self.assertRegex(
            wrapper,
            r"assign\s+mc2ip_memsize\s*=\s*64'b0\s*;",
            "Quartus 23.1+ CXL IP requires mc2ip_memsize to be tied to zero",
        )
        self.assertNotRegex(
            wrapper,
            r"assign\s+mc2ip_memsize\s*=\s*64'h[0-9a-fA-F_]*[1-9a-fA-F]"
            r"[0-9a-fA-F_]*\s*;",
        )

    def test_qsf_matches_local_device_and_two_pf_ip(self):
        qsf = (ROOT / "ia780i_golden_top_bbrev1.qsf").read_text()
        self.assertRegex(qsf, r"DEVICE\s+AGIB023R18A1E2VR0")
        self.assertIn("cxl_t3_2slice_noipmeta.qip", qsf)
        self.assertNotRegex(qsf, r"IP_FILE\s+intel_rtile_cxl_top_cxltyp2_ed\.ip")


if __name__ == "__main__":
    unittest.main()
