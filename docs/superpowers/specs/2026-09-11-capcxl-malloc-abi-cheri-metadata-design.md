# CapCXL malloc ABI with CHERI Metadata Reservation — Design

**Date:** 2026-09-11
**Status:** Approved design; implementation plan to follow.
**Depends on:** CEU RTL (`rtl/capability_extension_unit.sv`, `rtl/capcxl_pkg.sv`),
HDM interceptor (`rtl/capcxl_hdm_interceptor.sv`), runtime
(`sw/runtime/`), driver memdev/HDM/DAX registration
(`cxl/drivers/cxl/cxl_type2_accel.c`).

---

## 1. Goal

Provide a malloc-ABI-compliant allocator whose live allocations carry
CHERI-style capability metadata **reserved in the CapCXL hardware** (the CEU),
so that:

1. Any C-linked program (via `LD_PRELOAD`) or LLVM-pass-compiled program gets
   standard `malloc` semantics from an arena served out of CXL device memory
   (HDM/devdax).
2. Every tagged allocation has its bounds, permissions, and revocation token
   stored in dedicated hardware metadata storage before the pointer is handed
   out — out-of-band of the user data, per CHERI allocator convention.
3. The existing 16-slot shadow-register collision bug is fixed as a side
   effect of the new token-indexed shadow file.

## 2. Non-goals

- No full CHERI ISA: pointers remain x86-64 LAM-tagged; the CEU bounds check
  is the capability enforcement, not per-pointer hardware caps.
- No kernel driver changes (devdax mmap path already works).
- No Quartus re-fit in this project: RTL changes are gated by analysis and
  elaboration plus testbenches; re-closing timing on the seed-5 image is a
  separate follow-up (the Aug 5 SOF remains the programming artifact).
- No multi-arena NUMA balancing; one arena, one mutex (research prototype).

## 3. Architecture

```
 application (LD_PRELOAD or LLVM pass)
        │  malloc / free / …                      user pointer
        ▼                                         (LAM bits 62:57 = token
 ┌────────────────────────────────┐                XOR key)
 │ capcxl_malloc.c (runtime)      │
 │  size-class free lists over    │
 │  HDM arena; per-object header  │
 │  {magic,size,token,flags}      │
 │  OUTSIDE returned bounds      │
 └───────┬───────────────┬────────┘
         │ mmap          │ MMIO doorbells
         ▼               ▼
   /dev/dax0.0     CEU shadow file (64 entries, token-indexed)
   (HDM window)    CEU metadata tag table (4096 entries, PA-hash-indexed)
         │               │
         └─── host loads/stores to HDM ───► capcxl_hdm_interceptor ──► CEU
                                          (every host HDM access is checked)
```

### 3.1 Memory source

- Default: mmap the devdax device (`CAPCXL_DAX_PATH`, default
  `/dev/dax0.0`) — the HPA window advertised by the HDM decoder.
  Allocations here are hardware-enforced.
- Fallback (`CAPCXL_MALLOC=off`, or DAX unavailable): anonymous host-DRAM mmap
  arena. ABI-compliant; headers still out-of-band; CEU cannot observe host
  DRAM traffic, so enforcement is software-only. The spec explicitly notes
  the current runtime's LAM tagging of host `malloc()` regions is decoration —
  the CEU sits on the HDM path only.
- User allocations are served from the runtime's own arenas; libc `malloc`
  is used only as the explicit exhaustion fallback (§3.4), never implicitly.
  Runtime-internal bookkeeping uses the raw arena (no recursion).

### 3.2 Allocation layout

```
 offset 0            16B              16B
 ┌───────────────────┬───────────────────────────────────┐
 │ header {magic,    │ user data …                       │
 │  size, token,     │                                   │
 │  flags}           │                                   │
 └───────────────────┴───────────────────────────────────┘
                      ^ returned pointer: 16B-aligned
                        (CHERI capability alignment)
```

- The header lives **outside the returned bounds**. For HDM objects the CEU
  tag-table bounds make out-of-band metadata unreachable through the returned
  pointer; for fallback objects it is unreachable only by discipline.
- Header: `{u32 magic, u32 flags, u64 size}` + token in flags bits; 16 bytes
  exactly, preserving 16B alignment of the user pointer.

### 3.3 ABI surface

Implemented in `sw/runtime/capcxl_malloc.c`, exported from
`libcapcxl_malloc.so` (LD_PRELOAD) and also linked directly by the LLVM pass
path:

`malloc`, `calloc`, `realloc`, `free`, `aligned_alloc`, `posix_memalign`,
`memalign`, `valloc`, `pvalloc`, `malloc_usable_size`.

### 3.4 ABI semantics

- `malloc(0)` returns a unique, freeable pointer.
- `calloc` multiplies in `size_t`; overflow → `NULL` + `ENOMEM`.
- `realloc(NULL, n)` ≡ `malloc(n)`; `realloc(p, 0)` frees and returns a
  unique pointer (glibc-compatible); growth within the same size class keeps
  the token and hardware metadata; otherwise allocate-move-free with revoke of
  the old token.
- `free(NULL)` is a no-op. Free of a pointer whose header magic is absent is
  forwarded to the real allocator via `dlsym(RTLD_NEXT, "free")` (lazily
  cached) — covers pre-preload allocations.
- Double-free is detected from header state; the second free faults the
  region (token revoked) rather than corrupting the free list.
- `malloc_usable_size` returns the registered size (≥ requested).
- Alignment: base pointers 16B-aligned; `aligned_alloc`/`posix_memalign`
  honor any power-of-two `alignment` by padding the header span.
- Arena exhaustion: forward to libc (`malloc`/`free` pair, untagged, flagged
  in the header) so the process keeps running; `CAPCXL_REQUIRE=1` turns this
  into `NULL`+`ENOMEM` (fail-closed, matching existing runtime policy).

