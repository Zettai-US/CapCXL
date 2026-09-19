import unittest
from review_standard_cfg_qualification import PROPERTIES, review


class NativeQualificationTest(unittest.TestCase):
    def setUp(self):
        self.manifest = {"profile": "native_cfg_packets", "instances": [
            {"name": f"cfg_path_{i}", "clock_domain": "hip", "constraint_period_ns": "2.222"}
            for i in range(9)]}
        self.clocks = [{"instance": f"cfg_path_{i}", "register": f"r{j}",
                        "clock_domain": "hip", "constraint_period_ns": "2.222"}
                       for i in range(9) for j in range(32)]
        self.sta = "; Unconstrained Paths Summary ;\n" + "\n".join(
            f"; {p} ; 0 ; 0 ;" for p in sorted(PROPERTIES))

    def test_nine_collectors_same_strict_clock_checks(self):
        self.assertTrue(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_missing_collector_fails(self):
        self.manifest["instances"].pop()
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_wrong_period_fails(self):
        self.clocks[0]["constraint_period_ns"] = "4.0"
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_unconstrained_paths_still_fail(self):
        self.sta = self.sta.replace("; Illegal Clocks ; 0 ; 0 ;", "; Illegal Clocks ; 1 ; 0 ;")
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])
