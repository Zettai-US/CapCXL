"""Exercise the reversible hardware experiment with no PCIe hardware access."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


@unittest.skipUnless(os.geteuid() == 0, "control script requires root")
class EcrcControlTest(unittest.TestCase):
    def run_control(self, failure="", child_code=0):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source = Path(__file__).with_name("endpoint_ecrc_write_control.sh")
            shutil.copy(source, root / source.name)
            (root / "state").write_text("000001e0")
            (root / "endpoint_write_probe.sh").write_text(
                '#!/bin/bash\nif [[ $1 == --prepare ]]; then\n'
                ' p=$(mktemp /tmp/capcxl-write-attest.XXXXXX)\n'
                ' echo "Attestation: $p (mock)"\n'
                'else\n rm -f -- "$2"\n exit "$CHILD_CODE"\nfi\n')
            pci = root / "setpci"
            pci.write_text('''#!/bin/bash
echo "${*: -1}" >> "$MOCK_ROOT/calls"
arg=${*: -1}
case $arg in
0.L) echo abcd16c3;;
100.L) echo 14820001;;
270.L) echo 2b41001d;;
278.W) echo 1f00;;
82.W) echo 3105;;
118.L)
 if [[ $FAILURE == restore-read && -f $MOCK_ROOT/restored ]]; then exit 1; fi
 cat "$MOCK_ROOT/state";;
118.L=00000000:00000040)
 echo 000001a0 > "$MOCK_ROOT/state"
 [[ $FAILURE != disable-write ]];;
118.L=00000040:00000040)
 echo 000001e0 > "$MOCK_ROOT/state"
 touch "$MOCK_ROOT/restored";;
*) echo 00000000;;
esac
''')
            pci.chmod(0o755)
            env = dict(os.environ, PATH=f"{root}:{os.environ['PATH']}",
                       MOCK_ROOT=folder, FAILURE=failure, CHILD_CODE=str(child_code))
            result = subprocess.run(["bash", str(root / source.name)], env=env,
                                    text=True, capture_output=True, timeout=10)
            self.assertEqual((root / "state").read_text().strip(), "000001e0")
            calls = (root / "calls").read_text().splitlines()
            self.assertEqual(calls.count("118.L=00000040:00000040"), 1)
            self.assertFalse(any("276.W=" in call or "278.W=" in call for call in calls))
            self.assertIn("Archive:", result.stdout)
            for line in result.stdout.splitlines():
                if line.startswith("Archive: /tmp/capcxl-ecrc-control."):
                    archive = Path(line.split(": ", 1)[1])
                    archive.unlink()
                    shutil.rmtree(str(archive).removesuffix(".tar.gz"))
            return result

    def test_success_restores(self):
        self.assertEqual(self.run_control().returncode, 0)

    def test_child_failure_restores(self):
        self.assertEqual(self.run_control(child_code=3).returncode, 3)

    def test_uncertain_disable_write_restores(self):
        self.assertNotEqual(self.run_control(failure="disable-write").returncode, 0)

    def test_restore_read_failure_still_archives(self):
        result = self.run_control(failure="restore-read")
        self.assertEqual(result.returncode, 4)
        self.assertIn("RESTORE FAILED", result.stdout)


if __name__ == "__main__":
    unittest.main()
