#!/usr/bin/env python3
"""Integrity checks for the isolated SAT characterization workflow."""

import argparse
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from bench_capcxl_core import ROOT
from characterize_capcxl_sat import (SOURCES, SCRIPTS, read_checks, read_final_resources,
                                    read_resources, read_retained_entries, read_timing,
                                    run_stage, verify_resume)


class CharacterizationTest(unittest.TestCase):
    def test_timing_parses_negative_slack_as_a_measurement(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "timing.tsv"
            path.write_text("corner\tcheck\tslack_ns\tfrom\tto\thas_violation\nslow\tsetup\t-0.125\ta\tb\t1\n")
            self.assertEqual(read_timing(path)[0]["slack_ns"], -0.125)

    def test_reject_missing_duplicate_and_nonfinite_timing(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "timing.tsv"
            header = "corner\tcheck\tslack_ns\tfrom\tto\thas_violation\n"
            for text in ["", "slow\thold\t0.1\ta\tb\t0\n", "slow\tsetup\tnan\ta\tb\t0\n",
                         "slow\tsetup\t0.1\ta\tb\t0\n" * 2]:
                path.write_text(header + text)
                with self.assertRaises(ValueError):
                    read_timing(path)

    def test_rounded_zero_does_not_hide_a_violation(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "timing.tsv"
            path.write_text("corner\tcheck\tslack_ns\tfrom\tto\thas_violation\n"
                            "slow\tsetup\t-0.000\ta\tb\t1\n")
            self.assertTrue(read_timing(path)[0]["has_violation"])

    @patch("characterize_capcxl_sat.execute")
    def test_zero_exit_without_completion_is_failure(self, execute):
        execute.return_value = (0, "Error: fitter failed", 1.0)
        with self.assertRaises(RuntimeError):
            run_stage([], Path("/tmp"), "fit", 10, "CAPCXL_FIT_COMPLETE")

    def test_resume_rejects_changed_fit_inputs_but_accepts_new_reporting(self):
        hashes = {source: "expected" for source in SOURCES + SCRIPTS}
        report = {"device": "device", "period_ns": 4.0, "jobs": 4,
                  "requested_runs": [["full_sat", 5]], "results": [],
                  "source_sha256": dict(hashes)}
        args = argparse.Namespace(device="device", period_ns=4.0, jobs=4,
                                  seeds=[5], variants=["full_sat"])
        report["source_sha256"][SCRIPTS[1]] = "old-reporting-script"
        verify_resume(report, args, hashes)
        report["source_sha256"][SOURCES[2]] = "different-RTL"
        with self.assertRaises(ValueError):
            verify_resume(report, args, hashes)

    def test_resume_rejects_clock_mismatch(self):
        hashes = {source: "expected" for source in SOURCES + SCRIPTS}
        report = {"device": "device", "period_ns": 2.0, "jobs": 4,
                  "requested_runs": [["full_sat", 5]], "results": [],
                  "source_sha256": hashes}
        args = argparse.Namespace(device="device", period_ns=4.0, jobs=4,
                                  seeds=[5], variants=["full_sat"])
        with self.assertRaises(ValueError):
            verify_resume(report, args, hashes)

    def test_constraints_exclude_only_exterior_not_internal_paths(self):
        text = (ROOT / SCRIPTS[0]).read_text()
        exceptions = [line.strip() for line in text.splitlines() if "set_false_path" in line]
        self.assertEqual(exceptions, [
            "puts $sdc {set_false_path -from [remove_from_collection [all_inputs] [get_ports clk]]}",
            "puts $sdc {set_false_path -to [all_outputs]}"])
        self.assertIn("derive_clock_uncertainty", text)
        self.assertNotIn("execute_module -tool asm", text)
        self.assertNotIn("execute_flow -compile", text)

    def test_resources_do_not_confuse_needed_and_placed_alms(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "resources.tsv"
            panel = "Fitter||Place Stage||Fitter Resource Usage Summary"
            path.write_text(
                f"{panel}\tLogic utilization (ALMs needed / total ALMs on device)\t1,200 / 782,400\n"
                f"{panel}\t[A] ALMs used in final placement [=a+b+c+d]\t1,500 / 782,400\n"
                f"{panel}\tDedicated logic registers\t2,000\n")
            self.assertEqual(read_resources(path)[panel],
                             {"alms_needed": 1200, "alms_placed": 1500, "registers": 2000})
            path.write_text("")
            with self.assertRaises(ValueError):
                read_resources(path)

    def test_report_analyzes_collections_and_checks_register_coverage(self):
        text = (ROOT / SCRIPTS[1]).read_text()
        self.assertIn("foreach_in_collection condition [get_available_operating_conditions]", text)
        self.assertIn("if {[dict size $entries] != 256}", text)
        self.assertIn("{setup hold recovery removal}", text)
        self.assertIn("-include {no_clock multiple_clock loops uncertainty}", text)

    def test_final_resources_ignore_stale_placement_stage_counts(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "resources.tsv"
            path.write_text(
                "Fitter||Place Stage||Fitter Resource Usage Summary\tDedicated logic registers\t60298\n" +
                "".join("Fitter||Fitter Summary\t" + key + "\t" + value + "\n" for key, value in [
                    ("Logic utilization (in ALMs)", "53,290 / 782,400 ( 7 % )"),
                    ("Total dedicated logic registers", "87975"),
                    ("Total block memory bits", "0"), ("Total RAM Blocks", "0"),
                    ("Total DSP Blocks", "0")]))
            self.assertEqual(read_final_resources(path)["registers"], 87975)

    def test_duplicate_registers_cannot_disguise_missing_entries(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "entries.tsv"
            header = "index\tregister_copies\n"
            path.write_text(header + "".join(f"{index}\t2\n" for index in range(256)))
            self.assertEqual(read_retained_entries(path)["distinct_entries"], 256)
            path.write_text(header + "".join(f"{index}\t2\n" for index in range(128)))
            with self.assertRaises(ValueError):
                read_retained_entries(path)

    def test_missing_or_nonzero_constraint_coverage_fails(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "checks.tsv"
            path.write_text("")
            with self.assertRaises(ValueError):
                read_checks(path)
            contents = "Timing Analyzer GUI||CapCXL Fmax slow\t252.78 MHz\t252.78 MHz\tcore_clk\n"
            contents += "CapCXL Pulse slow\tSlack\tClock\nCapCXL Pulse slow\t1.5\tcore_clk\n"
            contents += "".join(f"CapCXL Checks||Summary\t{check}\t0\n"
                                for check in ("no_clock", "multiple_clock", "loops", "uncertainty"))
            contents += "".join(f"CapCXL Unconstrained||Summary\t{check}\t0\t0\n" for check in (
                "Illegal Clocks", "Unconstrained Clocks", "Unconstrained Input Ports",
                "Paths from Unconstrained Input Ports (Pairs-Only)", "Unconstrained Output Ports",
                "Paths to Unconstrained Output Ports (Pairs-Only)"))
            path.write_text(contents)
            self.assertEqual(read_checks(path)["restricted_fmax_mhz"]["slow"], 252.78)
            path.write_text(contents.replace("no_clock\t0", "no_clock\t1"))
            with self.assertRaises(ValueError):
                read_checks(path)


if __name__ == "__main__":
    unittest.main()
