import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from extend_cfg_predicate_stp import CHECKS, HEADER_BITS, extend


class PredicateExtensionTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        directory = Path(self.tmp.name)
        self.stp, self.manifest, self.inventory, self.clocks, self.output = [directory / name for name in
            ("base.stp", "base.manifest.json", "names.log", "clocks.tsv", "new.stp")]
        root = ET.Element("session")
        entries = []
        for i in range(9):
            instance = ET.SubElement(root, "instance", name=f"cfg_path_{i}")
            sigset = ET.SubElement(instance, "signal_set")
            ET.SubElement(sigset, "clock", name="cam")
            ET.SubElement(sigset, "config", pipeline_level="1", sample_depth="4096")
            vec = ET.SubElement(sigset, "signal_vec")
            for section in ("data_input_vec", "trigger_input_vec"):
                ET.SubElement(ET.SubElement(vec, section), "wire", name="old")
            presentation = ET.SubElement(sigset, "presentation")
            for section in ("data_view", "setup_view", "unified_setup_data_view"):
                ET.SubElement(ET.SubElement(presentation, section), "node", name="old")
            entries.append(dict(name=f"cfg_path_{i}", nodes=["old"], sample_bits=1,
                                clock_domain="cam", constraint_period_ns="6.666"))
        ET.ElementTree(root).write(self.stp)
        self.manifest.write_text(json.dumps(dict(instances=entries, source_sha256={}, limits=[])))
        self.clocks.write_text("rtl_alias\tclock_domain\tperiod_ns\nold\tcam\t6.666\n")
        names = [("dut|gti1|" + n, "comb") for n in CHECKS]
        names += [(f"dut|gti1|tlp_length_cnt_q[{i}]", "reg") for i in range(11)]
        names += [(f"dut|gti1|cmb_rx_hdr_q[{i}]", "reg") for i in HEADER_BITS]
        names += [("dut|gti1|pp_qc_hdr[135]", "reg"), ("dut|ckunit|devreset1|LUreset_b_i", "reg")]
        self.inventory.write_text("".join(f"CANDIDATE\tstp_pre_synthesis\t{k}\t{n}\n" for n, k in names))

    def run_extend(self):
        return extend(self.stp, self.manifest, self.inventory, self.clocks, self.output)

    def test_preserves_existing_collectors_and_trigger_topology(self):
        result = self.run_extend()
        self.assertEqual(result["added_bits"], 30)
        output = ET.parse(self.output).getroot()
        original = ET.parse(self.stp).getroot()
        for index in range(9):
            old = original[index]
            new = output[index]
            self.assertEqual(new.find("signal_set/clock").attrib, old.find("signal_set/clock").attrib)
            self.assertEqual(new.find("signal_set/config").attrib, old.find("signal_set/config").attrib)
            self.assertEqual(new.find("signal_set/signal_vec/trigger_input_vec/wire").attrib,
                             old.find("signal_set/signal_vec/trigger_input_vec/wire").attrib)
            self.assertEqual(len(new.findall("signal_set/signal_vec/data_input_vec/wire")), 31 if index == 0 else 1)
        manifest = json.loads(self.output.with_suffix(".manifest.json").read_text())
        self.assertFalse(manifest["predicate_capture"]["clock_qualified"])
        self.assertFalse(manifest["wire_completion_proven"])
        registers = self.output.with_suffix(".parser-clocks.tsv").read_text()
        self.assertNotIn("rx_payload_len_err", registers)
        self.assertIn("pp_qc_hdr[135]", registers)

    def test_missing_counter_bit_rejected(self):
        self.inventory.write_text("\n".join(line for line in self.inventory.read_text().splitlines()
                                             if "tlp_length_cnt_q[10]" not in line))
        with self.assertRaisesRegex(ValueError, "missing or unexpected candidate type"):
            self.run_extend()
        self.assertFalse(self.output.exists())

    def test_wrong_predicate_type_rejected(self):
        self.inventory.write_text(self.inventory.read_text().replace("\tcomb\t", "\tbus\t", 1))
        with self.assertRaises(ValueError):
            self.run_extend()

    def test_overwrite_rejected(self):
        self.run_extend()
        with self.assertRaisesRegex(ValueError, "refusing to overwrite"):
            self.run_extend()


if __name__ == "__main__":
    unittest.main()
