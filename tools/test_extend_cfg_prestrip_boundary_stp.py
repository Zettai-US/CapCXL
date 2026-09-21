import csv
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from extend_cfg_prestrip_boundary_stp import EXPECTED_BITS, SCALARS, VECTOR_BITS, extend


class PrestripBoundaryExtensionTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.stp = root / "base.stp"
        self.manifest = root / "base.manifest.json"
        self.inventory = root / "inventory.tsv"
        self.clocks = root / "base.parser-clocks.tsv"
        self.output = root / "new.stp"
        session = ET.Element("session")
        entries = []
        for index in range(9):
            instance = ET.SubElement(session, "instance", name=f"cfg_path_{index}")
            signal_set = ET.SubElement(instance, "signal_set")
            vectors = ET.SubElement(signal_set, "signal_vec")
            data_vec = ET.SubElement(vectors, "data_input_vec")
            old_nodes = [f"old{i}" for i in range(920)] if index == 4 else ["old"]
            for node in old_nodes:
                ET.SubElement(data_vec, "wire", name=node)
            ET.SubElement(ET.SubElement(vectors, "trigger_input_vec"), "wire", name="old")
            presentation = ET.SubElement(signal_set, "presentation")
            for name in ("data_view", "setup_view", "unified_setup_data_view"):
                section = ET.SubElement(presentation, name)
                for node in old_nodes:
                    ET.SubElement(section, "node", name=node)
            entries.append({"name": f"cfg_path_{index}", "nodes": old_nodes,
                            "sample_bits": 920 if index == 4 else 1,
                            "clock_domain": "hip", "constraint_period_ns": "2.222"})
        ET.ElementTree(session).write(self.stp)
        self.manifest.write_text(json.dumps({"instances": entries, "source_sha256": {}, "limits": []}))
        self.clocks.write_text("rtl_alias\tclock_domain\tperiod_ns\nold\thip\t2.222\n")
        with self.inventory.open("w", newline="") as stream:
            writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
            writer.writerow(("physical_register", "rtl_alias", "clock_domain", "period_ns"))
            for vector, bits in VECTOR_BITS.items():
                for bit in bits:
                    alias = f"dut|u_rnr_full_aib2ehp|pend_sopeop_ff.{vector}[{bit}]"
                    writer.writerow((alias, alias, "hip", "2.222"))
                    if bit == 0:
                        writer.writerow((alias + "~SynDup", alias, "hip", "2.222"))
            for scalar in SCALARS:
                alias = f"dut|u_rnr_full_aib2ehp|pend_sopeop_ff.{scalar}"
                writer.writerow((alias, alias, "hip", "2.222"))

    def run_extend(self):
        return extend(self.stp, self.manifest, self.inventory, self.clocks, self.output)

    def test_adds_complete_prestrip_packet_and_metadata(self):
        result = self.run_extend()
        self.assertEqual(result["added_bits"], EXPECTED_BITS)
        self.assertEqual(result["collector_bits"], 920 + EXPECTED_BITS)
        self.assertEqual(result["data_bits"], 512)
        manifest = json.loads(self.output.with_suffix(".manifest.json").read_text())
        capture = manifest["prestrip_boundary_capture"]
        self.assertEqual(len(capture["vector_coverage"]["st_data"]), 512)
        self.assertFalse(capture["clock_qualified"])
        self.assertEqual(len(self.output.with_suffix(".prestrip-clocks.tsv").read_text().splitlines()),
                         1 + EXPECTED_BITS)

    def test_missing_data_bit_is_rejected(self):
        text = self.inventory.read_text()
        self.inventory.write_text("\n".join(line for line in text.splitlines()
                                             if "st_data[511]" not in line) + "\n")
        with self.assertRaisesRegex(ValueError, "unexpected fitted coverage"):
            self.run_extend()

    def test_wrong_clock_on_duplicate_is_rejected(self):
        text = self.inventory.read_text().replace(
            "st_data[0]~SynDup\tdut|u_rnr_full_aib2ehp|pend_sopeop_ff.st_data[0]\thip\t2.222",
            "st_data[0]~SynDup\tdut|u_rnr_full_aib2ehp|pend_sopeop_ff.st_data[0]\tslow\t4.000")
        self.inventory.write_text(text)
        with self.assertRaisesRegex(ValueError, "unqualified pre-strip clock"):
            self.run_extend()

    def test_missing_scalar_is_rejected(self):
        text = self.inventory.read_text()
        self.inventory.write_text("\n".join(line for line in text.splitlines()
                                             if ".st_sop\t" not in line) + "\n")
        with self.assertRaisesRegex(ValueError, "scalar coverage"):
            self.run_extend()

    def test_overwrite_is_rejected(self):
        self.run_extend()
        with self.assertRaisesRegex(ValueError, "refusing to overwrite"):
            self.run_extend()


if __name__ == "__main__":
    unittest.main()