## 4. Hardware: CEU changes

### 4.1 Shadow register file — token-indexed, 64 entries

- `capcxl_pkg.sv`: `SHADOW_REG_COUNT` 16 → 64.
- The parallel "match any shadow register whose token field equals the
  request token" CAM becomes **direct indexing**: entry address = decoded
  token (6 bits). Entry layout unchanged (base, bound, token, perms, enable).
- This makes all 63 non-zero tokens simultaneously live with zero collision;
  the round-robin slot reuse in today's runtime (which can silently overwrite
  a live region's bounds) becomes structurally impossible.

### 4.2 Metadata tag table (the CHERI metadata reservation)

- New 4096-entry BRAM table inside the CEU, clocked with the CEU.
- Index: hash of the HDM physical page number (e.g. XOR-fold of PA[51:12]).
- Entry: `{valid, page_base[PA], obj_base[PA], obj_bound[PA], token[6],
  perms[3]}`.
- Inline check in the CEU stage-2 pipeline (in addition to, and after, the
  existing token/revoke checks):
  1. `idx = hash(req PA page)`; read entry.
  2. If `!valid` or `page_base != req page base` → tag-table miss.
  3. Miss behavior: `tag_miss_pass` MMIO bit (default 1) → fall through to
     the existing token-shadow bounds check; strict mode (0) → FAULT.
  4. Hit: require `token == LAM-decoded token`, `obj_base ≤ addr <
     obj_bound`, permission bits include the access type; else FAULT with
     captured address/reason (existing fault capture path).

### 4.3 MMIO programming protocol

New doorbell registers appended to the CEU MMIO map (base offsets after the
existing shadow block):

- `MMIO_META_IDX` (write) — selects an entry.
- `MMIO_META_BASE`, `MMIO_META_BOUND`, `MMIO_META_CTRL` — payload; writing
  CTRL commits the entry (valid+token+perms; CTRL write with valid=0 clears).
- Ordering rule for the runtime: program the tag entry **before** returning
  the tagged pointer, clear it **before** the memory returns to the free
  list (frees release the tag first, then enqueue).

### 4.4 Page discipline (collision avoidance)

- Tagged allocations: the allocator reserves whole 4KB HDM pages; one tagged
  object per page (object at page start; objects larger than a page reserve
  all spanned pages and the entry covers the span). Distinct live tagged
  objects therefore never share a hash index target.
- Untagged/bulk allocations share pages freely; they are header-protected
  only (software).

## 5. Runtime ↔ LLVM pass

- `__capcxl_register_region` / `__capcxl_revoke_region` remain exported for
  the existing pass and workloads, re-implemented on top of the new engine
  (region ≡ tagged allocation of `size` at `ptr`).
- The pass is otherwise unchanged for this project; re-pointing it at the
  allocator entry points directly is follow-up work once workloads link the
  preload.

## 6. Error handling summary

| Condition | Behavior |
| --- | --- |
| DAX device missing / mmap fails | host-DRAM fallback arena, `hw_metadata=0` in stats |
| CEU MMIO absent (`CAPCXL_ENABLE` unset) | tag entries tracked in software mirror only; ABI unaffected |
| Tag-table hash collision (defensive) | refuse to tag (leave object untagged, header-only), log |
| Token exhaustion (>63 live tagged) | allocate untagged (header-only); `CAPCXL_REQUIRE=1` → NULL+ENOMEM |
| CEU status != OK after MMIO program | untag the object; `CAPCXL_REQUIRE=1` → fault path |
| free of foreign pointer | forward to real free via `RTLD_NEXT` |

## 7. Testing

1. **C ABI conformance suite** (`sw/runtime/test_capcxl_malloc.c` or
   `tests/`): malloc(0), alignment (incl. aligned_alloc powers of two),
   calloc zeroing + overflow, realloc matrix (grow/shrink/same-class/0/NULL),
   free(NULL), double-free detection, usable_size ≥ size, malloc_usable_size
   after realloc, arena exhaustion → libc fallback (and REQUIRE → NULL),
   interposition smoke (`LD_PRELOAD` on a program that only calls
   printf/strdup), all green **without** FPGA hardware.
2. **Fake-BAR MMIO logging**: when `CAPCXL_MMIO` points at a memfd-backed
   "BAR", the suite asserts the exact doorbell sequence per malloc/free
   (program-before-return, clear-before-reuse) — the metadata reservation
   protocol, testable on the host.
3. **Verilator testbench** (`rtl/tb/tb_capcxl_ceu_meta.sv`): program an entry
   via the MMIO doorbells; in-bounds access → pass; out-of-bounds → FAULT;
   revoked token → FAULT; wrong-page key → miss behavior per `tag_miss_pass`;
   strict-mode miss → FAULT.
4. **Python structural checks** (`tools/test_capcxl_malloc_contract.py`):
   package constants (`SHADOW_REG_COUNT == 64`, tag-table depth/index width),
   MMIO map offsets consistent between runtime header and RTL package,
   exported symbol list matches the ABI surface.
5. **Gates**: full Python battery, `git diff --check`, Quartus
   analysis-and-elaboration on the modified RTL (0 errors required).

## 8. Risks

- Tag-table lookup adds a BRAM read to the CEU inline path; acceptable for
  the prototype, but it will perturb the HDM-interceptor timing closure —
  hence the explicit decision to defer the full re-fit.
- devdax mappings fault at device page granularity; the arena reserves the
  mapping up front so runtime faults are bounded at startup.
- LD_PRELOAD interposition interacts poorly with programs that dlopen
  allocators or override weak malloc symbols themselves; documented, not
  solved.
