"""Exercise one-shot host probe guards with fake PCI tools, never real hardware."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


@unittest.skipUnless(hasattr(os, "geteuid") and os.geteuid() == 0 and Path("/proc").exists(),
                     "root Linux fixture required; PCI tools are mocked")
class ProbeTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.receipts = []
        self.attestations = []
        self.count = self.root / "writes"
        self.reads = self.root / "post-write-dpc-reads"
        shim = self.root / "setpci"
        shim.write_text('''#!/usr/bin/env python3
import os, pathlib, sys
assert sys.argv[1] == '-s'
port = sys.argv[2]
count = pathlib.Path(os.environ['MOCK_WRITES'])
reads = pathlib.Path(os.environ['MOCK_READS'])
for reg in sys.argv[3:]:
    if '=' in reg:
        assert port == '0003:01:00.0' and reg.lower() in ('104.l=00000000', '04.w=0006')
        value = int(count.read_text()) if count.exists() else 0
        count.write_text(str(value + 1))
    elif reg.lower() == '0.l':
        print('abcd16c3' if port == '0003:00:00.0' else '0ddb8086')
    elif reg.lower() == '270.l':
        print('0041001d')
    elif reg.lower() == '118.l':
        value = os.environ.get('MOCK_ECRC', '000001e0')
        if count.exists():
            value = os.environ.get('MOCK_ECRC_AFTER_WRITE', value)
        print(value)
    elif reg.lower() == '82.w':
        print('3105')
    elif reg.lower() == '278.w':
        value = 0
        if count.exists():
            value = (int(reads.read_text()) if reads.exists() else 0) + 1
            reads.write_text(str(value))
        print('1f09' if os.environ.get('MOCK_DELAYED_DPC') == '1' and value >= 2 else '1f00')
    elif port == '0003:01:00.0' and reg.lower() == '04.w':
        print('0006')
    else:
        assert port == '0003:00:00.0'
        print('00000000')
''')
        shim.chmod(0o700)
        dmesg = self.root / "dmesg"
        dmesg.write_text("#!/bin/sh\nprintf 'mock kernel log\\n'\n")
        dmesg.chmod(0o700)
        self.env = dict(os.environ, PATH=str(self.root) + os.pathsep + os.environ["PATH"],
                        MOCK_WRITES=str(self.count), MOCK_READS=str(self.reads))
        self.script = Path(__file__).with_name("endpoint_write_probe.sh")

    def tearDown(self):
        for path in self.attestations:
            path.unlink(missing_ok=True)
        for path in self.receipts:
            archive = Path(str(path) + ".tar.gz")
            if path.parent == Path("/tmp") and path.name.startswith("capcxl-write-probe."):
                shutil.rmtree(path, ignore_errors=True)
                archive.unlink(missing_ok=True)
        self.temp.cleanup()

    def run_probe(self, *args):
        result = subprocess.run(["bash", str(self.script), *args], env=self.env,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        for match in re.finditer(r"Archive: (/tmp/capcxl-write-probe\.[^\s]+)\.tar\.gz", result.stdout):
            self.receipts.append(Path(match[1]))
        return result

    def prepare(self, probe="aer"):
        result = self.run_probe("--prepare", probe)
        self.assertEqual(result.returncode, 0, result.stdout)
        path = Path(re.search(r"Attestation: (\S+)", result.stdout)[1])
        self.attestations.append(path)
        return path

    def test_attestation_allows_only_one_write(self):
        path = self.prepare()
        result = self.run_probe("--write", str(path))
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("non-posted configuration write", result.stdout)
        self.assertIn("device-side matched completion still required", result.stdout)
        self.assertFalse(path.exists())
        self.assertNotEqual(self.run_probe("--write", str(path)).returncode, 0)
        self.assertEqual(self.count.read_text(), "1")

    def test_command_probe_writes_back_exact_value_once(self):
        path = self.prepare("command")
        result = self.run_probe("--write", str(path))
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("04.W=0006", result.stdout)
        self.assertIn("exact-value command-register control", result.stdout)
        self.assertEqual(self.count.read_text(), "1")

    def test_rejects_unknown_probe(self):
        result = self.run_probe("--prepare", "unsafe")
        self.assertEqual(result.returncode, 2, result.stdout)
        self.assertFalse(self.count.exists())

    def test_delayed_dpc_stops_after_single_write(self):
        self.env["MOCK_DELAYED_DPC"] = "1"
        result = self.run_probe("--write", str(self.prepare()))
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertIn("STOP: delayed containment; no endpoint read", result.stdout)
        self.assertEqual(self.count.read_text(), "1")

    def test_ecrc_disabled_or_unreadable_blocks_prepare(self):
        for value in ("000001a0", "000000e0", "ffffffff", "FFFFFFFF", "", "garbage"):
            with self.subTest(value=value):
                self.env["MOCK_ECRC"] = value
                self.assertEqual(self.run_probe("--prepare", "command").returncode, 3)
                self.assertFalse(self.count.exists())

    def test_ecrc_changed_after_prepare_blocks_write(self):
        path = self.prepare("command")
        self.env["MOCK_ECRC"] = "000001a0"
        result = self.run_probe("--write", str(path))
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertFalse(self.count.exists())

    def test_ecrc_changed_after_write_fails_and_archives(self):
        self.env["MOCK_ECRC_AFTER_WRITE"] = "000001a0"
        result = self.run_probe("--write", str(self.prepare("command")))
        self.assertEqual(result.returncode, 3, result.stdout)
        self.assertEqual(self.count.read_text(), "1")
        self.assertIn("ECRC generation/checking must remain enabled", result.stdout)
        self.assertEqual(len(self.receipts), 1)
        self.assertIn("000001e0", (self.receipts[0] / "root-before.txt").read_text())
        self.assertIn("000001a0", (self.receipts[0] / "root-after.txt").read_text())


if __name__ == "__main__":
    unittest.main()
