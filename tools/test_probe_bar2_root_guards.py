import json
import os
import pathlib
import subprocess
import tempfile
import unittest


@unittest.skipUnless(os.geteuid() == 0, "root Linux mock required")
class BarRootGuards(unittest.TestCase):
    def check(self, overrides, expected):
        with tempfile.TemporaryDirectory(prefix="capcxl-bar-root-mock-") as folder:
            path = pathlib.Path(folder)
            values = {"0.L": "abcd16c3", "270.L": "2b41001d",
                      "278.W": "1f00", "82.W": "3105",
                      "104.L": "00000000", "110.L": "00000000",
                      "130.L": "00000000"}
            values.update(overrides)
            config = path / "values.json"
            config.write_text(json.dumps(values))
            log = path / "access.log"
            mock = path / "setpci"
            mock.write_text("#!/usr/bin/env python3\nimport json,os,sys\n"
                            "with open(os.environ['ACCESS'], 'a') as f: f.write(' '.join(sys.argv[1:])+'\\n')\n"
                            "assert sys.argv[1:3] == ['-s','0003:00:00.0']\n"
                            "assert len(sys.argv)==4 and '=' not in sys.argv[3]\n"
                            "with open(os.environ['VALUES']) as f: print(json.load(f)[sys.argv[3]])\n")
            mock.chmod(0o755)
            env = dict(os.environ, PATH=str(path) + ":" + os.environ["PATH"],
                       VALUES=str(config), ACCESS=str(log))
            script = pathlib.Path(__file__).with_name("probe_bar2_config.sh")
            result = subprocess.run(["bash", str(script), "--check-root"],
                                    env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode == 0, expected, result.stderr)
            self.assertNotIn("=", log.read_text())

    def test_healthy(self):
        self.check({}, True)

    def test_dpc_without_aer(self):
        self.check({"278.W": "1f09"}, False)

    def test_inactive_link_without_aer(self):
        self.check({"82.W": "1015"}, False)

    def test_gen5_x8_without_aer(self):
        self.check({"82.W": "3085"}, False)

    def test_completion_timeout(self):
        self.check({"104.L": "00004000"}, False)

    def test_wrong_root(self):
        self.check({"0.L": "12345678"}, False)


if __name__ == "__main__":
    unittest.main()
