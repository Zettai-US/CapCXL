#!/usr/bin/env python3
"""Structural contract for the CapCXL malloc ABI + CEU metadata table."""

import os
import pathlib
import re
import shutil
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
PKG = ROOT / "rtl" / "capcxl_pkg.sv"
CEU = ROOT / "rtl" / "capability_extension_unit.sv"
INTERNAL_HDR = ROOT / "sw" / "runtime" / "capcxl_internal.h"
MAKEFILE = ROOT / "sw" / "runtime" / "Makefile"
MALLOC_C = ROOT / "sw" / "runtime" / "capcxl_malloc.c"
TB = ROOT / "rtl" / "tb" / "tb_capcxl_ceu_meta.sv"
BUILD = ROOT / "build" / "capcxl-runtime"

MMIO_META_OFFSETS = {
    "PAGE": 0x0300,
    "BASE": 0x0308,
    "BOUND": 0x0310,
    "CTRL": 0x0318,
    "CFG": 0x0320,
}

ABI_SYMBOLS = [
    "malloc", "calloc", "realloc", "free", "aligned_alloc",
    "posix_memalign", "memalign", "valloc", "pvalloc",
    "malloc_usable_size",
]


class PkgContract(unittest.TestCase):
    def setUp(self):
        self.text = PKG.read_text()

    def test_shadow_file_is_64_token_indexed(self):
        self.assertIn("localparam int SHADOW_REG_COUNT  = 64;", self.text)

    def test_meta_table_parameters(self):
        self.assertIn("localparam int META_TABLE_DEPTH  = 4096;", self.text)
        self.assertIn("META_IDX_WIDTH", self.text)

    def test_meta_mmio_offsets(self):
        for suffix, off in MMIO_META_OFFSETS.items():
            pat = rf"MMIO_META_{suffix}\s*=\s*32'h0000_{off:04x};"
            self.assertRegex(self.text, pat)

    def test_meta_entry_type(self):
        self.assertIn("meta_entry_t", self.text)
        self.assertIn("page_base", self.text)


class RuntimeContract(unittest.TestCase):
    def test_header_mirrors_mmio_offsets(self):
        text = INTERNAL_HDR.read_text()
        for suffix, off in MMIO_META_OFFSETS.items():
            pat = rf"CAPCXL_MMIO_META_{suffix}\s+0x{off:04x}u"
            self.assertRegex(text, pat)

    def test_malloc_engine_exists(self):
        self.assertTrue(MALLOC_C.exists(), "capcxl_malloc.c missing")

    def test_makefile_targets(self):
        text = MAKEFILE.read_text()
        self.assertIn("libcapcxl_malloc.so", text)
        self.assertIn("test_capcxl_malloc", text)

    def test_abi_symbols_exported(self):
        make = subprocess.run(
            ["make", "-C", str(ROOT / "sw" / "runtime"),
             str(BUILD / "libcapcxl_malloc.so")],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        self.assertEqual(make.returncode, 0, make.stdout)
        nm = shutil.which("nm")
        self.assertIsNotNone(nm)
        out = subprocess.run(
            [nm, "-D", "--defined-only", str(BUILD / "libcapcxl_malloc.so")],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        self.assertEqual(out.returncode, 0, out.stdout)
        symbols = {line.split()[-1] for line in out.stdout.splitlines()}
        for sym in ABI_SYMBOLS:
            self.assertIn(sym, symbols, f"{sym} not exported")


class CeuContract(unittest.TestCase):
    def setUp(self):
        self.text = CEU.read_text()

    def test_shadow_lookup_is_token_indexed(self):
        self.assertIn("shadow_reg_file[s1_token]", self.text)
        # The old CAM iterated entries matching on token; the reset
        # loop legitimately iterates SHADOW_REG_COUNT, so ban the CAM's
        # match expression specifically.
        self.assertNotIn("shadow_reg_file[i].token == s1_token", self.text)

    def test_meta_table_present(self):
        # Implemented as parallel 64-bit word arrays (Verilator 5.028
        # cannot compile NBAs to wide-struct arrays; this is also the
        # BRAM-friendly shape).
        self.assertIn("meta_ctrl      [META_TABLE_DEPTH]", self.text)
        self.assertIn("meta_obj_base  [META_TABLE_DEPTH]", self.text)
        self.assertIn("tag_miss_pass", self.text)

    def test_meta_doorbells_wired(self):
        for suffix in MMIO_META_OFFSETS:
            self.assertIn(f"MMIO_META_{suffix}", self.text)

    def test_testbench_exists(self):
        self.assertTrue(TB.exists(), "tb_capcxl_ceu_meta.sv missing")

    def test_testbench_passes(self):
        verilator = shutil.which("verilator")
        self.assertIsNotNone(verilator, "verilator is required")
        build_dir = pathlib.Path("/tmp/capcxl-ceu-meta-test")
        env = os.environ.copy()
        env["CCACHE_DISABLE"] = "1"
        result = subprocess.run(
            [verilator, "--binary", "--timing", "-Wall", "-Wno-fatal",
             "--Mdir", str(build_dir), "--top-module", "tb_capcxl_ceu_meta",
             str(ROOT / "rtl" / "capcxl_pkg.sv"), str(CEU), str(TB)],
            cwd=ROOT, env=env, text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        sim = subprocess.run(
            [str(build_dir / "Vtb_capcxl_ceu_meta")],
            cwd=ROOT, text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        self.assertEqual(sim.returncode, 0, sim.stdout)
        self.assertIn("PASS: capcxl_ceu_meta", sim.stdout)


if __name__ == "__main__":
    unittest.main()
