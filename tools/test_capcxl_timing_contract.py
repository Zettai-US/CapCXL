#!/usr/bin/env python3

import pathlib
import re
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
ACCESS_CONTROL = ROOT / "rtl" / "capcxl_access_control.sv"
RESET_SYNC = ROOT / "rtl" / "capcxl_reset_sync.sv"
TOP = ROOT / "rtl" / "capcxl_g5x8x2_top.sv"
QSF = ROOT / "ia780i_golden_top_bbrev1.qsf"
RESET_SDC = ROOT / "constraints" / "capcxl_reset_contract.sdc"
RX_CORE_FIFOS = (
    ROOT / "rtl" / "cxl_pio" / "generated" / "avst4to1_ss_rx_core_fifos.sv"
)


class CapcxlTimingContractTest(unittest.TestCase):
    def test_rx_credit_type_fifos_use_local_mlab_implementation(self):
        qsf = QSF.read_text()

        self.assertTrue(RX_CORE_FIFOS.is_file())
        rtl = RX_CORE_FIFOS.read_text()
        self.assertIn(
            "rtl/cxl_pio/generated/avst4to1_ss_rx_core_fifos.sv", qsf
        )
        self.assertNotIn(
            "source/rtl/cxl_type3_intf/src/ed_reused/avst4to1_rx/"
            "avst4to1_ss_rx_core_fifos.sv",
            qsf,
        )
        for stream in range(4):
            self.assertRegex(
                rtl,
                rf'\.RAM_TYPE\("MLAB"\)\s*\)\s*'
                rf's{stream}_crd_type_fifo\s*\(',
            )

    def test_sat_cfg_write_uses_banked_registered_field_enables(self):
        rtl = ACCESS_CONTROL.read_text()

        self.assertIn("cfg_local_address [CFG_READ_BANK_COUNT]", rtl)
        self.assertIn("cfg_writedata_q [CFG_READ_BANK_COUNT]", rtl)
        self.assertIn("cfg_local_write[bank]", rtl)
        for field in ("meta", "base", "size", "limit_base", "limit_size"):
            self.assertIn(f"cfg_{field}_we_q[ENTRY] <= selected", rtl)
            self.assertIn(f"if (cfg_{field}_we_q[i])", rtl)
        self.assertIn("sat_dcd_region_size", rtl)
        self.assertNotIn("sat_entry_t sat_table", rtl)

    def test_sat_lookup_has_registered_compare_and_reduction_stages(self):
        rtl = ACCESS_CONTROL.read_text()

        self.assertIn("match_q", rtl)
        self.assertIn("allow_q", rtl)
        self.assertIn("bank_hit_q", rtl)
        self.assertIn("result_valid_q", rtl)
        self.assertIn("SAT_BANK_COUNT", rtl)
        self.assertNotRegex(rtl, r"s1_perm_ok\s*<=\s*perm_ok")

    def test_board_sat_uses_single_cacheline_mc_contract(self):
        for channel in (0, 1):
            self.assertRegex(
                TOP.read_text(),
                r"capcxl_sat_interceptor\s*#\(\.MC_SINGLE_BEAT\(1'b1\),\s*"
                r"\.MEMORY_POLICY\(1'b1\),\s*"
                r"\.MC_READ_DEPTH\(`CAPCXL_MC_READ_DEPTH\),\s*"
                rf"\.SAT_LOOKUP_CACHE_ENTRIES\(`CAPCXL_SAT_LOOKUP_CACHE_ENTRIES\)\)\s*u_p{channel}_interceptor",
            )
        self.assertIn("`define CAPCXL_MC_READ_DEPTH 1", TOP.read_text())
        self.assertIn("`define CAPCXL_SAT_LOOKUP_CACHE_ENTRIES 0", TOP.read_text())

    def test_sat_payload_is_not_reset_but_valid_bits_fail_closed(self):
        rtl = ACCESS_CONTROL.read_text()

        self.assertNotIn("group_membership", rtl)
        for field in (
            "sat_host_id",
            "sat_group_id",
            "sat_dcd_region_base",
            "sat_dcd_region_size",
            "sat_dcd_region_limit",
            "sat_permissions",
        ):
            self.assertNotRegex(rtl, rf"{field}\[i\]\s*<=\s*'0")
        self.assertRegex(rtl, r"if \(!cfg_valid_reset_n\[bank\]\) begin\s*"
                         r"for \(int slot = 0; slot < CFG_READ_BANK_SIZE; slot\+\+\)\s*"
                         r"sat_valid\[bank\*CFG_READ_BANK_SIZE\+slot\]\s*<=\s*1'b0")

    def test_custom_logic_uses_synchronously_released_reset(self):
        self.assertTrue(RESET_SYNC.is_file())
        reset_rtl = RESET_SYNC.read_text()
        top = TOP.read_text()
        qsf = QSF.read_text()

        self.assertIn('(* ASYNC_REG = "TRUE"', reset_rtl)
        self.assertIn("u_capcxl_reset_sync (", top)
        self.assertIn(".async_reset_n         (ip2hdm_reset_n)", top)
        self.assertNotRegex(top, r"\.(?:rst_n|ipresetn)\s*\(ip2hdm_reset_n\)")
        self.assertIn("rtl/capcxl_reset_sync.sv", qsf)

    def test_only_intentional_async_clear_endpoints_are_cut(self):
        self.assertTrue(RESET_SDC.is_file())
        sdc = RESET_SDC.read_text()
        qsf = QSF.read_text()

        self.assertIn("inst_cdc_reqfifo", sdc)
        self.assertIn("u_capcxl_reset_sync", sdc)
        self.assertNotRegex(sdc, r"set_false_path\s+-from")
        self.assertRegex(sdc, r"set_false_path\s+-to\s+\$capcxl_reset_sync_aclr_pins")
        self.assertRegex(sdc, r"set_false_path\s+-to\s+\$capcxl_reqfifo_aclr_pins")
        self.assertIn("*inst_rspfifo_bchan*dcfifo_component*|wraclr|*|clrn", sdc)
        self.assertIn("*inst_rspfifo_rchan*dcfifo_component*|wraclr|*|clrn", sdc)
        self.assertNotRegex(sdc, r"set_false_path\s+-from\s+\[get_clocks")
        self.assertNotRegex(sdc, r"set_clock_groups")
        self.assertIn("constraints/capcxl_reset_contract.sdc", qsf)

    def test_response_fifo_reset_exception_requires_internal_synchronizers(self):
        base = ROOT / "rtl/mc_top/sip_quartus_ips/rspfifo_IP"
        for width, suffix in ((16, "xxldnmi"), (580, "7hz7moa")):
            name = f"rspfifo_{width}b_256w"
            rtl = (base / name / "fifo_1940/synth" /
                   f"{name}_fifo_1940_{suffix}.v").read_text()
            self.assertRegex(rtl, r'dcfifo_component\.write_aclr_synch\s*=\s*"ON"')
            self.assertRegex(rtl, r'dcfifo_component\.read_aclr_synch\s*=\s*"ON"')

    def test_emif_channel1_reset_anchor_is_local_and_recovery_remains_timed(self):
        qsf = QSF.read_text()
        sdc = RESET_SDC.read_text()

        self.assertRegex(
            qsf,
            r"set_location_assignment FF_X259_Y5_N4 -to "
            r"\"u_capcxl\|u_emif\|GEN_CHAN_COUNT_EMIF_IA780I\[1\]"
            r".*reset_sync_pri_sdc_anchor\"",
        )
        self.assertRegex(
            qsf,
            r"GLOBAL_SIGNAL OFF -to "
            r"\"u_capcxl\|u_emif\|GEN_CHAN_COUNT_EMIF_IA780I\[1\]"
            r".*reset_sync_pri_sdc_anchor\"",
        )
        self.assertNotRegex(
            qsf,
            r"DUPLICATE_REGISTER.*GEN_CHAN_COUNT_EMIF_IA780I\[1\]"
            r".*reset_sync_pri_sdc_anchor",
        )
        self.assertNotIn("reset_sync_pri_sdc_anchor", sdc)


if __name__ == "__main__":
    unittest.main()
