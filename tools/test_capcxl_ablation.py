"""Guard the ablation generator and independent metric validation."""

from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import ablate_capcxl_core as ablation
from check_capcxl_ablation_results import check_rate
from check_capcxl_core_correctness import applicable_cases


class AblationTests(unittest.TestCase):
    def test_fairness_profiles_use_the_board_contract(self):
        self.assertIn("admission_fairness", applicable_cases(True))
        self.assertNotIn("admission_fairness", applicable_cases(False))
        self.assertNotIn("response_ownership", applicable_cases(True))
        self.assertIn("random_policy", applicable_cases(True))
        self.assertIn("quiesced_revocation", applicable_cases(False))
        self.assertNotIn("latency_trace", applicable_cases(False, latency_trace=False))

    def test_every_mutation_changes_only_build_copy(self):
        sources = {source for mutations, _ in ablation.VARIANTS.values()
                   for source, _, _, _ in mutations}
        before = {s: (ablation.ROOT / s).read_bytes() for s in sources}
        with tempfile.TemporaryDirectory() as temp:
            for name, (mutations, _) in ablation.VARIANTS.items():
                directory = Path(temp) / name
                directory.mkdir()
                copies = ablation.materialize(name, directory)
                self.assertEqual(bool(copies), bool(mutations))
                for source, copy in copies.items():
                    self.assertNotEqual(copy.read_bytes(), before[source])
                    self.assertIn(directory, copy.parents)
        self.assertEqual(before, {s: (ablation.ROOT / s).read_bytes() for s in sources})

    def test_source_drift_is_not_silently_ignored(self):
        with tempfile.TemporaryDirectory() as temp:
            with patch.dict(ablation.VARIANTS, {
                "bad": ([(ablation.SAT, "nonexistent source fragment", "1'b1", 1)], "witness")
            }):
                with self.assertRaisesRegex(ValueError, "expected 1 matches, found 0"):
                    ablation.materialize("bad", Path(temp))

    def test_rate_uses_simulated_duration(self):
        check_rate({"duration_ns": 32, "gb_s": 2.0}, 64, "gb_s")
        with self.assertRaises(ValueError):
            check_rate({"duration_ns": 32, "gb_s": 4.0}, 64, "gb_s")
        with self.assertRaises(ValueError):
            check_rate({"duration_ns": 0, "gb_s": 2.0}, 64, "gb_s")

    def test_zero_exit_without_pass_is_not_success(self):
        with tempfile.TemporaryDirectory() as temp:
            with patch.object(ablation, "execute", return_value=(0, "Fatal: unrelated setup failure", 0)):
                result = ablation.run_case(Path("unused"), Path(temp), "read_boundary", False)
                self.assertFalse(result["passed"])
                self.assertFalse(result["failure_detected"])
            with patch.object(ablation, "execute", return_value=(0, "AUDIT_FAIL: read_boundary leaked data", 0)):
                result = ablation.run_case(Path("unused"), Path(temp), "read_boundary", False)
                self.assertFalse(result["passed"])
                self.assertTrue(result["failure_detected"])


if __name__ == "__main__":
    unittest.main()
