import tempfile
import unittest
from pathlib import Path
from review_cfg_timing import review


class TimingTests(unittest.TestCase):
    def run_review(self, text):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "summary"
            source.write_text(text)
            return review(source, {"instances": [{"clock_domain": "hip"}]})

    def complete(self, slack="0.001"):
        return "\n\n".join(f"Type : {check} 'hip'\nSlack : {slack}\nTNS : 0\nCorner: Slow 100C"
            for check in ("Setup", "Hold", "Recovery", "Removal"))

    def test_complete(self):
        self.assertTrue(self.run_review(self.complete())["reported_slack_gate_passed"])

    def test_negative(self):
        result = self.run_review(self.complete("-0.001"))
        self.assertFalse(result["reported_slack_gate_passed"])
        self.assertEqual(len(result["violations"]), 4)

    def test_other_constraint_violation(self):
        text = self.complete() + "\n\nType: Slow Max Skew 'set_max_skew'\nSlack: -0.1"
        self.assertFalse(self.run_review(text)["reported_slack_gate_passed"])

    def test_incomplete(self):
        with self.assertRaises(ValueError):
            self.run_review(self.complete() + "\nType: Setup 'cam'")

    def test_missing(self):
        result = self.run_review("Type: Setup 'other'\nSlack: 1")
        self.assertEqual(len(result["missing_native_checks"]), 4)

    def test_nonfinite(self):
        with self.assertRaises(ValueError):
            self.run_review(self.complete("NaN"))

    def test_negative_tns(self):
        self.assertFalse(self.run_review(self.complete().replace("TNS : 0", "TNS : -1"))["reported_slack_gate_passed"])

    def test_invalid_clock(self):
        result = self.run_review(self.complete() + "\nType: Max Skew 'x'\nSlack: Invalid clock")
        self.assertFalse(result["reported_slack_gate_passed"])
        self.assertEqual(len(result["invalid_clock_records"]), 1)


if __name__ == "__main__":
    unittest.main()
