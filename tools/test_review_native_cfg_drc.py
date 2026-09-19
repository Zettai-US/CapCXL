import unittest
from review_native_cfg_drc import review


class DRCTest(unittest.TestCase):
    fit = "; Ignored Assignments ;\n; Name ; Ignored Entity ; Ignored From ; Ignored To ; Ignored Value ; Ignored Source ;\n; Location ; ; ; pin ; value ; QIP ;\n+---+\n"
    sta = "; Design Assistant (Signoff) Results - 1 of 85 Rules Failed ;\n; Rule ; Severity ; Violations ; Waived ; Tags ;\n; CDC-50001 ; High ; 1,341 ; 0 ; sync ;\n+---+\n"

    def test_drc_failure_remains_failure(self):
        r = review(self.fit, self.fit, self.sta, self.sta)
        self.assertFalse(r["clean_drc"])
        self.assertFalse(r["new_waivers_added"])
        self.assertEqual(r["rule_changes"], [])

    def test_source_label_change_is_not_new_assignment(self):
        r = review(self.fit, self.fit.replace("QIP", "QSF"), self.sta, self.sta)
        self.assertEqual(r["ignored_assignments"]["added"], [])

    def test_new_assignment_and_waiver_reported(self):
        r = review(self.fit, self.fit.replace("pin", "new_pin"), self.sta,
                   self.sta.replace("1,341 ; 0", "1,341 ; 1"))
        self.assertEqual(len(r["ignored_assignments"]["added"]), 1)
        self.assertTrue(r["new_waivers_added"])

    def test_missing_section_fails_closed(self):
        with self.assertRaises(ValueError):
            review(self.fit, "", self.sta, self.sta)
