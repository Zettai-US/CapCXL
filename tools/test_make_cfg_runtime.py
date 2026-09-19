import tempfile
import unittest
from pathlib import Path
import xml.etree.ElementTree as ET

from make_cfg_rx_runtime import generate as generate_rx
from make_cfg_cross_runtime import generate as generate_cross


class RuntimeTest(unittest.TestCase):
    def test_repair_retains_fitted_topology(self):
        source = Path(__file__).resolve().parents[1] / "logs/native-clock/cfg_completion.stp"
        if not source.exists():
            self.skipTest("Native fitted receipt not available")
        for generate, target, expression in (
            (generate_rx, "cfg_path_0", "|rx_st_hvalid_o' == high"),
            (generate_cross, "cfg_path_1", "|p_slcfgwr1' == high"),
        ):
            with self.subTest(target=target), tempfile.TemporaryDirectory() as directory:
                output = Path(directory) / "runtime.stp"
                generate(source, output)
                original, updated = ET.parse(source), ET.parse(output)
                for left, right in zip(original.getroot().findall("instance"), updated.getroot().findall("instance")):
                    self.assertEqual(left.get("name"), right.get("name"))
                    for path in ("signal_set/config", "signal_set/clock", "signal_set/signal_vec", "node_ip_info"):
                        def structure(node):
                            return node.tag, node.attrib, [structure(child) for child in node]
                        self.assertEqual(structure(left.find(path)), structure(right.find(path)))
                    if right.get("name") == target:
                        self.assertTrue(right.find("signal_set/trigger/events/level").text.strip().endswith(expression))


if __name__ == "__main__":
    unittest.main()
