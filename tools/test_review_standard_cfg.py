import csv
import json
from pathlib import Path
import tempfile
import unittest

from review_standard_cfg import review


class StandardCoverageTest(unittest.TestCase):
    def test_named_inputs_do_not_establish_transaction_capture(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            inventory = root / "inventory.tsv"
            with inventory.open("w", newline="") as stream:
                writer = csv.DictWriter(stream, fieldnames=["physical_register", "rtl_alias",
                    "clock_domains", "periods_ns", "qualification"], delimiter="\t")
                writer.writeheader()
                writer.writerow({"physical_register": "top|p0_csb2wire_inst|msg_valid~DUPLICATE",
                    "rtl_alias": "top|p0_csb2wire_inst|msg_valid", "clock_domains": "clk",
                    "periods_ns": "4.0", "qualification": "single_clock_candidate_only"})
            stp = root / "capture.stp"
            stp.write_text('<root><instance><signal_set><signal_vec><data_input_vec>'
                '<wire name="top|p0_csb2wire_inst|msg_valid"/>'
                '<wire name="u_capcxl|trace_cfg_detail_pf0[484]"/>'
                '</data_input_vec><trigger_input_vec>'
                '<wire name="u_capcxl|trace_cfg_detail_pf0[482]"/>'
                '</trigger_input_vec></signal_vec></signal_set></instance></root>')
            result = review(inventory, stp)
            scope = result["scopes"]["p0_csb2wire_inst"]
            self.assertEqual(scope["existing_named_data_alias_count"], 1)
            self.assertEqual(scope["existing_named_trigger_alias_count"], 0)
            self.assertTrue(result["external_read_trigger_coverage"]["484"]["data_input_named"])
            self.assertFalse(result["external_read_trigger_coverage"]["484"]["trigger_input_named"])
            self.assertFalse(result["hardware_positive_control_passed"])
            self.assertFalse(result["wire_completion_proven"])
            self.assertEqual(result["scopes"]["p1_csb2wire_inst"]["physical_register_count"], 0)
            json.dumps(result)


if __name__ == "__main__":
    unittest.main()
