#!/usr/bin/env python3

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from enable_generated_pf0_ecrc_checker import (
    AST_FILE,
    DERIVED_PARAM,
    FALSE_DERIVED,
    TRUE_DERIVED,
    USER_PARAM,
)


SCRIPT = Path(__file__).with_name("enable_generated_pf0_ecrc_checker.py")


def populate_tree(root: Path, user_copies: int = 2) -> None:
    qgsynthc_user = "".join(
        f"<parameter><name>{USER_PARAM}</name><value>0</value></parameter>"
        for _ in range(user_copies)
    )
    qgsynthc_derived = "".join(
        f"<parameter><name>{DERIVED_PARAM}</name><value>{FALSE_DERIVED}</value></parameter>"
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.qgsynthc").write_text(
        f"<root>{qgsynthc_user}{qgsynthc_derived}</root>"
    )

    sopcinfo_user = "".join(
        f'<parameter name="{USER_PARAM}"><type>INTEGER</type><value>0</value></parameter>'
        for _ in range(2)
    )
    sopcinfo_derived = "".join(
        f'<parameter name="{DERIVED_PARAM}"><type>STRING</type><value>{FALSE_DERIVED}</value></parameter>'
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.sopcinfo").write_text(
        f"<root>{sopcinfo_user}{sopcinfo_derived}</root>"
    )

    xml_user = "".join(
        f'<parameter name="{USER_PARAM}" value="0" />' for _ in range(2)
    )
    xml_derived = "".join(
        f'<parameter name="{DERIVED_PARAM}" value="{FALSE_DERIVED}" />'
        for _ in range(2)
    )
    (root / "cxl_t3_2slice.xml").write_text(
        f"<root>{xml_user}{xml_derived}</root>"
    )

    ast = root / AST_FILE
    ast.parent.mkdir(parents=True)
    ast.write_text(
        f'{DERIVED_PARAM}                                                                           '
        f'= "{FALSE_DERIVED}",\n'
    )


class GeneratedEcrcCheckerTest(unittest.TestCase):
    def test_update_then_check_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            populate_tree(root)

            update = subprocess.run(
                [sys.executable, str(SCRIPT), str(root)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 0, update.stderr)
            self.assertIn(TRUE_DERIVED, (root / "cxl_t3_2slice.qgsynthc").read_text())
            self.assertIn(f"<value>1</value>", (root / "cxl_t3_2slice.sopcinfo").read_text())
            self.assertIn(f'value="1"', (root / "cxl_t3_2slice.xml").read_text())
            self.assertIn(TRUE_DERIVED, (root / AST_FILE).read_text())

            check = subprocess.run(
                [sys.executable, str(SCRIPT), "--check", str(root)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(check.returncode, 0, check.stderr)
            self.assertIn("contract is consistent", check.stdout)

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
                [sys.executable, str(SCRIPT), str(root)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(update.returncode, 2)
            self.assertIn("expected 2 values", update.stderr)


if __name__ == "__main__":
    unittest.main()
