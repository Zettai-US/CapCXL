# Tigon on CapCXL

This directory contains the Tigon sources used by the CapCXL application
experiments, with the existing CapCXL instrumentation applied. A normal clone
of CapCXL now includes these sources; the private workload-source bundle is no
longer needed for Tigon. The allocator build remains a separate prerequisite.

The import comes from `Zettai-US/Splash` commit
`6996e71c0de57c861935222e438786884044555c`, directory `workloads/tigon`.
[CAPCXL_PROVENANCE.json](CAPCXL_PROVENANCE.json) records original and imported
file hashes, the nine instrumented/build files, and omitted prebuilt kernel,
firmware, executable and historical result artifacts. Original license and
attribution files are preserved. The upstream README and emulation scripts
describe the original environment; use the instructions here for CapCXL.

## Build

Run from the CapCXL repository root. The tested toolchain uses Clang/LLD 15,
CMake, and development packages for jemalloc, glog and gflags. Set
`CAPCXL_ALLOCATOR_ROOT` to the prepared Kaustav allocator bundle described in
[CAPCXL_ALLOCATOR.txt](../../../docs/CAPCXL_ALLOCATOR.txt). It must contain
`upstream/include/` and `bin/{shm_alloc,shm_cap,shm_ns}.o`; the original Rust
`libcxlalloc_static.a` is not needed.

```sh
cmake -S sw/workloads/tigon -B build/tigon-run/build \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
  -DCAPCXL_ALLOCATOR_ROOT=/path/to/prepared-allocator
cmake --build build/tigon-run/build --target bench_ycsb bench_tpcc -j4
```

CMake compiles the maintained [allocator adapter](../tigon_cxlalloc.cpp)
directly. There is no second copy to update in this directory. The published
permission-cache timings used an earlier adapter snapshot; those exact sources
remain in `results/permission-cache-20261013/`. This build includes subsequent
fork-prepare hardening, whose correctness was tested separately.

## Run the guarded permission-cache experiment

The benchmark is a single-process TwoPLPasha YCSB RMW workload with full
premigration and NoOP coherence. It uses an existing accepted device; compiling
or running the workload does not require reprogramming the FPGA or rebooting.

Stage the runner inputs next to the build:

```sh
cp sw/workloads/run_guarded.py sw/workloads/tigon_cxlalloc.cpp build/tigon-run/
cp tools/capcxl_kernel_log.py build/tigon-run/
python3 sw/workloads/run_permission_cache.py \
  --root build/tigon-run --output build/tigon-cache-results \
  --native-acceptance /path/to/full-acceptance/result.json
```

The DAX arm overwrites its test arena. Use an exclusively owned, accepted DAX
device; the guard checks ownership, boot/image identity, CEU readiness and PCIe
error counters. This command runs paired DRAM/DAX controls with application
checks off, uncached and cached. `--large-only --cache-entries 65536` selects
the separate larger-capacity experiment. The default is seven paired repeats.

The environment controls the maintained adapter: `CAPCXL_BACKEND=dram|dax`,
`CAPCXL_APP_CHECK=0|1`, and `CAPCXL_PERM_CACHE_ENTRIES=0|power-of-two` (maximum
65536). The guarded runner sets these per case. Permission caching is off by
default; hardware SAT/context CEU remains active in every device arm.

The trusted adapter retains a shared lock, checks full object bounds and rights,
invalidates on mutations, and disables caching before fork. Fork requires
quiescent adapter users. It does not enforce arbitrary pointer dereferences or
distributed object lifetimes. TPCC is a build target; the published cache
experiments measure YCSB. See the [cache contract](../../../docs/CAPCXL_PERMISSION_CACHE.txt)
and [measured results](../../../results/permission-cache-20261013/README.txt).

## Shared-object revision (source/local tests, 2026-10-14)

`CAPCXL_TIGON_FUSE_OBJECTS=1` combines fresh TwoPLPasha metadata/data pairs,
retaining separate bounds and retirement. The default is `0`; reused SCC data
keeps the separate path. Both subranges share physical-object permissions.
`CAPCXL_DIR_CAPACITY` independently selects directory capacity; its default is
still 1,048,576. `CAPCXL_SHM_NAME` isolates POSIX test arenas. These controls do
not change the fixed hardware SAT. Current CMake also honors explicit compilers;
the new local validation builds YCSB/TPCC with Clang/LLD 18.

See the [contracts and reproduction guide](../../../docs/CAPCXL_SHARED_OPTIMIZATION.txt)
for actual metadata savings, allocator tests and limitations. The eight new
YCSB runs validate local content and storage accounting, not CXL speedup or
serializability. Original import hashes remain historical; post-import revisions
have their own hashes in the provenance manifest. The separately implemented
multiprocess hybrid kernel is not a multi-host Tigon measurement.
