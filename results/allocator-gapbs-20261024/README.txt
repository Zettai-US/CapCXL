Allocator/GAPBS optimization cohort, 2026-10-24
==============================================

Native machine: 6787p, accepted S21 image and 6.18-rc5 LAM boot.
No reboot, driver reload or FPGA change occurred in this cohort.

native-off, native-required: compact 32-byte native allocator, three runs each.
kvm-positive: the same allocator, actual CPU LAM with modeled RAM/MMIO.
kvm-ignore-local-tag, kvm-omit-destroy-r2, kvm-omit-zero-r2: named semantic
mutations detected in the KVM model, never deployed on native CXL.
graph-negative-r2: nine warmed permission/withdrawal checks in DRAM only.
smoke: 80 small graph jobs; excluded from the formal performance matrix.
formal: 800 jobs, four variants x four memory/LAM modes x ten graph
configurations x five repetitions. One job contains two Linux processes.
upstream: six disagg-shmem-allocator capcxl-v2 suites in release and sanitizer
builds. POSIX/mock tests, not native FPGA acceptance of that upstream branch.
integration-build: clean compilation of all five workload families, not
additional application performance measurements.

Excluded setup/build attempts are preserved:
  kvm-omit-destroy: mutation scaffold failed -Werror on an unused variable;
    no guest execution. The corrected -r2 build reaches the intended oracle.
  graph-negative: missing CPU assignment stopped in fixture setup; no graph
    access check was reached. The corrected -r2 run pins the intended CPUs.
These are not counted as semantic controls that detected an implementation bug.

baseline-suite.tar.gz holds the complete frozen baseline needed by the builder.
suite-evidence.tar.gz holds the exact prepared sources, old/new runtimes,
matched graph binary, library/object artifacts and manifests. It also includes
the original PGAS archive used for linking. allocator-source.tar.gz contains
upstream tracked sources, omitting their tracked prebuilt build/* products;
allocator-source.json preserves hashes for all upstream tracked files.
source-used contains the runners and build/analysis tools used here.
Kernel/initrd/module binaries for KVM are identified by their original hashes;
they are retained on 6787p but not duplicated in this source archive.

Validate all evidence and regenerate the paired CSV and JSON:
  python3 tools/audit_capcxl_allocator_gapbs.py
Generate vector paper companion figures:
  python3 papereval/export_allocator_gapbs.py
See docs/CAPCXL_ALLOCATOR_GAPBS_OPTIMIZATION.txt for semantics and reproduction.

The compact record is private bookkeeping, not a 32-byte wire capability.
The index cache copies only immutable CSR indices into private DRAM; its fill
is timed, and original PGAS permission checks are retained. Native grants
remain arena-level, LAM remains a local handle, and the host kernel is trusted.
No per-load key transport, independent byte-level FPGA grants, hardware CEU
ablation or full mutable/distributed GAPBS deployment is established here.
