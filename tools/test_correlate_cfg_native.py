import copy
import unittest
from correlate_cfg_native import correlate
from decode_cfg_native import decode_header


class CorrelationTest(unittest.TestCase):
    def setUp(self):
        self.rx = decode_header(int("0400800100005a0f0100000000000000", 16))
        self.rx.update(direction="rx", cycle=1000, segment=0, sample="2048")
        self.tx = decode_header(int("4a0000010000000400005a0000000000", 16))
        self.tx.update(direction="tx", cycle=1200, segment=0, sample="2048",
                       ready=1, sop=1, eop=1, dvalid=1)

    def check(self, events):
        return correlate([{"events": events}], "CfgRd0", "01:00.0", 0)

    def test_matched_native_read_is_not_wire_proof(self):
        out = self.check([self.rx, self.tx])
        self.assertTrue(out["native_success_completion_observed"])
        self.assertFalse(out["host_receipt_proven"])
        self.assertFalse(out["physical_wire_proven"])
        self.assertEqual(out["matching_tx"][0]["observed_hip_cycle_delta"], 200)

    def test_wrong_tag_backpressure_bad_status_and_earlier_completion(self):
        for field, value in (("tag", 0), ("requester", 1), ("ready", 0), ("status", 1),
                             ("cycle", 999), ("dvalid", 0), ("sop", 0), ("eop", 0)):
            tx = copy.deepcopy(self.tx)
            tx[field] = value
            self.assertFalse(self.check([self.rx, tx])["native_success_completion_observed"])

    def test_unrelated_old_write_is_rejected(self):
        rx = decode_header(int("4400800100003c0f0101001000000000", 16))
        rx.update(direction="rx", cycle=1000, segment=0, sample="2048")
        out = correlate([{"events": [rx]}], "CfgWr0", "01:00.0", 0x104)
        self.assertFalse(out["unique_request"])

    def test_write_requires_no_data_completion(self):
        rx = decode_header(int("4400000100005a030100000400000000", 16))
        rx.update(direction="rx", cycle=1000, segment=0, sample="2048")
        tx = decode_header(int("0a0000000100000400005a0000000000", 16))
        tx.update(direction="tx", cycle=1200, segment=0, sample="2048", ready=1, sop=1, eop=1, dvalid=0)
        captures = [{"events": [rx, tx], "directions_observable": ["rx", "tx"],
                     "cycle_min": 500, "cycle_max": 1500}]
        out = correlate(captures, "CfgWr0", "01:00.0", 4)
        self.assertTrue(out["native_success_completion_observed"])
        self.assertTrue(out["tx_window_covers_request"])
        for invalid in (1, None):
            tx["dvalid"] = invalid
            self.assertFalse(correlate(captures, "CfgWr0", "01:00.0", 4)["native_success_completion_observed"])
        captures[0]["events"][1] = self.tx
        self.assertFalse(correlate(captures, "CfgWr0", "01:00.0", 4)["native_success_completion_observed"])

    def test_earlier_tx_window_does_not_cover_request(self):
        captures = [{"events": [self.rx], "directions_observable": ["rx"],
                     "cycle_min": 500, "cycle_max": 2000},
                    {"events": [], "directions_observable": ["tx"],
                     "cycle_min": 10, "cycle_max": 900}]
        out = correlate(captures, "CfgRd0", "01:00.0", 0)
        self.assertTrue(out["unique_request"])
        self.assertFalse(out["tx_window_covers_request"])
        self.assertFalse(out["native_success_completion_observed"])

    def test_duplicate_collectors_and_ambiguous_repeated_requests(self):
        self.assertTrue(self.check([self.rx, self.rx, self.tx, self.tx])["native_success_completion_observed"])
        rx2 = copy.deepcopy(self.rx)
        rx2["cycle"] += 1
        self.assertFalse(self.check([self.rx, rx2, self.tx])["unique_request"])
        tx2 = copy.deepcopy(self.tx)
        tx2["cycle"] += 1
        self.assertFalse(self.check([self.rx, self.tx, tx2])["native_success_completion_observed"])


if __name__ == "__main__":
    unittest.main()
