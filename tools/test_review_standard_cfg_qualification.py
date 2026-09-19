import unittest
from review_standard_cfg_qualification import PROPERTIES, review


class QualificationTest(unittest.TestCase):
    def setUp(self):
        self.manifest = {"instances": [{"name": f"cfg_path_{index}", "clock_domain": "slow",
                                        "constraint_period_ns": "4.000"} for index in range(4)]}
        self.clocks = [{"instance": f"cfg_path_{index}", "register": f"r{i}",
                        "clock_domain": "slow", "constraint_period_ns": "4.000"}
                       for index in range(4) for i in range(32)]
        self.sta = "; Unconstrained Paths Summary ;\n" + "\n".join(
            f"; {prop} ; 0 ; 0 ;" for prop in sorted(PROPERTIES))

    def test_good(self):
        self.assertTrue(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_wrong_native_clock(self):
        self.clocks[0]["clock_domain"] = "hip"
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_only_jtag_not_native_evidence(self):
        for row in self.clocks:
            row.update(clock_domain="altera_reserved_tck", constraint_period_ns="62.500")
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_duplicate_register(self):
        self.clocks.append(self.clocks[0])
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_missing_summary(self):
        self.assertFalse(review(self.manifest, self.clocks, "")["passed"])

    def test_missing_or_duplicate_collector(self):
        self.assertFalse(review({"instances": []}, [], self.sta)["passed"])
        self.manifest["instances"].append(self.manifest["instances"][0])
        self.assertFalse(review(self.manifest, self.clocks, self.sta)["passed"])

    def test_unconstrained_or_repeated_summary(self):
        self.assertFalse(review(self.manifest, self.clocks,
                                self.sta.replace("; 0 ; 0 ;", "; 1 ; 0 ;", 1))["passed"])
        self.assertFalse(review(self.manifest, self.clocks, self.sta * 2)["passed"])


if __name__ == "__main__":
    unittest.main()
