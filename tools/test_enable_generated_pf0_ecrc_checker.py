#!/usr/bin/env python3

import subprocess
import sys
import tempfile
import unittest
import shutil
from pathlib import Path

from enable_generated_pf0_ecrc_checker import (
    BASE_AER_DERIVED_PARAM,
    BASE_AER_FALSE,
    BASE_AER_TRUE,
    BASE_AER_USER_PARAM,
    DERIVED_PARAM,
    FALSE_DERIVED,
    TRUE_DERIVED,
    USER_PARAM,
)


SCRIPT = Path(__file__).with_name("enable_generated_pf0_ecrc_checker.py")


def populate_tree(root: Path, user_copies: int = 2) -> None:
    qgsynthc_base_user = "".join(
        f"<parameter><name>{BASE_AER_USER_PARAM}</name><value>0</value></parameter>"
        for _ in range(2)
    )
    qgsynthc_base_derived = "".join(
        f"<parameter><name>{BASE_AER_DERIVED_PARAM}</name><value>{BASE_AER_FALSE}</value></parameter>"
        for _ in range(2)
    )
    qgsynthc_user = "".join(
        f"<parameter><name>{USER_PARAM}</name><value>0</value></parameter>"
        for _ in range(user_copies)
    )
    qgsynthc_derived = "".join(
        f"<parameter><name>{DERIVED_PARAM}</name><value>{FALSE_DERIVED}</value></parameter>"
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.qgsynthc").write_text(
        f"<root>{qgsynthc_base_user}{qgsynthc_base_derived}"
        f"{qgsynthc_user}{qgsynthc_derived}</root>"
    )

    sopcinfo_base_user = "".join(
        f'<parameter name="{BASE_AER_USER_PARAM}"><type>INTEGER</type><value>0</value></parameter>'
        for _ in range(2)
    )
    sopcinfo_base_derived = "".join(
        f'<parameter\n name="{BASE_AER_DERIVED_PARAM}"><type>STRING</type><value>{BASE_AER_FALSE}</value></parameter>'
        for _ in range(2)
    )
    sopcinfo_user = "".join(
        f'<parameter name="{USER_PARAM}"><type>INTEGER</type><value>0</value></parameter>'
        for _ in range(2)
    )
    sopcinfo_derived = "".join(
        f'<parameter\n name="{DERIVED_PARAM}"><type>STRING</type><value>{FALSE_DERIVED}</value></parameter>'
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.sopcinfo").write_text(
        f"<root>{sopcinfo_base_user}{sopcinfo_base_derived}"
        f"{sopcinfo_user}{sopcinfo_derived}</root>"
    )

    xml_base_user = "".join(
        f'<parameter name="{BASE_AER_USER_PARAM}" value="0" />' for _ in range(2)
    )
    xml_base_derived = "".join(
        f'<parameter name="{BASE_AER_DERIVED_PARAM}" value="{BASE_AER_FALSE}" />'
        for _ in range(2)
    )
    xml_user = "".join(
        f'<parameter name="{USER_PARAM}" value="0" />' for _ in range(2)
    )
    xml_derived = "".join(
        f'<parameter name="{DERIVED_PARAM}" value="{FALSE_DERIVED}" />'
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.xml").write_text(
        f"<root>{xml_base_user}{xml_base_derived}{xml_user}{xml_derived}</root>"
    )

    ast = (
        root
        / "intel_rtile_cxl_ast_2331"
        / "synth"
        / "cxl_t3_2slice_intel_rtile_cxl_ast_2331_test.sv"
    )
    ast.parent.mkdir(parents=True)
    ast.write_text(
        f'{BASE_AER_DERIVED_PARAM} = "{BASE_AER_FALSE}",\n'
        f'{DERIVED_PARAM}                                                                           '
        f'= "{FALSE_DERIVED}",\n'
    )
    stale_ast = ast.with_name(
        "cxl_t3_2slice_intel_rtile_cxl_ast_2331_stale.sv"
    )
    stale_ast.write_text(ast.read_text())

    wrapper = root / "intel_rtile_cxl_top_1160" / "synth" / "rtile_cxl_ip.v"
    wrapper.parent.mkdir(parents=True)
    wrapper.write_text(
        f"{ast.stem} #(\n"
        f'parameter {BASE_AER_DERIVED_PARAM} = "{BASE_AER_FALSE}";\n'
        f'if ({BASE_AER_DERIVED_PARAM} != "{BASE_AER_FALSE}") begin end\n'
        f'.{BASE_AER_DERIVED_PARAM} ("{BASE_AER_FALSE}"),\n'
        f'parameter {DERIVED_PARAM} = "{FALSE_DERIVED}";\n'
        f'if ({DERIVED_PARAM} != "{FALSE_DERIVED}") begin end\n'
        f'.{DERIVED_PARAM} ("{FALSE_DERIVED}"),\n'
    )

    soft = root / "intel_rtile_cxl_top_1160" / "synth"
    for name in (
        "cxl_io_cfg.sv",
        "cxl_io_straps.sv",
        "cxl_io_gti.sv",
        "cxl_io_gtiqc.sv",
        "cxl_io_pcfgwrite_rdl.sv",
        "cxl_io_rx_avst_parser.sv",
        "cxl_io_top.sv",
    ):
        (soft / name).write_text(f"encrypted fixture for {name}\n")


