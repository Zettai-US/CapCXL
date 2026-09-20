import csv
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from extend_cfg_digest_boundary_stp import VECTOR_BITS, extend


class DigestBoundaryExtensionTest(unittest.TestCase):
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
                    alias = f"dut|u_rnr_cxl_ehp_wrapper|{vector}[{bit}]"
                    writer.writerow((alias, alias, "hip", "2.222"))
                    if bit == 0:
                        writer.writerow((alias + "~SynDup", alias, "hip", "2.222"))

    def run_extend(self):
        return extend(self.stp, self.manifest, self.inventory, self.clocks, self.output)

    def test_adds_partial_upstream_vectors_with_explicit_unknowns(self):
        result = self.run_extend()
        self.assertEqual(result["added_bits"], 1046)
        self.assertEqual(result["collector_bits"], 1966)
        manifest = json.loads(self.output.with_suffix(".manifest.json").read_text())
        capture = manifest["digest_boundary_capture"]
        self.assertEqual(capture["vector_coverage"]["o_rx_st_data"]["unknown_bits"], [96])
        self.assertEqual(capture["vector_coverage"]["o_rx_st_eop_position"]["unknown_bits"], [5])
        self.assertFalse(capture["clock_qualified"])
        self.assertEqual(self.output.with_suffix(".parser-clocks.tsv").read_text(), self.clocks.read_text())
        self.assertEqual(len(self.output.with_suffix(".digest-clocks.tsv").read_text().splitlines()), 1047)

    def test_missing_known_data_bit_is_rejected(self):
        text = self.inventory.read_text()
        self.inventory.write_text("\n".join(line for line in text.splitlines()
                                             if "o_rx_st_data[95]" not in line) + "\n")
        with self.assertRaisesRegex(ValueError, "unexpected fitted coverage"):
            self.run_extend()
        self.assertFalse(self.output.exists())

    def test_wrong_clock_on_physical_copy_is_rejected(self):
        text = self.inventory.read_text().replace(
            "o_rx_st_valid[0]~SynDup\tdut|u_rnr_cxl_ehp_wrapper|o_rx_st_valid[0]\thip\t2.222",
            "o_rx_st_valid[0]~SynDup\tdut|u_rnr_cxl_ehp_wrapper|o_rx_st_valid[0]\tslow\t4.000")
        self.inventory.write_text(text)
        with self.assertRaisesRegex(ValueError, "unqualified digest-boundary clock"):
            self.run_extend()

    def test_overwrite_is_rejected(self):
        self.run_extend()
        with self.assertRaisesRegex(ValueError, "refusing to overwrite"):
            self.run_extend()


if __name__ == "__main__":
    unittest.main()
