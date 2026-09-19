import copy
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from extend_cfg_parser_stp import align_tx_to_rx0
from set_cfg_packet_trigger import conditions, configure, generate


def fixture():
    root = ET.Element("root")
    manifest = {"instances": [], "limits": []}
    for number in range(2, 8):
        tx = number < 4
        hvalid = f"dut|rx_st{max(0, number - 4)}_hvalid"
        names = ["dut|control[0]"] if tx else list(conditions(hvalid, "read-id"))
        sigset = ET.SubElement(ET.SubElement(root, "instance", {"name": f"cfg_path_{number}"}), "signal_set")
        vec = ET.SubElement(sigset, "signal_vec")
        for section in ("data_input_vec", "trigger_input_vec"):
            data = ET.SubElement(vec, section)
            for name in names:
                ET.SubElement(data, "wire", {"name": name})
        views = ET.SubElement(sigset, "presentation")
        for section in ("unified_setup_data_view", "setup_view", "data_view"):
            view = ET.SubElement(views, section)
            for name in names:
                ET.SubElement(view, "node", {"name": name, "is_data_input": "true", "is_trigger_input": "true"})
        ET.SubElement(ET.SubElement(ET.SubElement(sigset, "trigger"), "events"), "level", {"type": "basic"})
        if not tx:
            configure(sigset, conditions(hvalid, "read-id"))
        manifest["instances"].append({"name": f"cfg_path_{number}", "nodes": names,
            "clock_domain": "hip", "constraint_period_ns": "2.222",
            "trigger_node": names[0], "trigger_match": {"probe": "read-id", "bdf": "01:00.0", "offset": "000"},
            "trigger_scope": "native_tx_snapshot_segment0" if tx else "rx"})
    return ET.ElementTree(root), manifest


class TxRequestTriggerTest(unittest.TestCase):
    def test_trigger_only_taps_preserve_full_tx_vector(self):
        tree, manifest = fixture()
        before = copy.deepcopy(manifest["instances"][:2])
        align_tx_to_rx0(tree, manifest)
        for old, entry in zip(before, manifest["instances"][:2]):
            self.assertEqual(entry["nodes"], old["nodes"])
            self.assertEqual(len(entry["trigger_nodes"]), 35)
            sigset = tree.getroot().find(f"instance[@name='{entry['name']}']/signal_set")
            self.assertEqual([w.get("name") for w in sigset.findall("signal_vec/data_input_vec/wire")], old["nodes"])
            for section in sigset.find("presentation"):
                for node in section:
                    expected = "false" if node.get("name") in old["nodes"] else "true"
                    self.assertEqual(node.get("is_trigger_input"), expected)
                    if expected == "true":
                        self.assertEqual(node.get("is_data_input"), "false")
        self.assertIn("segments 1-3", manifest["limits"][-1])

    def test_different_clock_rejected(self):
        tree, manifest = fixture()
        manifest["instances"][0]["clock_domain"] = "slow"
        with self.assertRaisesRegex(ValueError, "clocks/topology"):
            align_tx_to_rx0(tree, manifest)

    def test_runtime_write_updates_both_tx_and_all_rx_filters(self):
        tree, manifest = fixture()
        align_tx_to_rx0(tree, manifest)
        with tempfile.TemporaryDirectory() as directory:
            source, out = Path(directory) / "read.stp", Path(directory) / "write.stp"
            tree.write(source)
            generate(source, out, "write-command")
            for inst in ET.parse(out).getroot().findall("instance"):
                sigset = inst.find("signal_set")
                triggers = [w.get("name") for w in sigset.findall("signal_vec/trigger_input_vec/wire")]
                hvalid = next(n for n in triggers if n.endswith("hvalid"))
                expected = conditions(hvalid, "write-command")
                text = sigset.find("trigger/events/level").text
                self.assertEqual(text.count("&&"), 34)
                for node, bit in expected.items():
                    self.assertIn(f"'{node}' == {'high' if bit else 'low'}", text)


if __name__ == "__main__":
    unittest.main()
