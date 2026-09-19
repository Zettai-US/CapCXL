#!/usr/bin/env python3

import pathlib
import shutil
import subprocess
import os
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
QSF = ROOT / "ia780i_golden_top_bbrev1.qsf"
BRIDGE = ROOT / "rtl" / "capcxl_cxl_io_bridge.sv"
TOP = ROOT / "rtl" / "capcxl_g5x8x2_top.sv"
ADAPTER = ROOT / "rtl" / "capcxl_avmm_256to64.sv"
PIO_TOP = ROOT / "rtl" / "cxl_pio" / "capcxl_cxl_pio_ed_top.sv"
PATCHED_BAM = (
    ROOT
    / "rtl"
    / "cxl_pio"
    / "generated"
    / "intel_pcie_bam_v2_avmm_intf.sv"
)


class CapcxlBarPathTest(unittest.TestCase):
    def test_qsf_selects_local_pio_backend(self):
        qsf = QSF.read_text()
        self.assertIn("rtl/cxl_pio/capcxl_cxl_pio_ed_top.sv", qsf)
        self.assertIn(
            "rtl/cxl_pio/generated/intel_pcie_bam_v2_avmm_intf.sv", qsf
        )
        self.assertNotRegex(
            qsf,
            r"set_global_assignment -name SYSTEMVERILOG_FILE "
            r"/root/.*/intel_pcie_bam_v2_avmm_intf\.sv",
        )
        self.assertNotRegex(
            qsf,
            r"set_global_assignment -name SYSTEMVERILOG_FILE "
            r"/root/.*/intel_cxl_pio_ed_top\.sv",
        )

    def test_pio_exports_bar_avmm_instead_of_empty_ram(self):
        pio = PIO_TOP.read_text()
        self.assertIn("module capcxl_cxl_pio_ed_top", pio)
        self.assertRegex(pio, r"output logic\s+\[63:0\]\s+bar_avmm_address")
        self.assertIn(".bam_address_o", pio)
        self.assertNotIn("pcie_ed_MEM0", pio)

    def test_private_bar_completions_belong_to_pf1(self):
        pio = PIO_TOP.read_text()
        self.assertRegex(
            pio,
            r"assign\s+pio_rx_pfnum\s*=\s*2'h1\s*;",
            "the Type-3 example exposes the private PIO aperture on PF1 BAR0",
        )
        self.assertNotRegex(pio, r"assign\s+pio_rx_pfnum\s*=\s*2'h0\s*;")

    def test_bam_accepts_full_configured_bar_aperture(self):
        bam = PATCHED_BAM.read_text()
        self.assertIn(
            "assign address_out_of_range = "
            "|avmm_address_reg[63:pf1_bar0_address_width_hwtcl];",
            bam,
        )
        self.assertNotIn(
            "|avmm_address_reg[pf1_bar0_address_width_hwtcl:15]", bam
        )

    def test_bridge_and_top_connect_bar_to_private_router(self):
        bridge = BRIDGE.read_text()
        top = TOP.read_text()
        self.assertIn("output logic [63:0] bar_avmm_address", bridge)
        self.assertIn("capcxl_cxl_pio_ed_top", bridge)
        self.assertIn(".bar_avmm_address", bridge)
        self.assertIn("capcxl_avmm_256to64 u_bar_width_adapter", top)
        self.assertRegex(top, r"capcxl_cafu_avmm_router\s*#\([\s\S]*?\)\s*u_bar_csr_router")
        self.assertRegex(top, r"`ifdef CAPCXL_CEU_ENABLE\s*\.PRIVATE_CSR_ENABLE\(1'b1\)")
        self.assertRegex(top, r"`elsif CAPCXL_TYPE3_MEMORY_ONLY\s*\.PRIVATE_CSR_ENABLE\(1'b0\)")
        self.assertRegex(top, r"`else\s*\.PRIVATE_CSR_ENABLE\(1'b1\)\s*`endif\s*\)\s*u_bar_csr_router")
        self.assertIn(".clk                    (ip2hdm_clk)", top)

    def test_adapter_behavior(self):
        verilator = shutil.which("verilator")
        self.assertIsNotNone(verilator, "verilator is required for this test")
        build_dir = pathlib.Path("/tmp/capcxl-avmm-256to64-test")
        env = os.environ.copy()
        env["CCACHE_DISABLE"] = "1"
        result = subprocess.run(
            [
                verilator,
                "--binary",
                "--timing",
                "-Wall",
                "-Wno-fatal",
                "--Mdir",
                str(build_dir),
                "--top-module",
                "tb_capcxl_avmm_256to64",
                str(ROOT / "rtl" / "tb" / "tb_capcxl_avmm_256to64.sv"),
                str(ADAPTER),
            ],
            cwd=ROOT,
            env=env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        sim = subprocess.run(
            [str(build_dir / "Vtb_capcxl_avmm_256to64")],
            cwd=ROOT,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        self.assertEqual(sim.returncode, 0, sim.stdout)
        self.assertIn("PASS: capcxl_avmm_256to64", sim.stdout)


if __name__ == "__main__":
    unittest.main()
