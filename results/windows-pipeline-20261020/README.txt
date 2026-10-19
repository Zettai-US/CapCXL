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
pipeline fixes. The full-board timing/CDC/reset gates remain mandatory.

The 6787p driver stage and unchanged-driver KVM evidence are recorded in
results/windows-20261020. No ABI-4 native SOF has been accepted or programmed.
