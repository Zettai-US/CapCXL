import copy
import unittest
from review_native_tx_snapshot import review


class SnapshotTest(unittest.TestCase):
    def setUp(self):
        nodes = [f"chip|u_native_tx_observer|hdr[{i}]" for i in range(512)]
        profile = {"nodes": nodes, "clock_domain": "hip", "constraint_period_ns": "2.222"}
        self.manifest = {"instances": [dict(profile, trigger_scope=f"native_tx_snapshot_segment{i}")
                                        for i in (0, 2)]}
        self.rows = [{"rtl_alias": n, "candidate_group": "native_tx_snapshot",
                      "clock_domains": "hip", "periods_ns": "2.222",
                      "qualification": "single_clock_candidate_only"} for n in nodes]

    def test_full_physical_bits(self):
        result = review(self.manifest, self.rows)
        self.assertTrue(result["passed"])
        self.assertFalse(result["wire_transmission_proven"])

    def test_missing_constant_header_bit_is_not_filled(self):
        self.rows.pop(127)
        self.assertFalse(review(self.manifest, self.rows)["passed"])

    def test_wrong_clock_fails(self):
        self.rows[0]["clock_domains"] = "cam"
        self.assertFalse(review(self.manifest, self.rows)["passed"])

    def test_duplicate_profiles_must_agree(self):
        manifest = copy.deepcopy(self.manifest)
        manifest["instances"][1]["nodes"].pop()
        self.assertFalse(review(manifest, self.rows)["passed"])
