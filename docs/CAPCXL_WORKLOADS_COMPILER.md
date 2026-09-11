# CapCXL Workload and Compiler Bring-Up

This adds the missing software path above the existing CEU RTL:

1. A host runtime initializes the CEU, generates a bootstrap key, programs shadow registers, and revokes tokens.
2. An LLVM pass instruments allocation sites and emits calls into the runtime.
3. Workload scripts compile Redis, Memcached, MongoDB, GAPBS, and an AMX LLM target with the pass enabled.

## Build the Runtime and Pass

```bash
make -C sw/runtime
cmake -S compiler/CapCXLPass -B build/capcxl-pass
cmake --build build/capcxl-pass -j"$(nproc)"
```

Smoke test without hardware:

```bash
clang -O0 \
  -fpass-plugin="$PWD/build/capcxl-pass/CapCXLPass.so" \
  -Xclang -disable-O0-optnone \
  examples/capcxl/sample_alloc.c \
  build/capcxl-runtime/libcapcxl_runtime.a -pthread \
  -o build/capcxl-sample

CAPCXL_DEBUG=1 ./build/capcxl-sample
```

If this local Clang build hits the observed optimizer assertion at `-O1` or
`-O2`, use `-O0 -Xclang -disable-O0-optnone` for bring-up. The pass still
emits the CEU calls at `-O0` with that flag.

Run against the CEU BAR:

```bash
sudo CAPCXL_ENABLE=1 \
  CAPCXL_ENABLE_LAM=1 \
  CAPCXL_PF0_BDF=0000:15:00.0 \
  CAPCXL_DEBUG=1 \
  ./build/capcxl-sample
```

Inspect runtime/CEU status:

```bash
CAPCXL_ENABLE=1 CAPCXL_PF0_BDF=0000:15:00.0 \
  build/capcxl-runtime/capcxl_keyctl
```

## Runtime Bootstrap

On first initialization, `__capcxl_runtime_init()` does this:

1. Optionally enables Intel LAM with `CAPCXL_ENABLE_LAM=1`.
2. Optionally requests AMX tile state with `CAPCXL_AMX=1`.
3. Maps the CEU BAR from `CAPCXL_MMIO`, or from
   `CAPCXL_PF0_BDF`/`CAPCXL_PF0_RESOURCE` when `CAPCXL_MMIO` is not set.
4. Generates a nonzero 6-bit bootstrap key, or uses `CAPCXL_KEY=0xNN`.
5. Writes the key through `CEU_TOKEN_IN` and `CEU_CMD_SET_KEY`.
6. For each instrumented region, allocates a token, computes `LAM = token XOR key`, writes a CEU shadow slot, and returns a LAM-padded pointer.

This is a bring-up key path. For production, replace the MMIO key write with SPDM/DOE key exchange and have the runtime consume the same derived session key as the CEU.

## CEU Shadow ABI

The CEU inline path now binds the decoded token to a shadow register before allowing access:

- LAM bits `[62:57]` decode as `token = LAM XOR key`.
- CXL requests without LAM bits fault; local non-CXL untagged requests pass through.
- A tagged request must match a valid shadow entry with the same token, then pass base/bound and RWX permission checks.
- Bounds compare uses the real address with LAM stripped and C-bit clear. The response address gets C-bit `57` set only after token, bounds, and permission checks pass.

`CEU_CMD_SET_SHADOW` uses this metadata layout in `MMIO_CEU_TOKEN_IN`:

```text
bits [5:0]   token
bits [8:6]   RWX permissions
bit  [12]    cbit enable
bit  [13]    valid
bits [19:16] shadow index
```

`MMIO_CEU_ADDR_IN` carries the real base address and `MMIO_CEU_ADDR_OUT` carries the exclusive bound. Do not encode the index into base-address low bits.

## LLVM Instrumentation

The pass instruments:

- `malloc`, `calloc`, `aligned_alloc`, `mmap`, and C++ `new` as protected region creation.
- `free`, `munmap`, and C++ `delete` as revocation.
- `realloc` through `__capcxl_realloc()` so failed realloc keeps the old capability valid.
- Common kernel/control calls such as `mprotect`, `madvise`, `read`, and `write` by stripping LAM bits before the call.
- `main` with an explicit runtime init call.

The default runtime only tags allocations at least `CAPCXL_MIN_REGION=4096` bytes. Set `CAPCXL_MIN_REGION=0` to tag every allocation during focused tests.

## Build Workloads

All scripts expect the source tree path as their only argument:

```bash
workloads/build_redis.sh /src/redis
workloads/build_memcached.sh /src/memcached
workloads/build_gapbs.sh /src/gapbs
workloads/build_mongodb.sh /src/mongo
workloads/build_llm_amx.sh /src/llama.cpp
```

Run a compiled workload through the runtime environment:

```bash
workloads/run_capcxl_workload.sh /src/redis/src/redis-server /tmp/redis.conf
workloads/run_capcxl_workload.sh /src/memcached/memcached -m 4096 -t 8
workloads/run_capcxl_workload.sh /src/gapbs/bfs -g 27 -n 16
CAPCXL_AMX=1 workloads/run_capcxl_workload.sh /src/llama.cpp/build-capcxl-amx/bin/llama-cli -m model.gguf -p "test"
```

## Practical Constraints

- The current CEU exposes 16 shadow slots, so the runtime rotates slots for large active workloads.
- Tokens are 6 bits because the RTL uses LAM bits `[62:57]`.
- The runtime defaults to untagged pointers unless LAM is enabled or `CAPCXL_FORCE_TAGS=1` is set.
- The hardware enforcement path requires LAM for CXL requests; use `CAPCXL_ENABLE_LAM=1` for real CXL runs.
- Redis and Memcached are straightforward. MongoDB has a large SCons build and may need project-specific allocator flags. AMX LLM inference depends on the backend actually emitting AMX kernels; the script enables AMX compiler flags and runtime tile permission.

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

Foreign pointers (allocated before the preload, by ld.so/libc
internals, or by the exhaustion fallback) are detected by arena
membership - their headers are never probed - and forwarded to libc.

Env knobs: `CAPCXL_MALLOC=off|dram` (disable / host-DRAM arena),
`CAPCXL_ARENA_BYTES`, `CAPCXL_DAX_PATH`, `CAPCXL_TAG_MIN`,
`CAPCXL_FAKE_HDM=1` (tag the fallback arena so the doorbell protocol
is testable without a devdax device), `CAPCXL_REQUIRE=1` (fail closed
on exhaustion/tagging failure).

Host-side conformance: `make -C sw/runtime check`. The CEU RTL side
has its own testbench (`rtl/tb/tb_capcxl_ceu_meta.sv`), run via
`python3 tools/test_capcxl_malloc_contract.py`.
