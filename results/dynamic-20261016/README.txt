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
