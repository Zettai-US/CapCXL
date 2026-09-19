import csv
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from make_standard_cfg_stp import generate


class StandardTopologyTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.inventory = self.root / "inventory.tsv"
        fields = ["rtl_alias", "clock_domains", "periods_ns", "qualification"]
        with self.inventory.open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields, delimiter="\t")
            writer.writeheader()
            for suffix, domain, period in (
                ("csb_ep_inst|csbendpoint|sbebase|sbcport|sbcingress|pcmsgip", "fast", "2.222"),
                ("cii_inst|cii_req_int", "slow", "4.000"),
                ("avmm_inst|pld_avmm_req_valid", "slow", "4.000"),
            ):
                writer.writerow({"rtl_alias": f"chip|p0_csb2wire_inst|{suffix}",
                    "clock_domains": domain, "periods_ns": period,
                    "qualification": "single_clock_candidate_only"})
            writer.writerow({"rtl_alias": "chip|csb2wire_adapter_inst|valid",
                "clock_domains": "sbr", "periods_ns": "8.000",
                "qualification": "single_clock_candidate_only"})
        self.clocks = self.root / "clocks.tsv"
        self.clocks.write_text("node\tclock_domain\tperiod_ns\nchip|fast_clk\tfast\t2.222\nchip|slow_clk\tslow\t4.000\n")
        self.template = self.root / "template.stp"
        self.template.write_text('<root><display_tree/><instance name="old"><node_ip_info instance_id="0"/>'
            '<signal_set><clock name="chip|sbr_clk"/><config/>'
            '<signal_vec><data_input_vec><wire name="u_capcxl|trace_cfg_detail_pf0[484]"/></data_input_vec>'
            '<trigger_input_vec><wire name="u_capcxl|trace_cfg_detail_pf0[482]"/></trigger_input_vec>'
            '<storage_qualifier_input_vec/></signal_vec><presentation/>'
            '<trigger><events><level type="basic"/></events><storage_qualifier_events>'
            '<storage_qualifier_level type="advanced">old</storage_qualifier_level>'
            '</storage_qualifier_events></trigger></signal_set></instance></root>')
        self.output = self.root / "standard.stp"

    def test_basic_independent_read_topology(self):
        manifest = generate(self.inventory, self.template, self.clocks, self.output)
        self.assertIsNone(manifest["cross_trigger_master"])
        self.assertEqual(len(manifest["instances"]), 4)
        self.assertFalse(manifest["wire_completion_proven"])
        self.assertFalse(manifest["hardware_positive_control_passed"])
        root = ET.parse(self.output).getroot()
        for instance in root.findall("instance"):
            signal_set = instance.find("signal_set")
            self.assertEqual(signal_set.find("config").get("trigger_in_enable"), "no")
            wires = signal_set.findall("signal_vec/trigger_input_vec/wire")
            self.assertEqual(len(wires), 1)
            self.assertIn(wires[0].get("name"), signal_set.find("trigger/events/level").text)
            self.assertEqual(signal_set.find("trigger/events/level").get("type"), "basic")
            self.assertEqual(len(signal_set.findall("signal_vec/storage_qualifier_input_vec/wire")), 0)
            self.assertEqual(signal_set.find("trigger/storage_qualifier_events/storage_qualifier_level").get("type"), "basic")
        self.assertEqual(root.findall("instance")[-1].find("signal_set/signal_vec/trigger_input_vec/wire").get("name"),
            "u_capcxl|trace_cfg_detail_pf0[484]")
        json.dumps(manifest)
        with self.assertRaises(ValueError):
            generate(self.inventory, self.template, self.clocks, self.output)

    def test_reject_missing_native_clock(self):
        self.clocks.write_text("node\tclock_domain\tperiod_ns\n")
        with self.assertRaises(ValueError):
            generate(self.inventory, self.template, self.clocks, self.output)
        self.assertFalse(self.output.exists())

    def internal_fixture(self):
        inventory = self.root / "internal.tsv"
        clocks = self.root / "internal-clocks.tsv"
        fields = ["rtl_alias", "clock_domains", "periods_ns", "qualification"]
        with inventory.open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields, delimiter="\t")
            writer.writeheader()
            for suffix, domain, period in (
                ("pdecode1|p_slcfgrd1", "cam", "6.666"),
                ("pdecode1|p_slcfgrd2", "cam", "6.666"),
                ("core_tx_st_hvalid_s0_ii_f", "fast", "2.222"),
                ("core_tx_st_hvalid_s2_ii_f", "fast", "2.222"),
                ("cmb2avst_slave|cmd_write", "sbr", "8.000"),
            ):
                writer.writerow({"rtl_alias": f"chip|cmb_cores[0].core|{suffix}",
                    "clock_domains": domain, "periods_ns": period,
                    "qualification": "single_clock_candidate_only"})
        clocks.write_text("node\tclock_domain\tconstraint_period_ns\n"
                          "chip|cam_clk\tcam\t6.666\nchip|fast_clk\tfast\t2.222\n")
        return inventory, clocks

    def test_internal_read_topology_preserves_generation_indices(self):
        inventory, clocks = self.internal_fixture()
        manifest = generate(self.inventory, self.template, self.clocks, self.output,
                            inventory, clocks)
        self.assertEqual(manifest["profile"], "internal_cfg_read_control")
        self.assertEqual(len(manifest["instances"]), 4)
        self.assertFalse(manifest["hardware_positive_control_passed"])
        profiles = manifest["instances"]
        self.assertEqual([p["constraint_period_ns"] for p in profiles],
                         ["6.666", "2.222", "2.222", "8.0"])
        self.assertTrue(profiles[0]["trigger_node"].endswith("|p_slcfgrd1"))
        self.assertTrue(profiles[1]["trigger_node"].endswith("|core_tx_st_hvalid_s0_ii_f"))
        self.assertTrue(profiles[2]["trigger_node"].endswith("|core_tx_st_hvalid_s2_ii_f"))
        self.assertIn("cmb_cores[0].core", profiles[0]["trigger_node"])
        self.assertTrue(any(n.endswith("cmd_write") for n in profiles[3]["nodes"]))
        for instance in ET.parse(self.output).getroot().findall("instance"):
            node = instance.find("signal_set/signal_vec/trigger_input_vec/wire").get("name")
            self.assertIn(node, instance.find("signal_set/trigger/events/level").text)

    def test_internal_requires_clock_evidence(self):
        inventory, _ = self.internal_fixture()
        with self.assertRaisesRegex(ValueError, "independent clock alias"):
            generate(self.inventory, self.template, self.clocks, self.output, inventory)
        self.assertFalse(self.output.exists())

    def test_internal_rejects_ambiguous_clock_alias(self):
        inventory, clocks = self.internal_fixture()
        clocks.write_text(clocks.read_text() + "chip|other_cam_clk\tcam\t6.666\n")
        with self.assertRaisesRegex(ValueError, "ambiguous internal trigger/clock"):
            generate(self.inventory, self.template, self.clocks, self.output, inventory, clocks)
        self.assertFalse(self.output.exists())

    def test_internal_rejects_wrong_sbr_domain(self):
        inventory, clocks = self.internal_fixture()
        inventory.write_text(inventory.read_text().replace("\tsbr\t8.000", "\tother_sbr\t8.000"))
        with self.assertRaisesRegex(ValueError, "qualified read clock"):
            generate(self.inventory, self.template, self.clocks, self.output, inventory, clocks)
        self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main()
