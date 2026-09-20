import unittest
from unittest.mock import patch

from decode_cfg_receive import decode, masked_vector, scalar


class ReceiveDecodeTest(unittest.TestCase):
    def test_sparse_vendor_fields_keep_missing_bits_unknown(self):
        values = {"dut|err_hdr[32]": "1", "dut|err_hdr[33]": "X"}
        result = masked_vector(values, "|err_hdr", 160)
        self.assertEqual(int(result["masked_value"], 16), 1 << 32)
        self.assertEqual(int(result["known_mask"], 16), 1 << 32)
        self.assertEqual(int(result["sampled_mask"], 16), 3 << 32)
        self.assertFalse(result["fully_known"])

    def test_out_of_range_and_ambiguous_vectors_rejected(self):
        with self.assertRaises(ValueError):
            masked_vector({"dut|header[128]": "1"}, "|header", 128)
        with self.assertRaises(ValueError):
            masked_vector({"a|header[0]": "1", "b|header[0]": "1"}, "|header", 128)

    def test_ambiguous_scalar_rejected(self):
        with self.assertRaises(ValueError):
            scalar({"a|valid": "1", "b|valid": "0"}, "|valid")
        self.assertIsNone(scalar({}, "|valid"))

    def test_unknown_valid_is_not_a_transaction(self):
        row = {"dut|error_intf_arbiter_inst|err_valid": "X",
               "dut|pdecode1|p_slcfgwr1": "X"}
        with patch("decode_cfg_receive.read_samples", return_value=iter([("0", row)])):
            out = decode("test")
        self.assertEqual(out["error_events"], [])
        self.assertEqual(out["decode_events"], [])

    def test_queue_followup_is_not_claimed_as_valid(self):
        rows = [(str(i), {"dut|gtihq1|load_prefetch0": "1" if i == 0 else "0"}) for i in range(4)]
        with patch("decode_cfg_receive.read_samples", return_value=iter(rows)):
            events = decode("test")["queue_observations"]
        self.assertEqual(len(events), 3)
        self.assertIn("validity unspecified", events[1]["observation"])
        self.assertFalse(events[0]["raw_header"]["fully_known"])

    def test_payload_only_fifo_event_is_retained(self):
        prefix = "dut|rx_hdr_data_fifos_inst|pld_if_i_ff.rx_st_"
        row = {prefix + "hvalid_s0_o": "0", prefix + "dvalid_s0_o": "1"}
        with patch("decode_cfg_receive.read_samples", return_value=iter([("0", row)])):
            events = decode("test")["hip_fifo_events"]
        self.assertEqual(len(events), 1)
        self.assertEqual(events[0]["hvalid"], "0")
        self.assertFalse(events[0]["data"]["fully_known"])


if __name__ == "__main__":
    unittest.main()
