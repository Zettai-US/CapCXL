#!/usr/bin/env python3
"""Unit tests for Quartus artifact signoff checks."""

import os
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import verify_cxl_x8x8 as verify


PROJECT = "ia780i_golden_top_bbrev1"


class QuartusSignoffTest(unittest.TestCase):
    def setUp(self):
        self.tempdir = tempfile.TemporaryDirectory()
        self.repo = self.tempdir.name
        self.output = os.path.join(self.repo, "output_files")
        os.mkdir(self.output)
        self.qsf = os.path.join(self.repo, PROJECT + ".qsf")
        self.sta = os.path.join(self.output, PROJECT + ".sta.rpt")
        self.sof = os.path.join(self.output, PROJECT + ".sof")
        self._write(self.qsf, "set_global_assignment -name DEVICE test\n")

    def tearDown(self):
        self.tempdir.cleanup()

    @staticmethod
    def _write(path, text):
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)

    def _write_artifacts(self, summary):
        self._write(self.sta, summary)
        self._write(self.sof, "sof")
        future = time.time() + 1
        os.utime(self.sta, (future, future))
        os.utime(self.sof, (future, future))

    def test_passing_timing_and_fresh_artifacts(self):
        self._write_artifacts(
            "; Worst-case Slack ; 0.125 ; 0.000 ; 0.010 ; 0.020 ; 0.100 ;\n"
        )
        self.assertEqual(verify.check_quartus_signoff(self.repo).status,
                         verify.PASS)

    def test_negative_slack_fails(self):
        self._write_artifacts(
            "Critical Warning (332148): Timing requirements not met\n"
            "; Worst-case Slack ; -3.159 ; 0.000 ; -2.827 ; -85.815 ; 0.1 ;\n"
        )
        result = verify.check_quartus_signoff(self.repo)
        self.assertEqual(result.status, verify.FAIL)
        self.assertIn("timing requirements", result.detail.lower())

    def test_newer_qsf_marks_artifacts_stale(self):
        self._write_artifacts(
            "; Worst-case Slack ; 0.125 ; 0.000 ; 0.010 ; 0.020 ; 0.100 ;\n"
        )
        future = time.time() + 2
        os.utime(self.qsf, (future, future))
        result = verify.check_quartus_signoff(self.repo)
        self.assertEqual(result.status, verify.FAIL)
        self.assertIn("stale", result.detail.lower())

    def test_missing_report_warns(self):
        result = verify.check_quartus_signoff(self.repo)
        self.assertEqual(result.status, verify.WARN)


class BarPathVerifierTest(unittest.TestCase):
    def setUp(self):
        self.tempdir = tempfile.TemporaryDirectory()
        self.repo = self.tempdir.name
        os.makedirs(os.path.join(self.repo, "rtl", "cxl_pio", "generated"))

    def tearDown(self):
        self.tempdir.cleanup()

    def write(self, relative, text):
        path = os.path.join(self.repo, relative)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)

    def test_uio_bridge_without_bar_backend_fails(self):
        self.write(
            "rtl/capcxl_g5x8x2_top.sv",
            "capcxl_cxl_io_bridge u_cxl_io_bridge();\n",
        )
        result = verify.check_cxl_io_user_path(self.repo)
        self.assertEqual(result.status, verify.FAIL)
        self.assertIn("bar", result.detail.lower())

    def test_identity_constants_without_bar_connection_fail(self):
        self.write(
            "rtl/capcxl_cafu_avmm_router.sv",
            """
            localparam SAT_CFG_BASE = 16'h1000;
            localparam CAPCXL_ID_ADDR = 22'h1C0FF0;
            localparam CAPCXL_CAPS_ADDR = 22'h1C0FF8;
            localparam CAPCXL_ID = 64'h43415043584C0001;
            localparam CAPCXL_CAPS = 64'h000000000000000F;
            wire ceu_sel = !capcxl_id_sel && !capcxl_caps_sel;
            wire hostonly = ctrl_write[12];
            if (capcxl_id_sel) begin end
            else if (capcxl_caps_sel) begin end
            else if (cap_sel) begin end
            else if (hdm_sel) begin end
            else if (ceu_sel) begin end
            """,
        )
        self.write("rtl/capcxl_g5x8x2_top.sv", "")
        result = verify.check_capcxl_identity_contract(self.repo)
        self.assertEqual(result.status, verify.FAIL)
        self.assertIn("bar", result.detail.lower())

    def test_native_identity_requires_both_generated_wrappers(self):
        ip = os.path.join(self.repo, 'ip', 'cxl_t3_2slice')
        self.write('ia780i_golden_top_bbrev1.qsf',
                   'set_global_assignment -name VERILOG_MACRO "CAPCXL_USE_CXL_T3_2PF_HACK=1"\n'
                   'set_global_assignment -name VERILOG_MACRO "CAPCXL_NATIVE_MEMORY=1"\n'
                   f'set_global_assignment -name QIP_FILE {ip}/cxl_t3_2slice.qip\n')
        body = """
          .PF0_CCRID_RID (8'b00000011) .PF0_CCRID_PI (8'b00010000)
          .PF0_CCRID_SUBCC (8'b00000010) .PF0_CCRID_BCC (8'b00000101)
          .PF1_CCRID_RID (8'b00000011) .PF1_CCRID_PI (8'b00000000)
          .PF1_CCRID_SUBCC (8'b00000000) .PF1_CCRID_BCC (8'b00010010)
        """
        for kind in ('synth', 'sim'):
            self.write(f'ip/cxl_t3_2slice/{kind}/cxl_t3_2slice.v', body)
        self.assertEqual(verify.check_ip_topology(self.repo).status, verify.PASS)
        self.write('ip/cxl_t3_2slice/sim/cxl_t3_2slice.v',
                   body.replace(".PF1_CCRID_BCC (8'b00010010)", ".PF1_CCRID_BCC (8'b00000101)"))
        self.assertEqual(verify.check_ip_topology(self.repo).status, verify.FAIL)


if __name__ == "__main__":
    unittest.main()
