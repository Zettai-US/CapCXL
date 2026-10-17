Dynamic CEU directory cohort, 2026-10-16

hardware/baseline-failure is a FAILED 31.029296875 GiB run on the installed
32 GiB context-CEU image. It contains three valid read/write samples, but the
pointer-ring readback failed and no dependent-load latency was measured.
Do not aggregate it as a successful full benchmark or a new-directory result.

hardware/ring-audit.* reconstructs the entire deterministic ring read-only.
hardware/cell-test.* reproduces the same DPA/bit failure with independent
walking-bit/random patterns. hardware/spare-cell-test.* validates the chosen
replacement neighbourhood. No candidate directory SOF has been programmed yet.

simulation/ contains functional evidence only. See docs/CAPCXL_DYNAMIC_DIRECTORY.txt
for geometry, format, management semantics, limits and pending hardware gates.

hardware/dram-31g is the completed 31.029296875 GiB ordinary-DRAM control
(three repetitions, CPU 2/NUMA 0, original benchmark binary and seed).
Read: 7.3073976677 GB/s; store/writeback: 1.0356272911 GB/s; dependent
loads plus bounds check: 369.5505116 ns, medians across three run means.
Anonymous DRAM mapping page geometry was not forced or captured; these
are complete software-kernel measurements, not isolated media latency.
This passing DRAM control does not repair the failed CXL baseline.

hardware/metadata-storage passes three complete candidate-record patterns over
the proposed tail region [33317453824,34358624256): 32,536,576 records in each
of two replicas, 3,123,511,296 bytes checked; 195 AER files unchanged. This is
an old-ABI-2 backing-store test, not execution of the new object CEU. Its C
program refuses ABI 3, where ordinary host access to that region is denied.

iterations/s13 preserves the FAILED routed 450 MHz iteration: worst setup
slack -0.504 ns, 180,181 violating pairs across the enumerated timing groups.
CSR/key/FIFO/BAR crossing audits and fitted object retention pass separately.
This iteration was not assembled or programmed.
iterations/s14 contains the revised control/response pipeline sources and
four functional cases plus the actual CSR fabric in both Verilator and VCS.
Its completed full-board fit retains 37 directory M20Ks and 34,240 logical
cache bits, but setup still fails: -0.290 ns and 33,770 enumerated violating
start/end pairs across corners. All enumerated paths and reports are retained;
this is not hardware acceptance and no S14 SOF was assembled or programmed.
Scoped CSR/key/FIFO/BAR checks pass. evidence-audit-negative-controls-s14.json
records three rejected semantic mutations with recomputed archive hashes;
these are offline auditor tests, not fabricated hardware measurements.
