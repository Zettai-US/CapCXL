Window-command timing pipeline verification
===========================================

The root verilator/ and vcs/ directories preserve the first command pipeline
(S17). v18/ pins the later selected-generation pipeline and final boundary
fixtures. v20/ adds the SAT/footprint/context-checker pipelines. The current
cohort is v21/: two-cycle window CSR snapshots, a registered router boundary,
and cancellation of pending CSR target writes on timeout. The default
tools/audit_capcxl_window_pipeline.py checks v21 against current RTL.
Both simulators pass the unit, complete modeled backend and CSR tests; each
also detects eight window defects and a late-write CSR defect. This is simulation,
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
results/windows-20261020. Native hardware acceptance is tracked separately
under results/native-windows-20261020/s21.

The driver-async/ cohort exercises delayed MMIO completion in real Linux
6.18-rc5 + LAM KVM guests: three positive CPU-count variants, one completion
timeout/cleanup case, and five semantic driver mutations. All pass. It uses
guest RAM and a register model, with no native CXL device attached.

S18's complete board results are retained under board-checkpoints/s18. Actual
setup/recovery/removal fail at -0.342/-0.168/-0.008 ns, while all four custom
CDC checks pass. S20's subsequent STA has five setup pairs ending at the CSR
arbiter fault register, worst -0.030 ns. Recovery/removal are +0.216/+0.082 ns
and hold is nonnegative. All four custom CDC audits pass; the final reports
are under board-checkpoints/s20. S21 adds a registered router boundary on that path.
Its final board STA has zero actual violations: setup +0.006 ns, hold
nonnegative, recovery +0.463 ns and removal +0.097 ns. All four custom CDC
checks pass; reset provides 16 cycles against 10 required. S22's identical-source
seed comparison was stopped once these S21 checks passed. The complete S21
record is in board-checkpoints/s21. This is controlled laboratory acceptance;
the non-final device model, vendor NoClock and native Design Assistant findings
still prevent full vendor signoff. Small positive slack is not robust margin.
The standalone diagnostics do not replace those gates. S20's old runner used
actual seed 18, despite requesting 20. S21's parameterized runner uses verified
seed 21. Iteration labels alone must not be read as Fitter seeds.
The S21 window-only fit has +0.372 ns setup/+0.089 ns hold across five corners
at 450 MHz. This excludes its external I/O/reset paths and is not board closure.

v21/prior-failures preserves both simulators' initial object-test timeout
(an address-holding bug in the test driver) and the Verilator late-write
reproduction before the RTL fix. The dedicated negative controls reproduce
the latter defect on both simulators. v21's formal reports are reused from
v20 with unchanged source hashes, not a claim of new proofs for the CSR logic.

timing-diagnostics/ceu-predecode-study preserves an unadopted candidate.
Both variants include a registered upstream CSR boundary and pass internal
setup/hold checks. The original has +0.229 ns setup and 4,756 fitted ALMs;
predecode has +0.208 ns and 6,686 ALMs. Four CSR simulations and four selector
formal experiments pass their expected outcomes. check.py verifies the source
snapshots, reports and negative-control oracles. These are not board results.
