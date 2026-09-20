"""Root Linux tests with mock PCI tools; no hardware access."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import tarfile
import unittest


@unittest.skipUnless(hasattr(os, "geteuid") and os.geteuid() == 0 and Path("/proc").exists(),
                     "root Linux fixture required; PCI tools are mocked")
class ReadControlTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.receipts = []
        shim = self.root / "setpci"
        shim.write_text('''#!/usr/bin/env python3
import os, pathlib, sys
port = sys.argv[2]
calls = pathlib.Path(os.environ['MOCK_CALLS'])
with calls.open('a') as stream:
    stream.write(' '.join(sys.argv[1:]) + '\\n')
for reg in sys.argv[3:]:
    assert '=' not in reg, 'Configuration writes forbidden'
    if port == '0003:01:00.0':
        assert reg in ('0.L', 'f00.L')
        print('ffffffff' if os.environ.get('MOCK_INVALID') else
              ('0ddb8086' if reg == '0.L' else '00000000'))
    elif reg == '0.L': print('abcd16c3')
    elif reg == '270.L': print('0041001d')
    elif reg == '118.L':
        value = os.environ.get('MOCK_ECRC', '000001e0')
        if '0003:01:00.0' in calls.read_text():
            value = os.environ.get('MOCK_ECRC_AFTER_READ', value)
        print(value)
    elif reg == '82.W': print('3105')
    elif reg == '278.W':
        health_reads = sum(line.endswith('278.W') for line in calls.read_text().splitlines())
        print('1f09' if os.environ.get('MOCK_DELAYED') and health_reads >= 3 else '1f00')
    else: print('00000000')
''')
        shim.chmod(0o700)
        dmesg = self.root / "dmesg"
        dmesg.write_text("#!/bin/sh\nprintf 'mock log\\n'\n")
        dmesg.chmod(0o700)
        self.calls = self.root / "calls"
        self.env = dict(os.environ, PATH=str(self.root) + os.pathsep + os.environ["PATH"],
                        MOCK_CALLS=str(self.calls))

    def tearDown(self):
        for path in self.receipts:
            if path.parent == Path("/tmp") and path.name.startswith("capcxl-read-control."):
                shutil.rmtree(path, ignore_errors=True)
                Path(str(path) + ".tar.gz").unlink(missing_ok=True)
        self.temp.cleanup()

    def run_probe(self, *args):
        result = subprocess.run(["bash", str(Path(__file__).with_name("endpoint_read_control.sh")),
                                 *args], env=self.env, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT)
        self.receipts.extend(Path(match) for match in re.findall(
            r"Archive: (/tmp/capcxl-read-control\.[^\s]+)\.tar\.gz", result.stdout))
        return result

    def test_whitelisted_reads(self):
        for offset in ("0.L", "f00.L"):
            result = self.run_probe(offset)
            self.assertEqual(result.returncode, 0, result.stdout)
            with tarfile.open(str(self.receipts[-1]) + ".tar.gz") as archive:
                log = archive.extractfile("./probe.log").read().decode()
                self.assertIn("PROBE_EXIT=0", log)
                self.assertIn("PASS: no DPC through guard interval", log)
        self.assertEqual(self.calls.read_text().count('-s 0003:01:00.0 '), 2)

    def test_write_or_other_offset_rejected_before_access(self):
        for offset in ("104.L=0", "104.L", "f00.L=0"):
            self.assertEqual(self.run_probe(offset).returncode, 2)
        self.assertFalse(self.calls.exists())

    def test_delayed_dpc_stops_after_one_read(self):
        self.env["MOCK_DELAYED"] = "1"
        result = self.run_probe("0.L")
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertIn("STOP: delayed containment", result.stdout)
        self.assertEqual(self.calls.read_text().count('-s 0003:01:00.0 '), 1)

    def test_invalid_data_not_success(self):
        self.env["MOCK_INVALID"] = "1"
        result = self.run_probe("0.L")
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertIn("STOP: invalid read value", result.stdout)

    def test_ecrc_disabled_or_unknown_blocks_endpoint_read(self):
        for value in ("000001a0", "000000e0", "ffffffff", "FFFFFFFF", "", "garbage"):
            with self.subTest(value=value):
                self.env["MOCK_ECRC"] = value
                self.assertEqual(self.run_probe("0.L").returncode, 3)
                self.assertNotIn("0003:01:00.0", self.calls.read_text())

    def test_ecrc_changed_after_read_fails_and_archives(self):
        self.env["MOCK_ECRC_AFTER_READ"] = "000001a0"
        result = self.run_probe("0.L")
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertIn("ECRC generation/checking must remain enabled", result.stdout)
        self.assertEqual(self.calls.read_text().count('-s 0003:01:00.0 '), 1)
        self.assertIn("000001e0", (self.receipts[-1] / "root-before.txt").read_text())
        self.assertIn("000001a0", (self.receipts[-1] / "root-after.txt").read_text())


if __name__ == "__main__":
    unittest.main()
