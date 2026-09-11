# CapCXL malloc ABI With CHERI Metadata Reservation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a malloc-ABI-compliant allocator over a CXL HDM arena whose live tagged allocations have bounds/token/permission metadata reserved in a new 4096-entry CEU hardware tag table, with the shadow file fixed to 64 token-indexed entries.

**Architecture:** `capcxl_malloc.c` implements the full libc allocation surface over size-class free lists and page-granular blocks carved from a devdax (or anonymous fallback) arena; each allocation carries a 32-byte header outside the returned bounds. Tagged objects (default: malloc'd blocks ≥ `CAPCXL_TAG_MIN`, each owning dedicated 4KB pages) are programmed into the CEU via new MMIO doorbells before the pointer is handed out and cleared before reuse. The CEU shadow register file becomes token-indexed with `SHADOW_REG_COUNT = 64` (entry address = token, killing the 16-slot collision bug), and a 4096-entry PA-hash-indexed metadata table gates accesses in the stage-2 pipeline with configurable miss fall-through.

**Tech Stack:** C11 (glibc, pthread), Python `unittest`, SystemVerilog, Verilator `--binary --timing`, Quartus analysis-and-elaboration.

**Spec:** `docs/superpowers/specs/2026-09-11-capcxl-malloc-abi-cheri-metadata-design.md`

**Shared conventions (used verbatim across tasks):**

- Tag-table hash, identical in RTL, runtime, and tests:
  `idx = (page_number[11:0]) ^ (page_number[23:12]) ^ (page_number[35:24])`
  where `page_number = addr >> 12` (4KB pages). Equivalently in C:
  `((a >> 12) ^ (a >> 24) ^ (a >> 36)) & 0xfff`.
- `MMIO_META_CTRL` word: `[11:0] idx | [15] valid | [18:16] perms | [29:24] token`.
- Allocation header: 32 bytes `{u32 magic, u32 flags, u64 size, u32 npages, u32 rsv}`;
  flags: `bit0 HDR_TAGGED`, `[15:4]` meta idx, `[21:16]` lam.
  Returned pointer = chunk base + 32 (still 16B-aligned).
- Test/bring-up env: `CAPCXL_MMIO=<file>` makes the runtime treat a regular
  file as the CEU BAR (doorbell traffic becomes observable); `CAPCXL_FAKE_HDM=1`
  lets the fallback arena be tagged.

---

### Task 1: Add the structural contract test (failing)

**Files:**
- Create: `tools/test_capcxl_malloc_contract.py`

- [x] **Step 1: Write the failing structural test**

```python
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
        self.assertNotIn("for (int i = 0; i < SHADOW_REG_COUNT; i++)", self.text)

    def test_meta_table_present(self):
        self.assertIn("meta_entry_t meta_table [META_TABLE_DEPTH]", self.text)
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
```

- [x] **Step 2: Run it and confirm it fails**

Run: `python3 tools/test_capcxl_malloc_contract.py 2>&1 | tail -8`
Expected: FAILURES — `SHADOW_REG_COUNT  = 64` not found, `capcxl_internal.h missing` (header read), `capcxl_malloc.c missing`, `tb_capcxl_ceu_meta.sv missing`, nm/export failures.

- [x] **Step 3: Commit the failing test**

```bash
git add tools/test_capcxl_malloc_contract.py
git commit -m "test: add failing malloc ABI + CEU metadata structural contract"
```

---

### Task 2: Add the failing C ABI conformance suite

**Files:**
- Create: `sw/runtime/test_capcxl_malloc.c`
- Modify: `sw/runtime/Makefile`
- Modify: `.gitignore`

- [x] **Step 1: Write the conformance suite**

```c
/* SPDX-License-Identifier: MIT */
/*
 * Host-side ABI conformance suite for the CapCXL malloc engine.
 * Runs with no FPGA: CAPCXL_MMIO points at a regular file standing in
 * for the CEU BAR so MMIO doorbell traffic is observable, and the
 * arena falls back to anonymous memory (CAPCXL_FAKE_HDM=1 keeps the
 * tag path exercised end to end).
 *
 * Build: make -C sw/runtime test_capcxl_malloc
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "capcxl_malloc.h"
#include "capcxl_internal.h"
#include "capcxl_runtime.h"

static int failures;
static int checks;
static char bar_path[64];
static uint8_t *bar_map;

#define CHECK(cond) do {						\
	checks++;							\
	if (!(cond)) {							\
		printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond);	\
		failures++;						\
	}								\
} while (0)

/* write()-based output: printf may malloc, which would break the
 * env-ordering guarantees under test. */
static void out(const char *s)
{
	(void)!write(STDOUT_FILENO, s, strlen(s));
}

/* Same function as the RTL and the engine: see the plan header. */
static uint32_t meta_hash(uint64_t addr)
{
	return (uint32_t)(((addr >> 12) ^ (addr >> 24) ^ (addr >> 36)) &
			  0xfffu);
}

static uint64_t bar_read(uint32_t off)
{
	uint64_t v;

	memcpy(&v, bar_map + off, sizeof(v));
	return v;
}

static void test_malloc_zero(void)
{
	void *a = malloc(0);
	void *b = malloc(0);

	CHECK(a != NULL);
	CHECK(b != NULL);
	CHECK(a != b);
	free(a);
	free(b);
}

static void test_alignment(void)
{
	for (size_t n = 1; n <= 64; n++) {
		void *p = malloc(n);

		CHECK(p != NULL);
		CHECK(((uintptr_t)p & 0xfu) == 0);
		memset(p, 0x5a, n);
		free(p);
	}
}

static void test_usable_size(void)
{
	void *p = malloc(37);

	CHECK(p != NULL);
	CHECK(malloc_usable_size(p) >= 37);
	free(p);
}

static void test_calloc_zeroing(void)
{
	unsigned char *p = calloc(16, 16);

	CHECK(p != NULL);
	for (int i = 0; i < 256; i++)
		CHECK(p[i] == 0);
	free(p);
}

static void test_calloc_overflow(void)
{
	errno = 0;
	void *p = calloc(SIZE_MAX / 2, 4);

	CHECK(p == NULL);
	CHECK(errno == ENOMEM);
}

static void test_realloc_matrix(void)
{
	unsigned char *p = malloc(32);

	CHECK(p != NULL);
	memset(p, 0x11, 32);

	p = realloc(p, 64);
	CHECK(p != NULL);
	CHECK(malloc_usable_size(p) >= 64);
	for (int i = 0; i < 32; i++)
		CHECK(p[i] == 0x11);

	p = realloc(p, 8);
	CHECK(p != NULL);
	for (int i = 0; i < 8; i++)
		CHECK(p[i] == 0x11);

	/* realloc(p, 0) frees and returns a unique pointer (glibc). */
	void *q = realloc(p, 0);
	CHECK(q != NULL);
	free(q);

	/* realloc(NULL, n) == malloc(n). */
	void *r = realloc(NULL, 100);
	CHECK(r != NULL);
	free(r);
}

static void test_free_null(void)
{
	free(NULL);
	CHECK(1);
}

static void test_double_free_detected(void)
{
	void *p = malloc(48);

	CHECK(p != NULL);
	free(p);
	free(p); /* must not crash and must not corrupt the free list */

	void *a = malloc(48);
	void *b = malloc(48);

	CHECK(a != NULL);
	CHECK(b != NULL);
	CHECK(a != b);
	free(a);
	free(b);
}

static void test_aligned_family(void)
{
	for (size_t align = 16; align <= 4096; align <<= 1) {
		void *p = aligned_alloc(align, 100);

		CHECK(p != NULL);
		CHECK(((uintptr_t)p & (align - 1)) == 0);
		free(p);
	}

	void *q = NULL;

	CHECK(posix_memalign(&q, 64, 333) == 0);
	CHECK(q != NULL);
	CHECK(((uintptr_t)q & 63u) == 0);
	free(q);

	CHECK(posix_memalign(&q, 0, 8) == EINVAL);

	void *m = memalign(128, 77);

	CHECK(m != NULL);
	CHECK(((uintptr_t)m & 127u) == 0);
	free(m);

	void *v = valloc(99);

	CHECK(v != NULL);
	CHECK(((uintptr_t)v & 4095u) == 0);
	free(v);

	void *pv = pvalloc(99);

	CHECK(pv != NULL);
	CHECK(((uintptr_t)pv & 4095u) == 0);
	CHECK(malloc_usable_size(pv) >= 4096);
	free(pv);
}

static void test_exhaustion_falls_back_to_libc(void)
{
	/* Tiny arena configured via env in main(): a huge request must
	 * still succeed via the libc fallback. */
	void *big = malloc(4u << 20);

	CHECK(big != NULL);
	memset(big, 1, 4u << 20);
	free(big);
}

static void test_meta_doorbell_sequence(void)
{
	/* A tagged allocation (8KB > CAPCXL_TAG_MIN) must program its CEU
	 * metadata entry before returning, and free must clear it. The
	 * fake BAR is a plain file, so the last doorbell values are
	 * directly observable. */
	uint8_t *p = malloc(8192);

	CHECK(p != NULL);
	memset(p, 7, 8192);

	uint32_t idx = meta_hash((uintptr_t)p);
	uint64_t ctrl = bar_read(0x0318u); /* last MMIO_META_CTRL write */

	CHECK((ctrl >> 15 & 1u) == 1);         /* valid */
	CHECK((ctrl & 0xfffu) == idx);         /* our hash slot */
	CHECK((ctrl >> 24 & 0x3fu) != 0);      /* non-zero token */
	CHECK(bar_read(0x0308u) == (uintptr_t)p);	 /* obj base */
	CHECK(bar_read(0x0310u) >= (uintptr_t)p + 8192); /* obj bound */

	unsigned long tagged_before = capcxl_malloc_tagged_count();

	free(p);

	ctrl = bar_read(0x0318u);
	CHECK((ctrl >> 15 & 1u) == 0);         /* cleared */
	CHECK(capcxl_malloc_tagged_count() == tagged_before - 1);
}

static void test_interposition_smoke(void)
{
	/* strdup allocates through the linked engine here, and through
	 * the interposed malloc under LD_PRELOAD (preload_smoke.sh). */
	char *d = strdup("capcxl");

	CHECK(d != NULL);
	CHECK(strcmp(d, "capcxl") == 0);
	free(d);
}

int main(void)
{
	/* Wire the environment before any allocation happens. */
	int fd = -1;

	snprintf(bar_path, sizeof(bar_path), "/tmp/capcxl-test-bar-%ld",
		 (long)getpid());
	fd = open(bar_path, O_CREAT | O_RDWR | O_TRUNC, 0600);
	if (fd >= 0) {
		if (ftruncate(fd, 64 * 1024) == 0) {
			setenv("CAPCXL_MMIO", bar_path, 1);
			bar_map = mmap(NULL, 64 * 1024,
				       PROT_READ | PROT_WRITE, MAP_SHARED,
				       fd, 0);
			CHECK(bar_map != MAP_FAILED);
		}
		close(fd);
	}
	setenv("CAPCXL_DEBUG", "1", 1);
	setenv("CAPCXL_FAKE_HDM", "1", 1);	/* tag fallback arena */
	setenv("CAPCXL_ARENA_BYTES", "1048576", 1);
	setenv("CAPCXL_TAG_MIN", "4096", 1);
	setenv("CAPCXL_NO_AUTO_INIT", "1", 1);

	if (__capcxl_runtime_init() != 0) {
		out("runtime init failed\n");
		return 2;
	}

	test_malloc_zero();
	test_alignment();
	test_usable_size();
	test_calloc_zeroing();
	test_calloc_overflow();
	test_realloc_matrix();
	test_free_null();
	test_double_free_detected();
	test_aligned_family();
	test_exhaustion_falls_back_to_libc();
	test_meta_doorbell_sequence();
	test_interposition_smoke();

	if (failures) {
		printf("%d/%d checks FAILED\n", failures, checks);
		return 1;
	}
	printf("PASS: capcxl_malloc (%d checks)\n", checks);
	return 0;
}
```

- [x] **Step 2: Replace the Makefile**

Replace the whole of `sw/runtime/Makefile` with:

```make
# SPDX-License-Identifier: MIT

ROOT := $(abspath ../..)
BUILD_DIR ?= $(ROOT)/build/capcxl-runtime

CC ?= clang
AR ?= ar
CFLAGS ?= -O2 -g
CFLAGS += -std=c11 -Wall -Wextra -fPIC -I$(CURDIR)
LDFLAGS ?=
LDLIBS += -pthread

RUNTIME_OBJS := $(BUILD_DIR)/capcxl_runtime.o $(BUILD_DIR)/capcxl_malloc.o
RUNTIME_A := $(BUILD_DIR)/libcapcxl_runtime.a
RUNTIME_SO := $(BUILD_DIR)/libcapcxl_runtime.so
MALLOC_SO := $(BUILD_DIR)/libcapcxl_malloc.so
KEYCTL := $(BUILD_DIR)/capcxl_keyctl
TEST := $(BUILD_DIR)/test_capcxl_malloc

.PHONY: all check clean

all: $(RUNTIME_A) $(RUNTIME_SO) $(MALLOC_SO) $(KEYCTL)

check: $(TEST)
	$(TEST)

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/capcxl_runtime.o: capcxl_runtime.c capcxl_runtime.h capcxl_internal.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/capcxl_malloc.o: capcxl_malloc.c capcxl_malloc.h capcxl_internal.h capcxl_runtime.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(RUNTIME_A): $(RUNTIME_OBJS)
	$(AR) rcs $@ $^

$(RUNTIME_SO): $(RUNTIME_OBJS)
	$(CC) -shared $^ -o $@ $(LDFLAGS) $(LDLIBS)

# LD_PRELOAD library: exports the libc allocation surface backed by the
# CapCXL engine (constructors run via the runtime's own __attribute__((constructor))).
$(MALLOC_SO): $(RUNTIME_OBJS)
	$(CC) -shared $^ -o $@ $(LDFLAGS) $(LDLIBS)

$(KEYCTL): capcxl_keyctl.c $(RUNTIME_A) capcxl_runtime.h
	$(CC) $(CFLAGS) $< $(RUNTIME_A) -o $@ $(LDFLAGS) $(LDLIBS)

$(TEST): test_capcxl_malloc.c $(RUNTIME_A) capcxl_malloc.h capcxl_runtime.h capcxl_internal.h
	$(CC) $(CFLAGS) $< $(RUNTIME_A) -o $@ $(LDFLAGS) $(LDLIBS)

clean:
	rm -rf $(BUILD_DIR)
```

- [x] **Step 3: Ignore the build tree**

In `.gitignore`, next to the existing `output_files/` line, add:

```
build/
```

- [x] **Step 4: Run the build and confirm it fails**

Run: `make -C sw/runtime test_capcxl_malloc 2>&1 | tail -3`
Expected: FAIL — missing `capcxl_malloc.h` / no rule for `capcxl_malloc.o`.

- [x] **Step 5: Commit the failing suite**

```bash
git add sw/runtime/test_capcxl_malloc.c sw/runtime/Makefile .gitignore
git commit -m "test: add failing malloc ABI conformance suite and build hooks"
```

---

### Task 3: Implement the malloc engine and runtime integration

**Files:**
- Create: `sw/runtime/capcxl_internal.h`
- Create: `sw/runtime/capcxl_malloc.h`
- Create: `sw/runtime/capcxl_malloc.c`
- Modify: `sw/runtime/capcxl_runtime.c`
- Modify: `sw/runtime/capcxl_runtime.h`

- [x] **Step 1: Write the internal hardware-programming interface**

`sw/runtime/capcxl_internal.h` (the single source of the MMIO offsets
shared by runtime, engine, and tests — mirrors `rtl/capcxl_pkg.sv`):

```c
/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_INTERNAL_H
#define CAPCXL_INTERNAL_H

#include <stdint.h>

#include "capcxl_runtime.h"

/* Must match META_TABLE_DEPTH in rtl/capcxl_pkg.sv. */
#define CAPCXL_META_TABLE_DEPTH 4096u

/* CEU metadata doorbell offsets (must match rtl/capcxl_pkg.sv). */
#define CAPCXL_MMIO_META_PAGE  0x0300u
#define CAPCXL_MMIO_META_BASE  0x0308u
#define CAPCXL_MMIO_META_BOUND 0x0310u
#define CAPCXL_MMIO_META_CTRL  0x0318u
#define CAPCXL_MMIO_META_CFG   0x0320u

/* CTRL word layout (see rtl/capcxl_pkg.sv MMIO_META_CTRL):
 *   [11:0]  entry index (hash of the 4KB page number)
 *   [15]    valid
 *   [18:16] perms
 *   [29:24] token
 */
#define CAPCXL_META_CTRL(idx, valid, perms, token)                \
    ((uint64_t)(idx) | ((uint64_t)(valid) << 15) |                \
     ((uint64_t)(perms) << 16) | ((uint64_t)(token) << 24))

int __capcxl_hw_enabled(void);
uint8_t __capcxl_hw_key(void);
uint8_t __capcxl_hw_token_alloc(void);
void __capcxl_hw_token_free(uint8_t token);
int __capcxl_hw_program_meta(uint32_t idx, uint64_t page, uint64_t base,
                             uint64_t bound, uint8_t token, uint8_t perms);
void __capcxl_hw_clear_meta(uint32_t idx);

#endif /* CAPCXL_INTERNAL_H */
```

- [x] **Step 2: Write the public allocator header**

`sw/runtime/capcxl_malloc.h`:

```c
/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_MALLOC_H
#define CAPCXL_MALLOC_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Full libc allocation surface, backed by the CapCXL HDM arena with
 * CHERI-convention out-of-band headers and CEU metadata reservation. */
void *malloc(size_t size);
void *calloc(size_t nmemb, size_t size);
void *realloc(void *ptr, size_t size);
void free(void *ptr);
void *aligned_alloc(size_t alignment, size_t size);
int posix_memalign(void **memptr, size_t alignment, size_t size);
void *memalign(size_t alignment, size_t size);
void *valloc(size_t size);
void *pvalloc(size_t size);
size_t malloc_usable_size(void *ptr);

/* Number of currently tagged (hardware-metadata-reserved) allocations. */
unsigned long capcxl_malloc_tagged_count(void);

#ifdef __cplusplus
}
#endif

#endif /* CAPCXL_MALLOC_H */
```

- [x] **Step 3: Write the engine (complete file)**

`sw/runtime/capcxl_malloc.c`:

```c
/* SPDX-License-Identifier: MIT */
/*
 * CapCXL malloc engine: libc allocation surface over a CXL HDM arena.
 *
 * Layout per allocation (CHERI convention - metadata outside bounds):
 *
 *   offset 0            32B
 *   +-------------------+-----------------------------+
 *   | header            | user data                   |
 *   +-------------------+-----------------------------+
 *                        ^ returned pointer, 16B-aligned
 *
 * Tagged allocations (default: malloc'd blocks >= CAPCXL_TAG_MIN with
 * default 16B alignment) reserve one CEU metadata tag-table entry
 * (bounds/token/perms) before the pointer is returned and clear it
 * before the memory is reused. Each tagged object owns dedicated 4KB
 * arena pages so its tag-table hash index never collides with another
 * live tagged object (spec section 4.4). Up to 63 objects can be
 * concurrently tagged (6-bit LAM token budget); beyond that, or on
 * hash collision or CEU programming failure, allocations continue
 * untagged - or fail closed with CAPCXL_REQUIRE=1.
 */
#define _GNU_SOURCE

#include "capcxl_malloc.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "capcxl_internal.h"
#include "capcxl_runtime.h"

#define CHUNK_MAGIC       0x434d4131u   /* "CMA1" */
#define CHUNK_MAGIC_FREED 0x46524545u   /* "FREE" */
#define PAGE_SIZE         4096u
#define SLAB_PAGES        64u
#define CLASS_MAX         2048u
#define CLASS_COUNT       8u            /* 16,32,...,2048 */

#define HDR_TAGGED (1u << 0)
#define HDR_LIBC   (1u << 1)
#define HDR_IDX_SHIFT 4
#define HDR_IDX_MASK  0xfffu
#define HDR_LAM_SHIFT 16
#define HDR_LAM_MASK  0x3ful

typedef struct capcxl_chunk_header {
    uint32_t magic;
    uint32_t flags;     /* HDR_* | meta idx in [15:4] | lam in [21:16] */
    uint64_t size;      /* requested size */
    uint32_t npages;    /* page-path allocations only */
    uint32_t rsv;
} capcxl_chunk_header_t;

typedef struct capcxl_page_block {
    uint32_t magic;     /* CHUNK_MAGIC */
    uint32_t npages;
    struct capcxl_page_block *next;
} capcxl_page_block_t;

static struct {
    pthread_mutex_t lock;
    int initialized;
    int passthrough;        /* CAPCXL_MALLOC=off */
    int tag_enabled;        /* CEU metadata usable for this arena */
    int require;            /* CAPCXL_REQUIRE=1: fail closed */
    size_t tag_min;         /* CAPCXL_TAG_MIN, default 4096 */
    uint8_t *arena_base;
    size_t arena_size;
    size_t arena_bump;
    void *small_free[CLASS_COUNT];
    capcxl_page_block_t *pages_free;
    uint8_t hash_used[CAPCXL_META_TABLE_DEPTH / 8];
    unsigned long tagged_count;
} g = {
    .lock = PTHREAD_MUTEX_INITIALIZER,
};

/* glibc's real allocator, used for pointers that predate the preload
 * and for the exhaustion fallback. */
extern void *__libc_malloc(size_t);
extern void __libc_free(void *);
extern void *__libc_realloc(void *, size_t);
extern void *__libc_calloc(size_t, size_t);

static int env_is(const char *name, const char *want)
{
    const char *v = getenv(name);

    return v && !strcmp(v, want);
}

static size_t env_sz(const char *name, size_t def)
{
    const char *v = getenv(name);

    return v ? (size_t)strtoull(v, NULL, 0) : def;
}

static size_t class_of(size_t n)
{
    size_t sc = 0;

    while ((16ul << sc) < n)
        sc++;
    return sc;
}

/* Must match meta_hash in rtl/capability_extension_unit.sv: XOR-fold of
 * the 4KB page number down to META_IDX_WIDTH bits. */
static uint32_t meta_hash(uint64_t addr)
{
    return (uint32_t)(((addr >> 12) ^ (addr >> 24) ^ (addr >> 36)) &
                      (CAPCXL_META_TABLE_DEPTH - 1));
}

static int hash_reserve_locked(uint32_t h)
{
    if (g.hash_used[h >> 3] & (1u << (h & 7u)))
        return -1;
    g.hash_used[h >> 3] |= (uint8_t)(1u << (h & 7u));
    return 0;
}

static void hash_release_locked(uint32_t h)
{
    g.hash_used[h >> 3] &= (uint8_t)~(1u << (h & 7u));
}

static void engine_init_locked(void)
{
    size_t want = env_sz("CAPCXL_ARENA_BYTES", 64ul << 20);

    g.passthrough = env_is("CAPCXL_MALLOC", "off");
    g.require = env_is("CAPCXL_REQUIRE", "1");
    g.tag_min = env_sz("CAPCXL_TAG_MIN", PAGE_SIZE);
    if (g.passthrough)
        return;

    const char *dax = getenv("CAPCXL_DAX_PATH");

    if (!dax || !*dax)
        dax = "/dev/dax0.0";
    if (!env_is("CAPCXL_MALLOC", "dram")) {
        int fd = open(dax, O_RDWR);

        if (fd >= 0) {
            off_t end = lseek(fd, 0, SEEK_END);
            void *p;

            if (end > 0 && (size_t)end < want)
                want = (size_t)end;
            p = mmap(NULL, want, PROT_READ | PROT_WRITE, MAP_SHARED,
                     fd, 0);
            close(fd);
            if (p != MAP_FAILED) {
                g.arena_base = p;
                g.arena_size = want;
            }
        }
    }

    if (!g.arena_base) {
        void *p = mmap(NULL, want, PROT_READ | PROT_WRITE,
                       MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);

        if (p == MAP_FAILED)
            return;
        g.arena_base = p;
        g.arena_size = want;
    }

    g.tag_enabled = __capcxl_hw_enabled() ||
                    env_is("CAPCXL_FAKE_HDM", "1");
    g.initialized = 1;
}

/* All helpers below expect g.lock held where noted. */

static void *arena_take_pages_locked(size_t npages)
{
    capcxl_page_block_t **pp = &g.pages_free;

    while (*pp) {
        capcxl_page_block_t *b = *pp;

        if (b->npages == npages) {
            *pp = b->next;
            return (uint8_t *)b;
        }
        if (b->npages > npages) {
            /* split: keep the tail as a free block, hand out the head */
            capcxl_page_block_t *tail =
                (capcxl_page_block_t *)((uint8_t *)b +
                                        npages * PAGE_SIZE);

            tail->magic = CHUNK_MAGIC;
            tail->npages = (uint32_t)(b->npages - npages);
            tail->next = b->next;
            *pp = tail;
            return (uint8_t *)b;
        }
        pp = &b->next;
    }

    if (g.arena_bump + npages * PAGE_SIZE > g.arena_size)
        return NULL;
    uint8_t *p = g.arena_base + g.arena_bump;

    g.arena_bump += npages * PAGE_SIZE;
    return p;
}

static void arena_give_pages_locked(void *p, size_t npages)
{
    capcxl_page_block_t *b = p;

    b->magic = CHUNK_MAGIC;
    b->npages = (uint32_t)npages;
    b->next = g.pages_free;
    g.pages_free = b;
}

static void *chunk_setup(void *raw, size_t size, size_t npages,
                         uint32_t flags, uint32_t meta_idx, uint32_t lam)
{
    capcxl_chunk_header_t *h = raw;

    h->magic = CHUNK_MAGIC;
    h->flags = flags | (meta_idx << HDR_IDX_SHIFT) |
               ((lam & HDR_LAM_MASK) << HDR_LAM_SHIFT);
    h->size = size;
    h->npages = (uint32_t)npages;
    h->rsv = 0;
    return (uint8_t *)raw + sizeof(*h);
}

/* Returns NULL (caller continues untagged, or fails closed) when the
 * token budget is exhausted, the hash slot is taken, or the CEU
 * rejects the programming. */
static void *tag_pages(void *pages, size_t size, size_t npages)
{
    uint8_t token = __capcxl_hw_token_alloc();
    uint64_t page_va = (uint64_t)(uintptr_t)pages &
                       ~(uint64_t)(PAGE_SIZE - 1);
    uint32_t idx = meta_hash(page_va);
    uint8_t *user = (uint8_t *)pages + sizeof(capcxl_chunk_header_t);
    int rc;

    if (!token || hash_reserve_locked(idx) != 0) {
        if (token)
            __capcxl_hw_token_free(token);
        return NULL;
    }

    uint32_t lam = (uint32_t)(token ^ __capcxl_hw_key());

    rc = __capcxl_hw_program_meta(idx, page_va, (uint64_t)(uintptr_t)user,
                                  (uint64_t)(uintptr_t)user + size,
                                  token, CAPCXL_PERM_RW);
    if (rc != 0) {
        __capcxl_hw_clear_meta(idx);
        hash_release_locked(idx);
        __capcxl_hw_token_free(token);
        return NULL;
    }

    g.tagged_count++;
    return chunk_setup(pages, size, npages, HDR_TAGGED, idx, lam);
}

static void *eng_malloc_aligned(size_t n, size_t align)
{
    void *ret = NULL;

    if (!g.initialized)
        engine_init_locked();
    if (g.passthrough)
        return __libc_malloc(n);

    pthread_mutex_lock(&g.lock);
    if (n == 0)
        n = 1;

    if (n <= CLASS_MAX && align <= 16) {
        size_t sc = class_of(n);
        size_t csz = 16ul << sc;
        size_t stride = csz + sizeof(capcxl_chunk_header_t);
        void *raw = g.small_free[sc];

        if (raw) {
            g.small_free[sc] = *(void **)raw;
        } else {
            raw = arena_take_pages_locked(SLAB_PAGES);
            if (raw) {
                for (size_t off = stride;
                     off + stride <= SLAB_PAGES * PAGE_SIZE;
                     off += stride) {
                    void *slot = (uint8_t *)raw + off;

                    *(void **)slot = g.small_free[sc];
                    g.small_free[sc] = slot;
                }
            }
        }
        if (raw)
            ret = chunk_setup(raw, n, 0, 0, 0, 0);
        pthread_mutex_unlock(&g.lock);
        return ret;
    }

    /* page-granular path (also serves alignment > 16) */
    size_t need = n + sizeof(capcxl_chunk_header_t) + align;
    size_t npages = (need + PAGE_SIZE - 1) / PAGE_SIZE;
    uint8_t *pages = arena_take_pages_locked(npages);

    if (!pages) {
        /* Exhaustion: libc fallback (untagged) or fail closed. */
        ret = g.require ? NULL : __libc_malloc(n);
        if (!ret)
            errno = ENOMEM;
        pthread_mutex_unlock(&g.lock);
        return ret;
    }

    if (g.tag_enabled && align <= 16 && n >= g.tag_min) {
        ret = tag_pages(pages, n, npages);
        if (ret) {
            pthread_mutex_unlock(&g.lock);
            return ret;
        }
        if (g.require) {
            /* Tagging failed under fail-closed policy. */
            arena_give_pages_locked(pages, npages);
            errno = ENOMEM;
            pthread_mutex_unlock(&g.lock);
            return NULL;
        }
    }

    uint8_t *user = (uint8_t *)pages + sizeof(capcxl_chunk_header_t);

    if (align > 16) {
        uintptr_t aligned = ((uintptr_t)user + align - 1) &
                            ~(uintptr_t)(align - 1);

        user = (uint8_t *)aligned;
    }
    ret = chunk_setup(pages, n, npages, 0, 0, 0);
    /* Over-aligned interior pointer: re-home the header directly
     * below the user pointer so free() finds it. */
    if ((uint8_t *)ret != user) {
        capcxl_chunk_header_t *h =
            (capcxl_chunk_header_t *)pages;

        memmove((uint8_t *)user - sizeof(*h), h, sizeof(*h));
        ret = user;
    }
    pthread_mutex_unlock(&g.lock);
    return ret;
}

static void eng_free(void *p)
{
    capcxl_chunk_header_t *h;

    if (!p)
        return;
    h = (capcxl_chunk_header_t *)((uint8_t *)p -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic == CHUNK_MAGIC_FREED) {
        /* double free: the object was already revoked/released */
        return;
    }
    if (h->magic != CHUNK_MAGIC) {
        __libc_free(p); /* predates the engine or came from libc */
        return;
    }

    if (!g.initialized)
        engine_init_locked();
    if (g.passthrough) {
        __libc_free(p);
        return;
    }

    pthread_mutex_lock(&g.lock);
    h->magic = CHUNK_MAGIC_FREED;

    if (h->flags & HDR_TAGGED) {
        uint32_t idx = (h->flags >> HDR_IDX_SHIFT) & HDR_IDX_MASK;
        uint32_t lam = (h->flags >> HDR_LAM_SHIFT) & HDR_LAM_MASK;

        /* Clear the hardware reservation before any reuse. */
        __capcxl_hw_clear_meta(idx);
        hash_release_locked(idx);
        __capcxl_hw_token_free((uint8_t)(lam ^ __capcxl_hw_key()));
        if (g.tagged_count)
            g.tagged_count--;
        arena_give_pages_locked(
            (uint8_t *)p - sizeof(capcxl_chunk_header_t), h->npages);
        pthread_mutex_unlock(&g.lock);
        return;
    }

    size_t n = h->size;

    if (n <= CLASS_MAX && h->npages == 0) {
        size_t sc = class_of(n);

        h->magic = CHUNK_MAGIC;
        *(void **)h = g.small_free[sc];
        g.small_free[sc] = h;
    } else {
        arena_give_pages_locked(
            (uint8_t *)p - sizeof(capcxl_chunk_header_t),
            h->npages ? h->npages : 1);
    }
    pthread_mutex_unlock(&g.lock);
}

static void *eng_realloc(void *p, size_t n)
{
    capcxl_chunk_header_t *h;

    if (!p)
        return eng_malloc_aligned(n, 16);
    if (n == 0) {
        eng_free(p);
        return eng_malloc_aligned(1, 16);
    }

    h = (capcxl_chunk_header_t *)((uint8_t *)p -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic == CHUNK_MAGIC_FREED)
        return NULL;
    if (h->magic != CHUNK_MAGIC)
        return __libc_realloc(p, n);

    size_t old = h->size;

    if (h->flags & HDR_TAGGED) {
        /* Tagged objects always move: the CEU entry bounds are exact,
         * so neither growth nor shrink may keep stale bounds. */
    } else if (old <= CLASS_MAX && n <= CLASS_MAX &&
               class_of(old) == class_of(n)) {
        pthread_mutex_t *lk = &g.lock;

        pthread_mutex_lock(lk);
        h->size = n;
        pthread_mutex_unlock(lk);
        return p;
    } else if (old > CLASS_MAX && n > old && h->npages > 0) {
        size_t new_np = (n + sizeof(capcxl_chunk_header_t) +
                         PAGE_SIZE - 1) / PAGE_SIZE;

        if (new_np <= h->npages) {
            pthread_mutex_lock(&g.lock);
            h->size = n;
            pthread_mutex_unlock(&g.lock);
            return p;
        }
    }

    void *np = eng_malloc_aligned(n, 16);

    if (!np)
        return NULL;
    memcpy(np, p, old < n ? old : n);
    eng_free(p);
    return np;
}

/* --- libc surface ---------------------------------------------------- */

void *malloc(size_t size) { return eng_malloc_aligned(size, 16); }

void *calloc(size_t nmemb, size_t size)
{
    size_t total;

    if (__builtin_mul_overflow(nmemb, size, &total)) {
        errno = ENOMEM;
        return NULL;
    }
    void *p = eng_malloc_aligned(total, 16);

    if (p)
        memset(p, 0, total);
    return p;
}

void *realloc(void *ptr, size_t size) { return eng_realloc(ptr, size); }

void free(void *ptr) { eng_free(ptr); }

void *aligned_alloc(size_t alignment, size_t size)
{
    if (!alignment || (alignment & (alignment - 1))) {
        errno = EINVAL;
        return NULL;
    }
    return eng_malloc_aligned(size, alignment);
}

int posix_memalign(void **memptr, size_t alignment, size_t size)
{
    if (!memptr || !alignment || (alignment & (alignment - 1)) ||
        alignment % sizeof(void *))
        return EINVAL;
    void *p = eng_malloc_aligned(size, alignment);

    if (!p)
        return ENOMEM;
    *memptr = p;
    return 0;
}

void *memalign(size_t alignment, size_t size)
{
    return aligned_alloc(alignment ? alignment : sizeof(void *), size);
}

void *valloc(size_t size) { return eng_malloc_aligned(size, PAGE_SIZE); }

void *pvalloc(size_t size)
{
    size_t rounded = (size + PAGE_SIZE - 1) & ~(size_t)(PAGE_SIZE - 1);

    if (!rounded)
        rounded = PAGE_SIZE;
    return eng_malloc_aligned(rounded, PAGE_SIZE);
}

size_t malloc_usable_size(void *ptr)
{
    if (!ptr)
        return 0;
    capcxl_chunk_header_t *h =
        (capcxl_chunk_header_t *)((uint8_t *)ptr -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic != CHUNK_MAGIC && h->magic != CHUNK_MAGIC_FREED)
        return 0; /* foreign pointer */
    return h->size;
}

unsigned long capcxl_malloc_tagged_count(void)
{
    return g.tagged_count;
}
```

- [x] **Step 4: Wire the runtime helpers into capcxl_runtime.c**

In `sw/runtime/capcxl_runtime.c`:

1. Include the internal header and the allocator header with the other
   includes:

```c
#include "capcxl_internal.h"
#include "capcxl_malloc.h"
```

2. Change `CAPCXL_MAX_SHADOW`:

```c
#define CAPCXL_MAX_SHADOW        64u
```

3. In `__capcxl_register_region`, replace the round-robin slot pick

```c
    shadow = (uint8_t)(g_capcxl.next_shadow++ % CAPCXL_MAX_SHADOW);
```

with the token-indexed assignment (entry address = token):

```c
    shadow = token;
```

4. In `revoke_token_locked`, widen the shadow index field to match the
CEU's 8-bit revoke index:

```c
    mmio_write64(MMIO_CEU_ADDR_IN, ((uint64_t)shadow & 0xffu) << 4);
```

5. Append before the constructor:

```c
/* --- internal engine interface (capcxl_internal.h) ------------------- */

int __capcxl_hw_enabled(void)
{
    return g_capcxl.hw_enabled;
}

uint8_t __capcxl_hw_key(void)
{
    return g_capcxl.key;
}

uint8_t __capcxl_hw_token_alloc(void)
{
    uint8_t token;

    pthread_mutex_lock(&g_capcxl.lock);
    token = allocate_token_locked();
    pthread_mutex_unlock(&g_capcxl.lock);
    return token;
}

void __capcxl_hw_token_free(uint8_t token)
{
    /* revoke_token_locked XORs TOKEN_IN with the key, so hand it the
     * LAM value to revoke the token itself. */
    uint8_t lam = (uint8_t)(token ^ g_capcxl.key);

    pthread_mutex_lock(&g_capcxl.lock);
    revoke_token_locked(lam, token);
    pthread_mutex_unlock(&g_capcxl.lock);
}

int __capcxl_hw_program_meta(uint32_t idx, uint64_t page, uint64_t base,
                             uint64_t bound, uint8_t token, uint8_t perms)
{
    if (!g_capcxl.hw_enabled)
        return 0;

    mmio_write64(CAPCXL_MMIO_META_PAGE, page);
    mmio_write64(CAPCXL_MMIO_META_BASE, base);
    mmio_write64(CAPCXL_MMIO_META_BOUND, bound);
    mmio_write64(CAPCXL_MMIO_META_CTRL,
                 CAPCXL_META_CTRL(idx, 1, perms & 0x7u, token));

    uint64_t sts = mmio_read64(MMIO_CEU_STATUS) & 0xfu;

    return (sts == CEU_STS_OK) ? 0 : -1;
}

void __capcxl_hw_clear_meta(uint32_t idx)
{
    if (!g_capcxl.hw_enabled)
        return;
    mmio_write64(CAPCXL_MMIO_META_CTRL, CAPCXL_META_CTRL(idx, 0, 0, 0));
}
```

6. In `capcxl_runtime.h`, extend `capcxl_runtime_stats_t` after
`shadow_slots`:

```c
    unsigned long tagged_regions;
```

and in `__capcxl_runtime_stats` set it before the unlock:

```c
    stats->tagged_regions = capcxl_malloc_tagged_count();
```

- [x] **Step 5: Build and run the conformance suite**

Run: `make -C sw/runtime check 2>&1 | tail -6`
Expected: `PASS: capcxl_malloc (NN checks)`, exit 0. If
`test_meta_doorbell_sequence` fails on the `obj base` line, re-check
that `chunk_setup` writes the header below the user pointer and that
`__capcxl_hw_program_meta` writes `base` (the user pointer), not the
chunk base.

- [x] **Step 6: Commit**

```bash
git add sw/runtime/capcxl_internal.h sw/runtime/capcxl_malloc.h \
        sw/runtime/capcxl_malloc.c sw/runtime/capcxl_runtime.c \
        sw/runtime/capcxl_runtime.h
git commit -m "feat: malloc engine over HDM arena with CEU metadata reservation"
```

---

### Task 4: Interposition smoke test and docs

**Files:**
- Create: `sw/runtime/preload_smoke.sh`
- Modify: `docs/CAPCXL_WORKLOADS_COMPILER.md`

- [x] **Step 1: Write the smoke script**

`sw/runtime/preload_smoke.sh`:

```bash
#!/usr/bin/env bash
# LD_PRELOAD smoke test: unmodified binaries must run correctly with
# the CapCXL allocator interposed (exhaustion -> libc fallback keeps
# everything alive even with a tiny arena).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SO="$ROOT/build/capcxl-runtime/libcapcxl_malloc.so"

test -f "$SO"

CAPCXL_MALLOC=on CAPCXL_ARENA_BYTES=65536 LD_PRELOAD="$SO" \
  /bin/echo preload-ok | grep -q preload-ok

CAPCXL_MALLOC=on CAPCXL_ARENA_BYTES=65536 LD_PRELOAD="$SO" \
  sh -c 'd=$(printf capcxl | tee /dev/stdout); test "$d" = capcxl'

echo "PASS: libcapcxl_malloc interposition"
```

- [x] **Step 2: Run it**

```bash
chmod +x sw/runtime/preload_smoke.sh && sw/runtime/preload_smoke.sh
```
Expected: `PASS: libcapcxl_malloc interposition`

- [x] **Step 3: Document the ABI in the compiler doc**

Append to `docs/CAPCXL_WORKLOADS_COMPILER.md`:

```markdown
## malloc ABI Over the HDM Arena

`libcapcxl_malloc.so` (built in `sw/runtime/`) implements the full libc
allocation surface (`malloc`, `calloc`, `realloc`, `free`,
`aligned_alloc`, `posix_memalign`, `memalign`, `valloc`, `pvalloc`,
`malloc_usable_size`) over an arena served from the CXL device memory
window (`CAPCXL_DAX_PATH`, default `/dev/dax0.0`; anonymous fallback
with `CAPCXL_MALLOC=dram`).

Every allocation carries a header outside the returned bounds (CHERI
convention). Tagged allocations (`malloc` blocks >= `CAPCXL_TAG_MIN`,
default 4096) additionally reserve a CEU metadata tag-table entry
(base/bound/token/perms) via MMIO before the pointer is returned, and
clear it on free - the same convention as CHERI hardware tag storage.
Tagged objects each own dedicated 4KB arena pages so their tag-table
hash indices never collide; up to 63 objects can be concurrently
tagged (6-bit LAM token budget), after which allocations continue
untagged (or fail with `CAPCXL_REQUIRE=1`).

Interpose any binary:

    LD_PRELOAD=$PWD/build/capcxl-runtime/libcapcxl_malloc.so ./workload

Env knobs: `CAPCXL_MALLOC=off|dram` (disable / host-DRAM arena),
`CAPCXL_ARENA_BYTES`, `CAPCXL_DAX_PATH`, `CAPCXL_TAG_MIN`,
`CAPCXL_FAKE_HDM=1` (tag the fallback arena so the doorbell protocol
is testable without a devdax device), `CAPCXL_REQUIRE=1` (fail closed
on exhaustion/tagging failure).

Host-side conformance: `make -C sw/runtime check`. The CEU RTL side
has its own testbench (`rtl/tb/tb_capcxl_ceu_meta.sv`), run via
`python3 tools/test_capcxl_malloc_contract.py`.
```

- [x] **Step 4: Commit**

```bash
git add sw/runtime/preload_smoke.sh docs/CAPCXL_WORKLOADS_COMPILER.md
git commit -m "feat: LD_PRELOAD interposition smoke test and malloc ABI docs"
```

---

### Task 5: CEU package constants and MMIO map (RTL)

**Files:**
- Modify: `rtl/capcxl_pkg.sv`

- [x] **Step 1: Apply the package changes**

In `rtl/capcxl_pkg.sv`:

1. Replace the shadow register parameters block:

```systemverilog
  // Shadow register parameters
  localparam int SHADOW_REG_COUNT  = 64;  // token-indexed: entry address = token
  localparam int SHADOW_REG_WIDTH  = 64;

  // Per-object metadata tag table (CHERI metadata reservation)
  localparam int META_TABLE_DEPTH  = 4096;
  localparam int META_IDX_WIDTH    = $clog2(META_TABLE_DEPTH); // 12
```

2. Add the entry type after `shadow_reg_entry_t`:

```systemverilog
  // Metadata tag table entry: per-object capability metadata reserved
  // in hardware, indexed by XOR-fold hash of the 4KB page number.
  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0]  obj_base;
    logic [PHYS_ADDR_WIDTH-1:0]  obj_bound;
    logic [PHYS_ADDR_WIDTH-1:12] page_base; // 4KB page number
    logic [CAP_TOKEN_WIDTH-1:0]  token;
    logic [2:0]                  perms;
    logic                        valid;
  } meta_entry_t;
```

3. Extend the MMIO map after `MMIO_SHADOW_BASE`:

```systemverilog
  localparam int MMIO_META_PAGE     = 32'h0000_0300;  // meta doorbell: page
  localparam int MMIO_META_BASE     = 32'h0000_0308;  // meta doorbell: obj base
  localparam int MMIO_META_BOUND    = 32'h0000_0310;  // meta doorbell: obj bound
  localparam int MMIO_META_CTRL     = 32'h0000_0318;  // meta doorbell: commit
  localparam int MMIO_META_CFG      = 32'h0000_0320;  // bit0: tag_miss_pass
```

- [x] **Step 2: Confirm the structural test narrows its failures**

Run: `python3 tools/test_capcxl_malloc_contract.py PkgContract -v 2>&1 | tail -8`
Expected: `PkgContract` OK; `CeuContract` still failing (the CEU does not yet use the table).

- [x] **Step 3: Commit**

```bash
git add rtl/capcxl_pkg.sv
git commit -m "feat(rtl): 64-entry token-indexed shadow file and meta tag table params"
```

---

### Task 6: CEU tag table + testbench

**Files:**
- Create: `rtl/tb/tb_capcxl_ceu_meta.sv`
- Modify: `rtl/capability_extension_unit.sv`

- [x] **Step 1: Write the testbench (failing)**

`rtl/tb/tb_capcxl_ceu_meta.sv`:

```systemverilog
`timescale 1ns/1ps
// CEU metadata tag-table + token-indexed shadow file testbench.
// Final line on success: "PASS: capcxl_ceu_meta"
module tb_capcxl_ceu_meta;
  import capcxl_pkg::*;

  logic                        clk;
  logic                        rst_n;

  logic                        req_valid;
  logic [PHYS_ADDR_WIDTH-1:0] req_addr;
  logic                        req_is_cxl;
  logic [2:0]                  req_access_type;
  logic                        req_ready;
  logic                        rsp_valid;
  logic [PHYS_ADDR_WIDTH-1:0] rsp_addr;
  logic                        rsp_fault;
  ceu_status_t                 rsp_status;
  logic                        rsp_ready;

  logic [15:0]                 avmm_address;
  logic                        avmm_read;
  logic                        avmm_write;
  logic [63:0]                 avmm_writedata;
  logic [7:0]                  avmm_byteenable;
  logic [63:0]                 avmm_readdata;
  logic                        avmm_readdatavalid;
  logic                        avmm_waitrequest;

  logic [XOR_KEY_WIDTH-1:0]   spdm_derived_key;
  logic                        spdm_key_valid;
  logic                        fault_irq;

  int pass_count;
  int fail_count;

  // Scenario constants
  localparam logic [5:0]  TOKEN  = 6'd9;
  localparam logic [5:0]  KEY    = 6'h15;
  localparam logic [5:0]  LAMVAL = TOKEN ^ KEY;
  localparam logic [63:0] OBJ    = 64'h0000_0001_0000_1000;
  localparam logic [63:0] OBJEND = OBJ + 64'h400;
  localparam logic [63:0] PAGE   = OBJ & ~64'hfff;

  // Hash of the 4KB page number - must match the CEU meta_hash.
  function automatic logic [11:0] tb_hash(input logic [63:0] addr);
    tb_hash = addr[51:40] ^ addr[39:28] ^ addr[27:16];
  endfunction

  capability_extension_unit dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic check(input string name, input logic cond);
    if (cond) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  task automatic wr(input logic [15:0] a, input logic [63:0] d);
    @(negedge clk);
    avmm_address = a; avmm_writedata = d;
    avmm_write = 1'b1; avmm_read = 1'b0;
    @(posedge clk);
    @(negedge clk);
    avmm_write = 1'b0;
  endtask

  // Issue one LAM-tagged access; returns fault + status + rsp_addr.
  task automatic access(input logic [63:0] a, input logic [2:0] atype,
                        output logic fault, output ceu_status_t sts,
                        output logic [63:0] ra);
    @(negedge clk);
    req_valid = 1'b1;
    req_addr = a | (64'(LAMVAL) << LAM_BIT_LO);
    req_is_cxl = 1'b1;
    req_access_type = atype;
    rsp_ready = 1'b1;
    @(posedge clk);
    req_valid = 1'b0;
    @(posedge clk);
    #1;
    fault = rsp_fault;
    sts   = rsp_status;
    ra    = rsp_addr;
    @(negedge clk);
    rsp_ready = 1'b0;
  endtask

  // Commit a meta entry for [OBJ, OBJEND) on PAGE: doorbells are
  // issued inline at each use site below (steps 3, 8, 9).

  logic        f;
  ceu_status_t s;
  logic [63:0] ra;

  initial begin
    rst_n = 1'b0;
    req_valid = 1'b0; req_addr = '0; req_is_cxl = 1'b0;
    req_access_type = '0; rsp_ready = 1'b0;
    avmm_address = '0; avmm_read = 1'b0; avmm_write = 1'b0;
    avmm_writedata = '0; avmm_byteenable = 8'hff;
    spdm_derived_key = '0; spdm_key_valid = 1'b0;
    repeat (4) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    // 1. Provision the bootstrap key.
    wr(MMIO_CEU_TOKEN_IN[15:0], KEY);
    wr(MMIO_CEU_CMD[15:0], CEU_CMD_SET_KEY);

    // 2. Legacy shadow entry: token-indexed slot covers the whole
    //    two-page region [PAGE, PAGE+0x2000) with RW.
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 0,  PAGE);
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 8,  PAGE + 64'h2000);
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 16,
       {50'b0, 1'b1, 1'b1, 3'b0, 3'b011, TOKEN}); // valid|cbit|RW

    // 3. Metadata tag entry: exact object bounds [OBJ, OBJEND), RW.
    wr(MMIO_META_PAGE,  PAGE);
    wr(MMIO_META_BASE,  OBJ);
    wr(MMIO_META_BOUND, OBJEND);
    wr(MMIO_META_CTRL, (64'(TOKEN) << 24) | (64'd3 << 16) |
                       (64'd1 << 15) | 64'(tb_hash(PAGE)));

    // 4. In-bounds access passes with the C-bit set.
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("in-bounds tagged access passes", !f);
    check("c-bit set on pass", ra[CBIT_POS] == 1'b1);

    // 5. Out-of-bounds within the same page (meta bounds violated,
    //    shadow bounds still fine) must FAULT with BOUNDS.
    access(OBJEND + 64'h10, 3'b011, f, s, ra);
    check("meta bounds violation faults", f);
    check("bounds status", s == CEU_STS_BOUNDS);

    // 6. Wrong page: tag-table miss with tag_miss_pass=1 (reset
    //    value) falls through to the shadow check -> passes.
    access(PAGE + 64'h1800, 3'b011, f, s, ra);
    check("tag miss falls through to shadow (pass mode)", !f);

    // 7. Strict mode: the same wrong-page access must FAULT.
    wr(MMIO_META_CFG, 64'd0); // tag_miss_pass = 0
    access(PAGE + 64'h1800, 3'b011, f, s, ra);
    check("tag miss faults in strict mode", f);
    wr(MMIO_META_CFG, 64'd1); // restore pass mode

    // 8. Permission: write-only meta entry rejects a read.
    wr(MMIO_META_PAGE,  PAGE);
    wr(MMIO_META_BASE,  OBJ);
    wr(MMIO_META_BOUND, OBJEND);
    wr(MMIO_META_CTRL, (64'(TOKEN) << 24) | (64'd2 << 16) |
                       (64'd1 << 15) | 64'(tb_hash(PAGE))); // W only
    access(OBJ + 64'h8, 3'b001, f, s, ra); // read
    check("perm violation faults", f);
    check("perm status", s == CEU_STS_PERM);

    // 9. Clear doorbell invalidates the entry: same address now falls
    //    through to the shadow check and passes again.
    wr(MMIO_META_CTRL, (64'd0 << 24) | (64'd0 << 16) |
                       (64'd0 << 15) | 64'(tb_hash(PAGE)));
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("cleared meta entry falls back to shadow", !f);

    // 10. Token revocation kills the object.
    wr(MMIO_CEU_TOKEN_IN[15:0], LAMVAL);
    wr(MMIO_CEU_ADDR_IN[15:0], 64'(TOKEN) << 4);
    wr(MMIO_CEU_CMD[15:0], CEU_CMD_REVOKE);
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("revoked token faults", f);
    check("revoked status", s == CEU_STS_REVOKED);

    if (fail_count == 0)
      $display("PASS: capcxl_ceu_meta");
    else
      $display("FAIL: capcxl_ceu_meta (%0d)", fail_count);
    $finish;
  end

endmodule
```

Delete the `program_meta` task stub entirely (it is unused; steps 3, 8
and 9 issue their doorbells inline).

- [x] **Step 2: Run the TB and confirm it fails**

Run:
```bash
verilator --binary --timing -Wall -Wno-fatal --Mdir /tmp/capcxl-ceu-meta-test \
  --top-module tb_capcxl_ceu_meta rtl/capcxl_pkg.sv \
  rtl/capability_extension_unit.sv rtl/tb/tb_capcxl_ceu_meta.sv \
  && /tmp/capcxl-ceu-meta-test/Vtb_capcxl_ceu_meta; echo "rc=$?"
```
Expected: compile OK, simulation FAILs (`meta bounds violation faults`
fails — the current CEU has no tag table), rc=1.

- [x] **Step 3: Implement the CEU changes**

In `rtl/capability_extension_unit.sv`:

1. Replace the shadow CAM (the `always_comb` block iterating over
`SHADOW_REG_COUNT`, currently lines ~200-219) with token-indexed
lookup:

```systemverilog
  // Token-indexed shadow lookup: the entry address IS the token, so
  // every live token owns a dedicated slot (no CAM, no collisions).
  shadow_reg_entry_t shadow_entry;

  always_comb begin
    shadow_entry       = shadow_reg_file[s1_token];
    shadow_token_match = shadow_entry.valid && shadow_entry.cbit;
    shadow_bounds_ok   = shadow_token_match &&
                         (s1_real_addr >= shadow_entry.base) &&
                         (s1_real_addr <  shadow_entry.bound);
    shadow_perms_ok    = shadow_bounds_ok &&
                         |(s1_access_type & shadow_entry.perms);
  end
```

2. Add the tag table, hash, and check helpers after the shadow
lookup:

```systemverilog
  //--------------------------------------------------------------------------
  // Metadata tag table (CHERI metadata reservation)
  //--------------------------------------------------------------------------
  meta_entry_t meta_table [META_TABLE_DEPTH];
  logic        tag_miss_pass;       // reset 1: miss falls through to shadow
  logic [63:0] mmio_meta_page;
  logic [63:0] mmio_meta_base;
  logic [63:0] mmio_meta_bound;

  function automatic logic [META_IDX_WIDTH-1:0] meta_hash(
    input logic [PHYS_ADDR_WIDTH-1:0] addr
  );
    meta_hash = addr[51:40] ^ addr[39:28] ^ addr[27:16];
  endfunction

  meta_entry_t meta_entry;
  logic        meta_hit;

  always_comb begin
    meta_entry = meta_table[meta_hash(s1_real_addr)];
    meta_hit   = meta_entry.valid &&
                 (meta_entry.page_base == s1_real_addr[PHYS_ADDR_WIDTH-1:12]);
  end

  logic meta_token_ok;
  logic meta_bounds_ok;
  logic meta_perms_ok;

  always_comb begin
    meta_token_ok  = meta_entry.token == s1_token;
    meta_bounds_ok = (s1_real_addr >= meta_entry.obj_base) &&
                     (s1_real_addr <  meta_entry.obj_bound);
    meta_perms_ok  = |(s1_access_type & meta_entry.perms);
  end
```

3. Integrate into the output-logic block: replace the
`end else if (s1_valid && s1_has_lam) begin ... end` chain with:

```systemverilog
    end else if (s1_valid && s1_has_lam) begin
      if (s1_revoked) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_REVOKED;
      end else if (!token_valid) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (!shadow_token_match) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (!shadow_bounds_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_BOUNDS;
      end else if (!shadow_perms_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_PERM;
      end else if (meta_hit && !meta_token_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (meta_hit && !meta_bounds_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_BOUNDS;
      end else if (meta_hit && !meta_perms_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_PERM;
      end else if (!meta_hit && !tag_miss_pass) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else begin
        rsp_addr[CBIT_POS] = 1'b1;
      end
    end
```

4. Extend the MMIO write block. Add to the reset clause:

```systemverilog
      for (int i = 0; i < META_TABLE_DEPTH; i++) begin
        meta_table[i] <= '0;
      end
      tag_miss_pass   <= 1'b1;
      mmio_meta_page  <= '0;
      mmio_meta_base  <= '0;
      mmio_meta_bound <= '0;
```

5. Widen the REVOKE shadow-index field (case `CEU_CMD_REVOKE`) from
`mmio_addr_in[7:4]` to the 8-bit index:

```systemverilog
              if (int'(mmio_addr_in[11:4]) < SHADOW_REG_COUNT) begin
                automatic int idx = int'(mmio_addr_in[11:4]);
                shadow_reg_file[idx].valid <= 1'b0;
              end
```

6. Add doorbell cases to the `case (avmm_address)` write block
(before the `default:` shadow-write arm):

```systemverilog
        MMIO_META_PAGE[15:0]:  mmio_meta_page  <= avmm_writedata;
        MMIO_META_BASE[15:0]:  mmio_meta_base  <= avmm_writedata;
        MMIO_META_BOUND[15:0]: mmio_meta_bound <= avmm_writedata;
        MMIO_META_CTRL[15:0]: begin
          automatic int idx = int'(avmm_writedata[META_IDX_WIDTH-1:0]);
          meta_table[idx].obj_base  <= mmio_meta_base;
          meta_table[idx].obj_bound <= mmio_meta_bound;
          meta_table[idx].page_base <= mmio_meta_page[PHYS_ADDR_WIDTH-1:12];
          meta_table[idx].token     <= avmm_writedata[29:24];
          meta_table[idx].perms     <= avmm_writedata[18:16];
          meta_table[idx].valid     <= avmm_writedata[15];
          mmio_status_reg <= {60'b0, CEU_STS_OK};
        end
        MMIO_META_CFG[15:0]:   tag_miss_pass <= avmm_writedata[0];
```

7. Add readback cases inside the MMIO read `case`, after the
`MMIO_REVOKE_BITMAP` arm:

```systemverilog
          MMIO_META_CFG[15:0]:   avmm_readdata <= {63'b0, tag_miss_pass};
          MMIO_META_PAGE[15:0]:  avmm_readdata <= mmio_meta_page;
          MMIO_META_BASE[15:0]:  avmm_readdata <= mmio_meta_base;
          MMIO_META_BOUND[15:0]: avmm_readdata <= mmio_meta_bound;
```

- [x] **Step 4: Run the TB to green**

Run the same verilator command as Step 2.
Expected: all `[PASS]` lines, final `PASS: capcxl_ceu_meta`, rc=0.

- [x] **Step 5: Run the structural contract**

Run: `python3 tools/test_capcxl_malloc_contract.py 2>&1 | tail -4`
Expected: all suites OK (the C-suite nm export test needs the Task 3
build artifacts, which exist by now).

- [x] **Step 6: Commit**

```bash
git add rtl/tb/tb_capcxl_ceu_meta.sv rtl/capability_extension_unit.sv
git commit -m "feat(rtl): CEU per-object metadata tag table with MMIO doorbells"
```

---

### Task 7: Full regression gates

**Files:**
- Verify: all of the above.

- [x] **Step 1: Run every suite**

```bash
make -C sw/runtime check
sw/runtime/preload_smoke.sh
python3 tools/test_capcxl_malloc_contract.py
python3 tools/test_capcxl_bar_path.py
python3 tools/test_capcxl_reset_contract.py
python3 tools/test_verify_cxl_x8x8.py
python3 tools/test_capcxl_timing_contract.py
git diff --check
```
Expected: every suite `OK` / `PASS`, `git diff --check` silent.

- [x] **Step 2: Quartus analysis-and-elaboration gate**

```bash
cat > /tmp/capcxl_ae.tcl <<'EOF'
project_open ia780i_golden_top_bbrev1 -revision ia780i_golden_top_bbrev1
if {[catch {execute_flow -analysis_and_elaboration} result]} {
    puts stderr "ANALYSIS_AND_ELABORATION FAILED: $result"
    project_close
    exit 1
}
puts "ANALYSIS_AND_ELABORATION OK"
project_close
exit 0
EOF
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  /opt/altera_pro/25.1/quartus/bin/quartus_sh -t /tmp/capcxl_ae.tcl
```
Expected: `ANALYSIS_AND_ELABORATION OK`, 0 errors.

- [x] **Step 3: Restore incidental Quartus churn and commit**

```bash
git checkout -- serv_req_info.txt 2>/dev/null || true
git add -A
git commit -m "feat: complete malloc ABI + CEU metadata reservation integration" \
  || echo "nothing to commit"
```

- [x] **Step 4: Report without re-fitting the FPGA**

Do NOT run a full Quartus fit (spec section 2): the Aug 5 seed-5 SOF
remains the programming artifact until a separate timing-closure
session. Report the gate outputs to the user.
