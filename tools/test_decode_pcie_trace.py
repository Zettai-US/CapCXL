import unittest
from decode_pcie_trace import decode, decode_record, decode_application_header


class TraceDecodeTest(unittest.TestCase):
    def fixture(self):
        words = [0]*64
        words[0] = 42
        words[4] = 0xf | (1 << 24)
        words[5] = 0xf
        words[18] = 0x12345678
        metadata = {0x10000: 0x43545243, 0x10001: 2, 0x10002: 64,
                    0x10003: 256, 0x10004: 1, 0x10005: 0, 0x10006: 1,
                    0x10019: 8}
        return "\n".join([f"M {k:08x} {v:08x}" for k, v in metadata.items()] +
                         ["R 255 " + " ".join(f"{w:08x}" for w in words)])

    def test_all_lanes_and_wrap(self):
        result = decode(self.fixture())
        self.assertEqual(len(result["records"][0]["rx"]), 4)
        self.assertTrue(all(lane["ready_high_at_offer"] for lane in result["records"][0]["tx"]))
        self.assertTrue(result["records"][0]["rx"][3]["header_native_hex"].endswith("12345678"))

    def test_reject_live_dump(self):
        with self.assertRaisesRegex(ValueError, "live dump"):
            decode(self.fixture().replace("M 00010004 00000001", "M 00010004 00000000"))

    def test_v2_requires_coherent_avmm_snapshot(self):
        with self.assertRaisesRegex(ValueError, "snapshot is not coherent"):
            decode(self.fixture().replace("M 00010019 00000008", "M 00010019 00000000"))

    def test_legacy_v1_remains_decodable(self):
        result = decode(self.fixture().replace("M 00010001 00000002", "M 00010001 00000001")
                        .replace("M 00010019 00000008\n", ""))
        self.assertEqual(result["layout_version"], 1)
        self.assertTrue(result["config_avmm_snapshot"]["coherent"])

    def test_pf1_accepted_config_read_without_response(self):
        stats = {0x10015: 0x80000000 | (15 << 22) | 0x200e00,
                 0x10016: 1, 0x10017: 0, 0x10018: 0}
        text = self.fixture() + "\n" + "\n".join(f"M {k:08x} {v:08x}" for k, v in stats.items())
        pf1 = decode(text)["config_avmm"]["pf1"]
        self.assertEqual(pf1["accepted_reads_mod2_32"], 1)
        self.assertEqual(pf1["read_response_beats_mod2_32"], 0)
        self.assertEqual(pf1["last_read"]["address"], "200e00")
        self.assertTrue(pf1["last_read"]["seen"])
        self.assertFalse(pf1["last_write"]["seen"])

    def test_reject_truncation(self):
        with self.assertRaises(ValueError):
            decode_record(0, [0]*63)

    def test_native_rx_hard_trigger_is_named(self):
        words = [0]*64
        words[2] = 1 << 15
        self.assertEqual(decode_record(0, words)["triggers"], ["native_rx_header"])

    def test_reject_slot_mismatch(self):
        with self.assertRaisesRegex(ValueError, "chronological order"):
            decode(self.fixture().replace("R 255 ", "R 0 "))

    def test_reject_count_mismatch(self):
        with self.assertRaisesRegex(ValueError, "count"):
            decode(self.fixture().replace("M 00010006 00000001", "M 00010006 00000002"))

    def test_unobservable_perst_and_bridge_stage(self):
        words = [0]*64
        words[3] = 0xff
        words[53] = 0x3e
        words[54] = (7 << 16) | (1 << 5) | (1 << 29)
        words[63] = (11 << 16) | 9
        record = decode_record(0, words)
        self.assertNotIn("perst_n", record["reset_levels_high"])
        self.assertNotIn("perst_n", record["reset_levels_observable"])
        self.assertEqual(record["bridge"]["completion_header_credits"], 7)
        self.assertTrue(record["bridge"]["ur_and_pio_simultaneous"])
        self.assertEqual(record["bridge"]["merged_rx_count_mod65536"], 9)

    def test_config_target_register_and_ten_bit_tag(self):
        req = decode_application_header([0x04880001, 0x0010ab0f, 0x01010284, 0])
        self.assertEqual(req["type"], "CfgRd0")
        self.assertEqual(req["tag"], 0x3ab)
        self.assertEqual(req["register_offset"], "284")
        self.assertEqual((req["target_bus"], req["target_device"], req["target_function"]), (1, 0, 1))
        cpl = decode_application_header([0x0a880000, 0x01012004, 0x0010ab00, 0])
        self.assertEqual(cpl["tag"], req["tag"])
        self.assertEqual(cpl["completion_status"], 1)

    def test_tx_completion_uses_explicit_bridge_dword_reversal(self):
        words = [0]*64
        words[5] = 1
        words[22:26] = [0, 0x0010ab00, 0x01012004, 0x0a880000]
        tx = decode_record(0, words)["tx"][0]
        self.assertFalse(tx["ready_high_at_offer"])
        self.assertNotIn("accepted", tx)
        self.assertEqual(tx["application_completion"]["requester_id"], "0010")
        self.assertEqual(tx["application_completion"]["tag"], 0x3ab)
        self.assertEqual(tx["application_completion"]["completion_status"], 1)


if __name__ == "__main__":
    unittest.main()
