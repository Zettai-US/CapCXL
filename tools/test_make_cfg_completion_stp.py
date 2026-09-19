import csv
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET
from make_cfg_completion_stp import generate, REQUIRED


class GeneratorTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.template = self.root / "template.stp"
        # Structural fixture only; real compilation uses the installed template.
        self.template.write_text('''<session><display_tree/><instance name="model">
          <node_ip_info/><signal_set><clock/><config/><signal_vec>
          <trigger_input_vec/><data_input_vec/><storage_qualifier_input_vec/>
          </signal_vec><trigger><events><level><power_up/></level></events></trigger>
          </signal_set></instance></session>''')
        self.inventory = self.root / "nodes.tsv"
        self.rows = []
        for index, stage in enumerate(sorted(REQUIRED)):
            node = "top|pdecode1|p_slcfgwr1" if stage == "request_decode" else f"top|{stage}|value[{index}]"
            if stage == "rx_parser":
                node = "top|rx_parser|rx_st_hvalid_o"
            domain = "cam" if stage in ("request_decode", "cfg_write", "cfg_register_access", "cfg_response", "completion_arbiter", "completion_build", "completion_queue") else "hip"
            self.rows.append([stage, node, domain + "_clk", domain, "6.666" if domain == "cam" else "2.222", node])
        for pf in (0, 1):
            node = f"top|u_cfg_trace_pf{pf}|accepted_reads[0]"
            self.rows.append(["user_avmm_stats", node, "sbr_clk", "sbr", "8.000", node])
        self.output = self.root / "capture.stp"

    def tearDown(self):
        self.temp.cleanup()

    def write_inventory(self):
        with self.inventory.open("w", newline="") as stream:
            writer = csv.writer(stream, delimiter="\t")
            writer.writerow(["stage", "node", "clock_input", "clock_domain", "period_ns", "netlist_alias"])
            writer.writerows(self.rows)

    def test_native_clocks_and_cross_trigger(self):
        self.write_inventory()
        manifest = generate(self.inventory, self.template, self.output)
        self.assertEqual(len(manifest["instances"]), 3)
        self.assertEqual({x["clock_node"] for x in manifest["instances"]}, {"cam_clk", "hip_clk", "sbr_clk"})
        tree = ET.parse(self.output)
        for instance in tree.getroot().findall("instance"):
            config = instance.find("signal_set/config")
            profile = next(item for item in manifest["instances"] if item["name"] == instance.get("name"))
            nets = instance.findall("signal_set/presentation/unified_setup_data_view/node")
            data_nets = instance.findall("signal_set/presentation/data_view/net")
            self.assertEqual(len(nets), profile["sample_bits"])
            self.assertEqual([net.attrib for net in nets], [net.attrib for net in data_nets])
            self.assertEqual([int(net.get("data_index")) for net in nets], list(range(len(nets))))
            self.assertEqual(instance.find("signal_set/trigger/events/level").get("type"), "basic")
            highs = [net.get("name") for net in nets if net.get("level-0") == "high"]
            self.assertEqual(highs, [profile["trigger_node"]] if instance.get("name") == manifest["cross_trigger_master"] else [])
            expression = instance.find("signal_set/trigger/events/level").text
            expected = f"'{profile['trigger_node']}' == high" if highs else ""
            self.assertEqual((expression or "").strip(), expected)
            if instance.get("name") != manifest["cross_trigger_master"]:
                self.assertEqual(config.get("trigger_in_node"), manifest["cross_trigger_master"] + "|trigger_out")
        all_nodes = {n for item in manifest["instances"] for n in item["nodes"]}
        self.assertIn("top|trace_cfg_detail_pf0[482]", all_nodes)
        self.assertIn("top|ip2cafu_avmm_writedata[63]", all_nodes)

    def test_missing_stage_fails(self):
        self.rows = [row for row in self.rows if row[0] != "completion_queue"]
        self.write_inventory()
        with self.assertRaisesRegex(ValueError, "missing required stages"):
            generate(self.inventory, self.template, self.output)

    def test_all_receive_segments_have_independent_triggers(self):
        self.rows = [row for row in self.rows if row[0] != "rx_parser"]
        for segment in range(4):
            node = f"top|rx_parser{segment}|rx_st_hvalid_o"
            self.rows.append(["rx_parser", node, "hip_clk", "hip", "2.222", node])
        self.write_inventory()
        manifest = generate(self.inventory, self.template, self.output)
        profiles = [item for item in manifest["instances"] if item["trigger_scope"] == "rx_segment_header"]
        self.assertEqual(len(profiles), 4)
        self.assertEqual({item["rx_segment"] for item in profiles}, set(range(4)))
        self.assertEqual(len({item["trigger_node"] for item in profiles}), 4)
        tree = ET.parse(self.output)
        ids = [item.find("node_ip_info").get("instance_id") for item in tree.getroot().findall("instance")]
        self.assertEqual(len(ids), len(set(ids)))
        from make_cfg_rx_runtime import generate as runtime
        updated = self.root / "rx.stp"
        runtime(self.output, updated)
        updated_tree = ET.parse(updated)
        for profile in profiles:
            signal_set = next(item.find("signal_set") for item in updated_tree.getroot().findall("instance")
                if item.get("name") == profile["name"])
            self.assertEqual(signal_set.find("trigger").get("trigger_in"), "dont_care")
            self.assertEqual(signal_set.find("trigger/events/level").text.strip(),
                f"'{profile['trigger_node']}' == high")

    def test_example_storage_expressions_are_removed(self):
        tree = ET.parse(self.template)
        trigger = tree.find("instance/signal_set/trigger")
        qualifiers = ET.SubElement(trigger, "storage_qualifier_events")
        level = ET.SubElement(qualifiers, "storage_qualifier_level", {"type": "advanced", "editor": "basic_or"})
        ET.SubElement(level, "expression").text = "unrelated template example"
        tree.write(self.template)
        self.write_inventory()
        generate(self.inventory, self.template, self.output)
        for instance in ET.parse(self.output).getroot().findall("instance"):
            qualifier = instance.find("signal_set/trigger/storage_qualifier_events/storage_qualifier_level")
            self.assertEqual(qualifier.attrib, {"type": "basic"})
            self.assertIsNone(qualifier.find("expression"))

    def test_missing_pf_clock_fails(self):
        self.rows = [row for row in self.rows if "u_cfg_trace_pf1" not in row[1]]
        self.write_inventory()
        with self.assertRaisesRegex(ValueError, "PF1"):
            generate(self.inventory, self.template, self.output)

    def test_ambiguous_domain_clock_fails(self):
        self.rows[0][2] = "different_clk"
        self.write_inventory()
        with self.assertRaisesRegex(ValueError, "ambiguous capture clock"):
            generate(self.inventory, self.template, self.output)

    def test_verified_clock_aliases(self):
        self.write_inventory()
        aliases = self.root / 'clocks.tsv'
        aliases.write_text('node\tclock_domain\tconstraint_period_ns\n'
            'pll|outclk_1\tcam\t6.666\ncore_clk\thip\t2.222\npll|outclk_0\tsbr\t8.000\n')
        result = generate(self.inventory, self.template, self.output, clock_aliases=aliases)
        self.assertEqual({item['clock_node'] for item in result['instances']},
            {'pll|outclk_1', 'core_clk', 'pll|outclk_0'})
        self.assertIn('clock_aliases_sha256', result)

    def test_inconsistent_clock_alias_fails(self):
        self.write_inventory()
        aliases = self.root / 'clocks.tsv'
        aliases.write_text('node\tclock_domain\tconstraint_period_ns\n'
            'pll|outclk_1\tcam\t8.000\ncore_clk\thip\t2.222\npll|outclk_0\tsbr\t8.000\n')
        with self.assertRaisesRegex(ValueError, 'clock alias'):
            generate(self.inventory, self.template, self.output, clock_aliases=aliases)


if __name__ == "__main__":
    unittest.main()
