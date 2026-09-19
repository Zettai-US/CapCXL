import unittest
from check_cfg_completion_build import check


class BuildGateTest(unittest.TestCase):
    def setUp(self):
        self.manifest = {"depth": 4096, "instances": [{"name": "cfg_path_0", "sample_bits": 8}]}
        self.log = 'sld_signaltap(sld_section_id="cfg_path_0",sld_data_bits=8,sld_sample_depth=4096)\nQuartus Prime Synthesis was successful'

    def test_minimum_receipt_does_not_certify_hardware(self):
        result = check(self.manifest, self.log)
        self.assertTrue(result["usable_synthesis"])
        self.assertFalse(result["tap_connectivity_proven"])
        self.assertFalse(result["board_capture_proven"])

    def test_ignored_instance_fails(self):
        self.assertFalse(check(self.manifest, self.log + '\nWarning (262004): Ignoring Signal Tap instance "cfg_path_0"')["usable_synthesis"])

    def test_default_depth_fails(self):
        self.assertFalse(check(self.manifest, self.log.replace("4096", "128"))["usable_synthesis"])

    def test_incomplete_log_fails(self):
        self.assertFalse(check(self.manifest, "") ["usable_synthesis"])

    def test_wrong_width_fails(self):
        self.assertFalse(check(self.manifest, self.log.replace("sld_data_bits=8", "sld_data_bits=1"))["usable_synthesis"])

    def test_partial_connections_fail(self):
        self.assertFalse(check(self.manifest, self.log + '\nCritical Warning (23397): partially connected Signal Tap instance cfg_path_0')["usable_synthesis"])

    def test_unused_advanced_trigger_fails(self):
        log = self.log + '\nWarning (267011): advanced trigger conditions in trigger do not use the signal'
        self.assertFalse(check(self.manifest, log)["usable_synthesis"])

    def test_reserved_error_marker_fails(self):
        self.assertFalse(check(self.manifest, self.log + '\nsld_reserved_error_marker')["usable_synthesis"])

    def test_invalid_basic_trigger_fails_even_if_synthesis_succeeds(self):
        log = self.log + '\nWarning (267010): Condition expression defined in trigger contains a syntax error'
        self.assertFalse(check(self.manifest, log)["usable_synthesis"])


if __name__ == "__main__":
    unittest.main()