class GeneratedEcrcCheckerTest(unittest.TestCase):
    def test_update_then_check_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root)
            baseline = root.with_name(root.name + "-baseline")
            self.addCleanup(shutil.rmtree, baseline, True)
            shutil.copytree(root, baseline)

            update = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    "--acknowledge-ast-only",
                    "--baseline-generated-dir",
                    str(baseline),
                    str(root),
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 0, update.stderr)
            self.assertIn(TRUE_DERIVED, (root / "cxl_t3_2slice.qgsynthc").read_text())
            self.assertIn(f"<value>1</value>", (root / "cxl_t3_2slice.sopcinfo").read_text())
            self.assertIn(f'value="1"', (root / "cxl_t3_2slice.xml").read_text())
            ast = root / "intel_rtile_cxl_ast_2331" / "synth" / (
                "cxl_t3_2slice_intel_rtile_cxl_ast_2331_test.sv"
            )
            stale_ast = ast.with_name(
                "cxl_t3_2slice_intel_rtile_cxl_ast_2331_stale.sv"
            )
            wrapper = next(root.glob("intel_rtile_cxl_top_*/synth/rtile_cxl_ip.v"))
            self.assertIn(BASE_AER_FALSE, ast.read_text())
            self.assertIn(FALSE_DERIVED, ast.read_text())
            self.assertIn(BASE_AER_FALSE, stale_ast.read_text())
            self.assertIn(FALSE_DERIVED, stale_ast.read_text())
            self.assertEqual(wrapper.read_text().count(f'"{BASE_AER_TRUE}"'), 3)
            self.assertEqual(wrapper.read_text().count(f'"{TRUE_DERIVED}"'), 3)

            check = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    "--check",
                    "--baseline-generated-dir",
                    str(baseline),
                    str(root),
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(check.returncode, 0, check.stderr)
            self.assertIn("AST-only diagnostic contract is consistent", check.stdout)

    def test_update_requires_explicit_ast_only_acknowledgement(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root)

            update = subprocess.run(
                [sys.executable, str(SCRIPT), str(root)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 2)
            self.assertIn("refusing AST-only ECRC mutation", update.stderr)

    def test_check_reports_pending_without_writing(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root)
            before = (root / "cxl_t3_2slice.qgsynthc").read_text()

            check = subprocess.run(
                [sys.executable, str(SCRIPT), "--check", str(root)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(check.returncode, 1, check.stderr)
            self.assertIn("would update", check.stdout)
            self.assertEqual(before, (root / "cxl_t3_2slice.qgsynthc").read_text())

    def test_unexpected_parameter_count_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root, user_copies=1)

            update = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    "--acknowledge-ast-only",
                    "--baseline-generated-dir",
                    str(root),
                    str(root),
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 2)
            self.assertIn("expected 2 values", update.stderr)

    def test_soft_contract_change_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root)
            baseline = root.with_name(root.name + "-baseline")
            self.addCleanup(shutil.rmtree, baseline, True)
            shutil.copytree(root, baseline)
            soft = root / "intel_rtile_cxl_top_1160" / "synth"
            (soft / "cxl_io_gtiqc.sv").write_text("different parser\n")

            update = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    "--acknowledge-ast-only",
                    "--baseline-generated-dir",
                    str(baseline),
                    str(root),
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 2)
            self.assertIn("unexpected soft CXL.io change", update.stderr)


if __name__ == "__main__":
    unittest.main()
