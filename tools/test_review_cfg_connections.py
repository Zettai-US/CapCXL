import unittest
from review_cfg_connections import HEADER, review


class ConnectionsTest(unittest.TestCase):
    def setUp(self):
        self.manifest = {"cross_trigger_master": "cfg_path_1", "instances": [{
            "name": "cfg_path_0", "nodes": ["data"], "clock_node": "clk", "trigger_node": "event"}]}
        self.report = '; Connections to In-System Debugging Instance "cfg_path_0" ;\n'
        self.report += '; ' + ' ; '.join(HEADER) + ' ;\n'
        for node, port in [("data", "acq_data_in[0]"), ("clk", "acq_clk"),
                ("event", "acq_trigger_in[0]"), ("cfg_path_1|trigger_out", "trigger_in")]:
            self.report += f'; {node} ; Pre-Synthesis ; Connected ; root_partition ; source ; {port} ; N/A ;\n'

    def test_complete_table(self):
        result = review(self.manifest, self.report)
        self.assertTrue(result["all_inputs_connected"])
        self.assertFalse(result["hardware_capture_proven"])

    def test_unconnected_clock(self):
        self.assertFalse(review(self.manifest, self.report.replace('clk ; Pre-Synthesis ; Connected', 'clk ; Pre-Synthesis ; Unconnected'))["all_inputs_connected"])

    def test_missing_table(self):
        self.assertFalse(review(self.manifest, '')["all_inputs_connected"])

    def test_wrong_cross_trigger(self):
        self.assertFalse(review(self.manifest, self.report.replace('cfg_path_1|trigger_out', 'cfg_path_2|trigger_out'))["all_inputs_connected"])

    def test_independent_collectors(self):
        self.manifest["cross_trigger_master"] = None
        report = '\n'.join(self.report.splitlines()[:-1]) + '\n'
        self.assertTrue(review(self.manifest, report)["all_inputs_connected"])
        self.assertFalse(review(self.manifest, self.report)["all_inputs_connected"])

    def test_duplicate_port(self):
        with self.assertRaises(ValueError):
            review(self.manifest, self.report + self.report.splitlines()[-1] + '\n')

    def test_every_packet_filter_input_is_required(self):
        self.manifest["instances"][0]["trigger_nodes"] = ["event", "header_bit"]
        self.assertFalse(review(self.manifest, self.report)["all_inputs_connected"])
        report = self.report + '; header_bit ; Pre-Synthesis ; Connected ; root_partition ; source ; acq_trigger_in[1] ; N/A ;\n'
        self.assertTrue(review(self.manifest, report)["all_inputs_connected"])
        self.assertFalse(review(self.manifest, report.replace('header_bit ; Pre-Synthesis ; Connected',
                                                              'header_bit ; Pre-Synthesis ; Unconnected'))["all_inputs_connected"])


if __name__ == '__main__':
    unittest.main()
