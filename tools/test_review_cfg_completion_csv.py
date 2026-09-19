import tempfile
from pathlib import Path
import unittest
from review_cfg_completion_csv import review


class ReviewTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.file = Path(self.temp.name) / "capture.csv"
        self.profile = {"name": "cfg_path_1", "clock_domain": "cam", "constraint_period_ns": "6.666", "nodes": ["write", "ready"]}

    def tearDown(self):
        self.temp.cleanup()

    def test_unknowns_and_changes_are_preserved(self):
        self.file.write_text("metadata\nSample,write,ready\n-1,0,1\n0,1,x\n1,1,x\n2,1,1\n")
        result = review(self.file, self.profile, "Sample")
        self.assertEqual(result["samples"], 4)
        self.assertEqual(result["unknown_scalar_values"], 2)
        self.assertEqual(len(result["changes"]), 3)
        self.assertIsNone(result["changes"][1]["changed_taps"]["ready"])
        self.assertFalse(result["wire_completion_proven"])

    def test_missing_tap_fails(self):
        self.file.write_text("Sample,write\n0,1\n")
        with self.assertRaisesRegex(ValueError, "Incomplete export"):
            review(self.file, self.profile, "Sample")

    def test_empty_capture_fails(self):
        self.file.write_text("Sample,write,ready\n")
        with self.assertRaisesRegex(ValueError, "Empty capture"):
            review(self.file, self.profile, "Sample")

    def test_unsupported_encoding_fails(self):
        self.file.write_text("Sample,write,ready\n0,0xff,1\n")
        with self.assertRaisesRegex(ValueError, "Unsupported scalar"):
            review(self.file, self.profile, "Sample")

    def test_required_high_nodes_pass_when_observed(self):
        self.file.write_text("Sample,write,ready\n0,0,0\n1,1,0\n2,0,1\n")
        result = review(
            self.file, self.profile, "Sample", required_high_nodes=("write", "ready")
        )
        self.assertEqual(result["samples"], 3)

    def test_static_export_fails_required_high_gate(self):
        self.file.write_text("Sample,write,ready\n0,0,0\n1,0,0\n")
        with self.assertRaisesRegex(ValueError, "never went high"):
            review(
                self.file,
                self.profile,
                "Sample",
                required_high_nodes=("write", "ready"),
            )

    def test_required_high_node_must_be_in_profile(self):
        self.file.write_text("Sample,write,ready\n0,1,1\n")
        with self.assertRaisesRegex(ValueError, "absent from the profile"):
            review(self.file, self.profile, "Sample", required_high_nodes=("missing",))


if __name__ == "__main__":
    unittest.main()
