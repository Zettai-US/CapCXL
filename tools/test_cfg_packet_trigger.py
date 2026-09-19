import unittest
import xml.etree.ElementTree as ET

from set_cfg_packet_trigger import conditions, configure


class PacketTriggerTest(unittest.TestCase):
    def matches(self, header, probe):
        desired = conditions("dut|rx_st0_hvalid", probe)
        return all((1 if node.endswith("hvalid") else
                    (header >> int(node.rsplit("[", 1)[1][:-1])) & 1) == bit
                   for node, bit in desired.items())

    def test_known_good_read(self):
        self.assertTrue(self.matches(int("0400800100005a0f0100000000000000", 16), "read-id"))

    def test_old_bar_capture_is_not_target(self):
        header = int("4400800100003c0f0101001000000000", 16)
        for probe in ("read-id", "write-command", "write-aer"):
            self.assertFalse(self.matches(header, probe))

    def test_exact_command_and_aer(self):
        for offset, probe in ((4, "write-command"), (0x104, "write-aer")):
            header = (0x44 << 120) | ((0x01000000 | offset) << 32)
            self.assertTrue(self.matches(header, probe))
            self.assertFalse(self.matches(header ^ (1 << 48), probe))
            self.assertFalse(self.matches(header ^ (1 << 34), probe))
            self.assertFalse(self.matches(header ^ (1 << 126), probe))

    def test_runtime_preserves_input_topology(self):
        desired = conditions("dut|rx_st0_hvalid", "read-id")
        sigset = ET.Element("signal_set")
        inputs = ET.SubElement(ET.SubElement(sigset, "signal_vec"), "trigger_input_vec")
        presentation = ET.SubElement(sigset, "presentation")
        sections = [ET.SubElement(presentation, x) for x in
                    ("setup_view", "data_view", "unified_setup_data_view")]
        for node in desired:
            ET.SubElement(inputs, "wire", {"name": node})
            for section in sections:
                ET.SubElement(section, "node", {"name": node})
        ET.SubElement(ET.SubElement(ET.SubElement(sigset, "trigger"), "events"), "level", {"type": "basic"})
        topology = ET.tostring(inputs)
        for probe in ("read-id", "write-command", "write-aer"):
            configure(sigset, conditions("dut|rx_st0_hvalid", probe))
            self.assertEqual(ET.tostring(inputs), topology)
            for section in sections:
                self.assertEqual([int(n.get("trigger_index")) for n in section], list(range(35)))
        inputs.remove(inputs[-1])
        with self.assertRaises(ValueError):
            configure(sigset, desired)


if __name__ == "__main__":
    unittest.main()
