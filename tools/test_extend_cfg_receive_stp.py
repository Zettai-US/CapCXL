import unittest
import xml.etree.ElementTree as ET

from extend_cfg_receive_stp import add_nodes, require_vector, select, trigger


def fixture():
    sigset = ET.fromstring('''<signal_set><signal_vec><data_input_vec><wire name="old"/>
        </data_input_vec><trigger_input_vec><wire name="old"/></trigger_input_vec></signal_vec>
        <presentation><data_view><node name="old"/></data_view><setup_view><node name="old"/></setup_view>
        <unified_setup_data_view><node name="old"/></unified_setup_data_view></presentation>
        <trigger><events><level type="basic"/></events></trigger></signal_set>''')
    return sigset, {"nodes": ["old"], "clock_domain": "cam", "constraint_period_ns": "6.666"}


class ReceiveExtensionTest(unittest.TestCase):
    def test_add_preserves_data_order_and_avoids_duplicates(self):
        sigset, entry = fixture()
        self.assertEqual(add_nodes(sigset, entry, {"old", "fifo_b", "fifo_a"}), ["fifo_a", "fifo_b"])
        self.assertEqual(entry["nodes"], ["old", "fifo_a", "fifo_b"])
        self.assertEqual(entry["sample_bits"], 3)
        self.assertEqual(add_nodes(sigset, entry, {"fifo_b"}), [])
        for section in sigset.find("presentation"):
            self.assertEqual(len(section), 3)

    def test_missing_manifest_node_rejected(self):
        sigset, entry = fixture()
        entry["nodes"].append("missing")
        with self.assertRaises(ValueError):
            add_nodes(sigset, entry, {"new"})

    def test_bit_budget_rejected(self):
        sigset, entry = fixture()
        with self.assertRaises(ValueError):
            add_nodes(sigset, entry, {f"n{i}" for i in range(2048)})

    def test_trigger_moves_to_sampled_fifo_start(self):
        sigset, entry = fixture()
        add_nodes(sigset, entry, {"sop"})
        trigger(sigset, entry, {"sop": 1})
        self.assertIn("'sop' == high", sigset.find("trigger/events/level").text)
        self.assertEqual(entry["trigger_nodes"], ["sop"])
        self.assertEqual(sigset.find("presentation/data_view/node[@name='old']").get("is_trigger_input"), "false")
        with self.assertRaises(ValueError):
            trigger(sigset, entry, {"missing": 1})

    def test_clock_selection_and_qualification(self):
        _, entry = fixture()
        row = {"candidate_group": "fifo", "clock_domains": "cam", "periods_ns": "6.666",
               "qualification": "single_clock_candidate_only", "rtl_alias": "dut|fifo"}
        self.assertEqual(select([row], "fifo", entry), {"dut|fifo"})
        for field, value in [("clock_domains", "hip"), ("periods_ns", "8.0"),
                             ("qualification", "unresolved_clock")]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                select([dict(row, **{field: value})], "fifo", entry)

    def test_partial_and_ambiguous_vectors_rejected(self):
        nodes = {f"dut|hdr[{i}]" for i in range(128)}
        require_vector(nodes, "|hdr", 128)
        for broken in [nodes - {"dut|hdr[127]"}, nodes | {"other|hdr[0]"}]:
            with self.assertRaises(ValueError):
                require_vector(broken, "|hdr", 128)

    def test_explicit_vendor_slice_retains_original_bit_indices(self):
        nodes = {f"dut|err_hdr[{i}]" for i in range(32, 160)}
        require_vector(nodes, "|err_hdr", range(32, 160))
        with self.assertRaises(ValueError):
            require_vector(nodes, "|err_hdr", 128)


if __name__ == "__main__":
    unittest.main()
