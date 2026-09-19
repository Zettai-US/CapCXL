import csv
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from extend_cfg_parser_stp import extend, select_nodes


def parser_nodes(segment):
    multi = "dut|cxl_io_rx_multi_segment|"
    parser = f"dut|cxl_io_rx_avst_parser_inst{segment}|"
    return ([multi + f"dup_rx_st_{segment}_hvalid", multi + f"rx_st_{segment}_dvalid_d"] +
            [parser + x for x in ("rx_st_hvalid_d", "rx_st_hvalid_p", "rx_st_hvalid_o",
                                  "rx_st_dvalid_d", "rx_st_dvalid_p", "rx_st_dvalid_o",
                                  "parse_trg", "pass_through_trg")])


class ParserExtensionTest(unittest.TestCase):
    def test_unqualified_combination_aliases_excluded(self):
        parent = "dut|cxl_io_rx_avst_parser_inst0|"
        rejected = {parent + leaf for leaf in ("rx_st_hdr_mrrip_c[0]",
                    "rx_st_hvalid_mrrip_c", "rx_st_sop_c")}
        retained = {parent + leaf for leaf in ("rx_st_hdr_mrrip_o[0]",
                    "rx_st_hvalid_mrrip_o", "rx_st_sop_d", "rx_st_hdr_p[127]")}
        rows = [{"rtl_alias": n} for n in set(parser_nodes(0)) | rejected | retained]
        selected = select_nodes(rows, 0)
        self.assertFalse(selected & rejected)
        self.assertTrue(retained <= selected)

    def test_missing_stage_and_duplicate_suffix_rejected(self):
        rows = [{"rtl_alias": n} for n in parser_nodes(0)]
        self.assertEqual(len(select_nodes(rows, 0)), 10)
        with self.assertRaises(ValueError):
            select_nodes(rows[:-1], 0)
        rows[-1]["rtl_alias"] += "~SynDup"
        with self.assertRaises(ValueError):
            select_nodes(rows, 0)

    def test_extend_and_fail_closed(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stp, manifest, inventory, out = [root / x for x in ("base.stp", "base.json", "nodes.tsv", "out.stp")]
            xml = ET.Element("root")
            meta = {"instances": [], "limits": [], "source_sha256": {}}
            rows = []
            for segment in range(4):
                trigger = f"dut|rx_st{segment}_hvalid"
                nodes = [trigger] + [f"dut|rx_st{segment}_hdr[{i}]" for i in range(128)]
                name = f"cfg_path_{segment + 4}"
                sigset = ET.SubElement(ET.SubElement(xml, "instance", {"name": name}), "signal_set")
                vector = ET.SubElement(sigset, "signal_vec")
                data = ET.SubElement(vector, "data_input_vec")
                trig = ET.SubElement(vector, "trigger_input_vec")
                ET.SubElement(trig, "wire", {"name": trigger})
                presentation = ET.SubElement(sigset, "presentation")
                views = [ET.SubElement(presentation, s) for s in ("data_view", "setup_view", "unified_setup_data_view")]
                for node in nodes:
                    ET.SubElement(data, "wire", {"name": node})
                    for view in views:
                        ET.SubElement(view, "node", {"name": node})
                ET.SubElement(ET.SubElement(ET.SubElement(sigset, "trigger"), "events"), "level", {"type": "basic"})
                meta["instances"].append({"name": name, "nodes": nodes, "trigger_node": trigger,
                    "trigger_scope": f"native_ehp_rx_segment{segment}_candidate", "clock_domain": "hip",
                    "constraint_period_ns": "2.222"})
                rows.extend(parser_nodes(segment))
            ET.ElementTree(xml).write(stp)
            manifest.write_text(json.dumps(meta))
            inventory.write_text("rtl_alias\n" + "\n".join(rows) + "\n")
            result = extend(stp, manifest, inventory, out)
            self.assertEqual(set(result.values()), {10})
            new = json.loads(out.with_suffix(".manifest.json").read_text())
            self.assertFalse(new["wire_completion_proven"])
            self.assertEqual(new["status"], "generated_not_fitted")
            for entry in new["instances"]:
                self.assertEqual(len(entry["trigger_nodes"]), 35)
                self.assertEqual(entry["sample_bits"], 139)
            with out.with_suffix(".parser-clocks.tsv").open() as stream:
                clocks = list(csv.DictReader(stream, delimiter="\t"))
            self.assertEqual(len(clocks), 40)
            self.assertEqual({r["clock_domain"] for r in clocks}, {"hip"})
            with self.assertRaises(ValueError):
                extend(stp, manifest, inventory, out)


if __name__ == "__main__":
    unittest.main()
