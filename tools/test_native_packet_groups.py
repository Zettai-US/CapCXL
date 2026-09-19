import unittest
from make_standard_cfg_stp import native_packet_groups


class PacketGroupsTest(unittest.TestCase):
    def setUp(self):
        self.groups = [("cam", "cam_clk", 6.666, [], "", ""),
                       ("hip", "hip_clk", 2.222, [], "", ""),
                       ("hip", "hip_clk", 2.222, [], "", ""),
                       ("sbr", "sbr_clk", 8.0, ["read"], "read", "external_read_offer")]
        self.rows = []
        def add(name, group, domain, period):
            self.rows.append({"rtl_alias": name, "candidate_group": group,
                              "clock_domains": domain, "periods_ns": str(period),
                              "qualification": "single_clock_candidate_only"})
        for name, width in (("p_tag1", 10), ("p_reqid1", 16)):
            for bit in range(width):
                add(f"chip|pdecode1|{name}[{bit}]", "cfg_decode_candidate", "cam", 6.666)
        for name in ("p_slcfgrd1", "p_slcfgwr1"):
            add("chip|pdecode1|" + name, "cfg_decode_candidate", "cam", 6.666)
        for segment in range(4):
            root = f"chip|rtile_cxl_ip|u_rtile_mdx1|u_rnr_cxl_ehp_wrapper|rx_st{segment}_"
            for name, width in (("hdr", 128), ("data", 256)):
                for bit in range(width):
                    add(f"{root}{name}[{bit}]", "native_rx_candidate", "hip", 2.222)
            add(root + "hvalid", "native_rx_candidate", "hip", 2.222)

    def test_full_request_and_tx_groups(self):
        groups = native_packet_groups(self.rows, self.groups)
        self.assertEqual(len(groups), 9)
        self.assertEqual(len(groups[2][3]), 1852)
        self.assertEqual(groups[2][3], groups[3][3])
        self.assertTrue(groups[2][4].endswith("control[0]"))
        self.assertTrue(groups[3][4].endswith("control[2]"))
        self.assertIn("chip|rtile_cxl_ip|u_native_tx_observer|hdr[511]", groups[2][3])
        self.assertTrue(all("chip|rtile_cxl_ip|u_native_tx_observer|cycles[63]" in g[3]
                            for g in groups[4:8]))

    def test_missing_tag_bit_fails(self):
        self.rows = [r for r in self.rows if not r["rtl_alias"].endswith("p_tag1[9]")]
        with self.assertRaisesRegex(ValueError, "incomplete request field"):
            native_packet_groups(self.rows, self.groups)

    def test_missing_rx_bit_fails(self):
        self.rows = [r for r in self.rows if not r["rtl_alias"].endswith("rx_st3_hdr[127]")]
        with self.assertRaisesRegex(ValueError, "incomplete native RX"):
            native_packet_groups(self.rows, self.groups)

    def test_wrong_clock_fails(self):
        self.rows[-1]["clock_domains"] = "cam"
        with self.assertRaisesRegex(ValueError, "clock mismatch"):
            native_packet_groups(self.rows, self.groups)
