import unittest

from decode_cfg_predicate import CAM, decode_rows

HEADER = "44008001000096030100000400000000"


def row(index, sop="0", header=HEADER):
    value = int.from_bytes(bytes.fromhex(header), "little")
    bits = {"dut" + CAM + f"hdr[{i}]": str((value >> i) & 1) for i in range(128)}
    bits.update({"dut" + CAM + "sop": sop, "dut" + CAM + "eop": sop,
                 "dut|gti1|rx_payload_len_err": "x", "dut|gti1|pp_qc_hdr[135]": "0",
                 "dut|gti1|tlp_length_cnt_q[0]": "1"})
    return str(index), bits


class PredicateDecodeTest(unittest.TestCase):
    def test_exact_header_and_masks(self):
        result = decode_rows([row(i, "1" if i == 4 else "0") for i in range(18)], HEADER)
        self.assertEqual(len(result["windows"]), 1)
        window = result["windows"][0]
        self.assertTrue(window["window_request_isolation_proven"])
        sample = window["samples"][4]
        self.assertEqual(sample["checks"]["rx_payload_len_err"], "x")
        self.assertIsNone(sample["checks"]["rcv_malf_data_phase"])
        self.assertEqual(sample["tlp_length_cnt_q"]["known_mask"], "001")
        self.assertFalse(sample["tlp_length_cnt_q"]["fully_known"])
        self.assertEqual(sample["cmb_rx_hdr_q"]["sampled_mask"], "0" * 32)
        self.assertFalse(result["error_predicate_proven"])

    def test_same_tag_different_offset_is_not_a_match(self):
        result = decode_rows([row(0, "1", HEADER.replace("01000004", "01000008"))], HEADER)
        self.assertEqual(result["status"], "no_matching_request")

    def test_unknown_header_is_not_a_match(self):
        sample, values = row(0, "1")
        values["dut" + CAM + "hdr[0]"] = "x"
        self.assertEqual(decode_rows([(sample, values)], HEADER)["windows"], [])

    def test_adjacent_request_is_flagged(self):
        rows = [row(i, "1" if i in {4, 6} else "0") for i in range(18)]
        result = decode_rows(rows, HEADER)
        self.assertEqual(len(result["windows"]), 2)
        self.assertFalse(result["windows"][0]["window_request_isolation_proven"])
        self.assertEqual(result["windows"][0]["other_sop_relative_samples"], [2])

    def test_unknown_sop_and_truncated_window(self):
        result = decode_rows([row(0, "x"), row(1, "1")], HEADER)
        window = result["windows"][0]
        self.assertEqual(window["unknown_sop_relative_samples"], [-1])
        self.assertFalse(window["window_request_isolation_proven"])
        self.assertTrue(window["pre_window_truncated"])
        self.assertTrue(window["post_window_truncated"])

    def test_unknown_expected_header_rejected(self):
        with self.assertRaises(ValueError):
            decode_rows([], "x" * 32)


if __name__ == "__main__":
    unittest.main()
