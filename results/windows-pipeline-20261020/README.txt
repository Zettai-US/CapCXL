Window-command timing pipeline verification
===========================================

The root verilator/ and vcs/ directories preserve the first command pipeline
(S17). v18/ pins the later selected-generation pipeline and final boundary
fixtures. tools/audit_capcxl_window_pipeline.py checks v18 against current RTL.
Both simulators pass the unit, complete modeled backend and CSR tests; each
also detects five distinct injected functional defects. This is simulation,
not native hardware acceptance.

The timing-diagnostics/ directory records independent 450 MHz physical fits
of the window block. Its virtual data pins and excluded external I/O paths
make it useful for internal path diagnosis only. S16b fails setup at -1.241 ns
on key_arg to key-table writeback. S17 fails at -0.298 ns on selected generation
read/increment/writeback. Full board S16 was superseded; S18 includes both
pipeline fixes. S18b has positive internal setup/hold margins of +0.250/+0.092
ns across the five reported corners. The S18 diagnostic first stalled in
the bundled tcmalloc allocator; a one-worker retry completed. This diagnostic
uses the same synthesizable RTL as the full-board S18 candidate. The full-board
timing/CDC/reset gates remain mandatory.

The 6787p driver stage and unchanged-driver KVM evidence are recorded in
results/windows-20261020. No ABI-4 native SOF has been accepted or programmed.

The driver-async/ cohort exercises delayed MMIO completion in real Linux
6.18-rc5 + LAM KVM guests: three positive CPU-count variants, one completion
timeout/cleanup case, and five semantic driver mutations. All pass. It uses
guest RAM and a register model, with no native CXL device attached.
