import os
import pathlib
import shutil
import struct
import subprocess
import tempfile
import unittest


@unittest.skipUnless(os.geteuid() == 0 and shutil.which("cc"), "root Linux fixture required")
class ScratchGuards(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="capcxl-scratch-mock-")
        self.addCleanup(self.temp.cleanup)
        self.path = pathlib.Path(self.temp.name)
        self.ep = self.path / "endpoint"
        self.ep.mkdir()
        self.root = self.path / "root-config"
        root = bytearray(4096)
        struct.pack_into("<I", root, 0, 0xabcd16c3)
        struct.pack_into("<I", root, 0x270, 0x2b41001d)
        struct.pack_into("<H", root, 0x278, 0x1f00)
        struct.pack_into("<H", root, 0x82, 0x3105)
        self.root.write_bytes(root)
        config = bytearray(4096)
        struct.pack_into("<I", config, 0, 0x0ddb8086)
        struct.pack_into("<H", config, 4, 2)
        (self.ep / "config").write_bytes(config)
        self.resource(0x1000, 0x2fff, 0x100200)
        (self.ep / "resource2").write_bytes(bytes(8192))
        self.binary = self.path / "probe"
        source = pathlib.Path(__file__).with_name("bar_scratch_test.c")
        subprocess.run(["cc", "-O2", "-Wall", "-Wextra", "-Werror",
                        '-DEP="' + str(self.ep) + '"',
                        '-DROOT="' + str(self.root) + '"',
                        str(source), "-o", str(self.binary)], check=True)

    def resource(self, start, end, flags):
        (self.ep / "resource").write_text("0 0 0\n0 0 0\n" +
                                         f"{start:x} {end:x} {flags:x}\n")

    def stopped(self, message):
        before = (self.ep / "resource2").read_bytes()
        result = subprocess.run([str(self.binary), "1"], capture_output=True, text=True)
        self.assertEqual(result.returncode, 3, result.stderr)
        self.assertIn(message, result.stderr)
        self.assertEqual(before, (self.ep / "resource2").read_bytes())

    def test_no_assigned_bar(self):
        self.resource(0, 0, 0)
        self.stopped("not an assigned")

    def test_disabled_resource(self):
        self.resource(0x1000, 0x2fff, 0x10000200)
        self.stopped("not an assigned")

    def test_decode_disabled(self):
        cfg = bytearray((self.ep / "config").read_bytes())
        struct.pack_into("<H", cfg, 4, 0)
        (self.ep / "config").write_bytes(cfg)
        self.stopped("memory decode disabled")

    def test_dpc_stops_before_endpoint_access(self):
        root = bytearray(self.root.read_bytes())
        struct.pack_into("<H", root, 0x278, 0x1f09)
        self.root.write_bytes(root)
        (self.ep / "config").unlink()
        self.stopped("root error")

    def test_aer_stops_before_endpoint_access(self):
        root = bytearray(self.root.read_bytes())
        struct.pack_into("<I", root, 0x104, 0x4000)
        self.root.write_bytes(root)
        (self.ep / "config").unlink()
        self.stopped("root error")

    def test_abi_missing_means_no_writes(self):
        self.stopped("scratch ABI not present")

    def test_bound_driver_means_no_writes(self):
        (self.ep / "driver").mkdir()
        self.stopped("driver bound")

    def test_invalid_batch_count(self):
        for value in ["0", "16385", "abc", "-1"]:
            result = subprocess.run([str(self.binary), value], capture_output=True)
            self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
