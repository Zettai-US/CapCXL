# Bounded CSR response repair and all-segment capture

## Current Result

The two confirmed silent/indefinite response paths have been repaired in the
source on giga:/root/CapCXL-type3-mem-push (branch type3-mem). Three RTL simulations
pass with assertions enabled. Project Python regression: 82 total, 81 passed,
one skipped.
The six-instance acquisition/export orchestration passes with a mock STP API.
Full synthesis passes and exact reports connect all 9448/9448 requested inputs.
Full fitter and multicorner timing qualification pass, followed by actual
six-collector sampling-clock enumeration. SOF assembly and RBF conversion pass
with zero errors/warnings. A later approved temporary board load and single
write capture reproduced Completion Timeout/DPC without a matched completion.
See REAL_COMPLETION_CAPTURE_20260918.md for raw receipts and the successful
read control that also failed to trigger RX probes.
The PF0 configuration-write timeout is not yet repaired
or causally attributed to these two external CSR paths.

## Changes

- PF1 now follows the vendor pf1_ucsr_wrapper two-state transaction contract:
  an offered read/write receives a finite response/acknowledgement phase.
  Reset prevents acceptance and discards the pending offer. Reserved user
  configuration reads return zero; the empty extension terminates at 200e00.
  BAR2 is read-only: CapCXL identity at offset zero, zero feature bits at eight,
  reserved elsewhere. Identity reads respect byte enables. No standard AER
  register or PCIe completion generator was replaced.
- PRIVATE_CSR_ENABLE defaults to one for compatibility. Memory-only private
  BAR routing sets it to zero, so removed CEU/SAT routes are not selected.
  Identity remains available, feature bits are zero and reserved local accesses
  complete. The sideband CAFU router sets it to zero in both modes because its
  private targets are disconnected; full-mode private BAR routing remains enabled.
  Existing component capability and HDM register mapping is preserved.
- Each of the four RX parser segments now has its own basic trigger collector.
  The CAM write-decode collector and SBR AVMM collector remain separate native
  clock domains. All six are queued with run_multiple_start/run/run_multiple_end.
  The RX runtime helper enables each independent receive condition, without
  changing fitted ports or clocks. No unqualified OR condition is in the image.
- The generator removes unrelated advanced storage conditions inherited from
  example templates. Build checks reject reserved error markers and unused
  advanced trigger inputs. The first new build failed on inherited template
  storage conditions and was not loaded; its logs are retained.
- The first fitter stopped at the detail reset-pin cardinality check. A licensed
  post-synthesis query proves stage 0, stage 1 and one stage-1 ~SynDup observation
  copy for each PF. The diagnostic SDC now accepts only those exact topologies
  and excepts only POR-to-clrn paths; stage-to-stage/copy D paths stay timed.
  A mock constraint regression rejects missing stages, unknown copies and D pins.
  The refit reuses synthesis only after every non-SDC source hash and the manifest
  match the successful baseline exactly. No period, uncertainty or data-path
  timing requirement was changed.
- Source hashes now include PF1, router and capture generators, not only the
  top-level and detail monitor. Prior qualified SOF/RBF/STP files were retained
  in logs/fix-20260918-baseline before output files were reused.
- The host reproduction helper describes configuration writes as non-posted,
  consumes each root-owned identity attestation atomically before the single
  write, and checks the root again after a 200 ms guard. A clean host return
  remains explicitly separate from matched device-side completion proof.

## Reproduction

Run in the complete remote checkout, not this partial local evidence bundle:

```bash
bash tools/test_cfg_completion_rtl.sh logs/new-rtl-regression
bash tools/qualify_cfg_completion.sh logs/new-build-qualification
```

For the six-instance definition, acquisition/export scripts need this optional
instance-list argument (omitting it retains the historical three-instance default):

```text
cfg_path_0 cfg_path_1 cfg_path_2 cfg_path_0_rx1 cfg_path_0_rx2 cfg_path_0_rx3
```

The qualification script never assembles, loads, resets or flashes the board.
The source QSF retains the vendor QIP/library bindings and the prior reviewed
clock/reset constraints. Maximum compile workers: eight.

## New Artifact

Remote RBF:
`/root/CapCXL-type3-mem-push/output_files_type3_cfgtrace/ia780i_type3_cfgtrace_resetcopy_20260918.rbf`

Local RBF: `images/ia780i_type3_cfgtrace_resetcopy_20260918.rbf`.
Transferred copy SHA-256 matches the remote image:
`fd8a9efac311e5abcaeaadb4aea2135bcb17fe6b9c091f3ca29debf2b87aa241`.

SOF SHA-256:
`2c04ab60d2e9c012b6e83085b15f5171b3f3e7cf00ada0c6a26eebe0568ff036`.
Matching STP SHA-256:
`622d308b7476888360c9c7d4d5f3f381a664e1f28403f92469a7723ab55b667b`.
The definition is saved in the qualification receipt directory alongside the
manifest; do not use the old three-collector STP with this image.

Assembler completed 2026-09-18 06:21:47 UTC (58 seconds); PFG completed
06:22:06 UTC (16 seconds). Both report zero errors and zero warnings.
Pre/post-assembly source hash checks pass for all nine recorded source files.
The original qualified SOF/RBF/STP baseline remains separately retained.

The subsequent user request authorized temporary loading and the single bounded
configuration-write capture. Those operations were performed with six actual
PRE states, fresh attestation and immediate stop on containment. They failed
to prove a completion; the source fixes remain distinct from board correctness.

## Evidence And Limits

- Final fitter: zero errors, 440 warnings, elapsed 00:33:50. Multicorner
  reported-slack gate: 691 records, minimum 0.000 ns, no negative slack/TNS,
  no invalid clocks and no missing native setup/hold/recovery/removal checks.
  HIP setup slack is 0.003 ns with zero TNS: passing but with very little margin.
  The native unconstrained-path summary has zero illegal clocks, unconstrained
  clocks, input ports/input pairs and output ports/output pairs for setup/hold.
  Agilex timing-model/clock-uncertainty preliminary warnings remain; this is
  not a production reliability certification.
- The 3734 ignored fitter assignments match the prior native-clock build
  exactly (all six trimmed report fields, original order): 248 location
  assignments, 3477 assignments scoped to ia780i_golden_top and nine vendor
  EMIF programmable-de-emphasis assignments. No new ignored assignment was
  introduced. These inherited warnings are retained, not silently deleted.
- Actual acquisition-core membership: cfg_path_0/0_rx1/0_rx2/0_rx3 use HIP
  2.222 ns (6427/6426/6428/6427 registers); cfg_path_1 uses CAM 6.666 ns
  (8989 registers); cfg_path_2 uses SBR 8.000 ns (13541 registers).
  Each also has 29 known JTAG communication registers on TCK 62.500 ns.
  No unclocked or ambiguous acquisition-core register was accepted.
  The report helper now protects argument names from vendor read_sdc scope
  mutations and accepts a comma-separated collector list. Its remote Tcl
  regression reproduces global/caller-scope corruption and verifies all six
  collectors plus early rejection of malformed/duplicate names. The local
  system Tcl is too old for this new test's tempfile/try API; remote Tcl passes.
- logs/rtl_fix_regression_20260918/: three Verilator build/simulation logs,
  source hashes, Python results and mock acquisition/export receipt. The initial
  full Python run failed only on an old exact instance-name string; that test
  now checks parameterized instantiation and both mode settings. The final
  run has 81 passed and one unavailable historical fixture skipped (82 total). Two new
  host-probe tests use isolated fake setpci/dmesg tools: consumed attestation
  reuse never issues a second write, and delayed DPC causes a stop after one write.
- logs/cfg_completion_fix_20260918/: rejected synthesis (template conditions).
- logs/cfg_completion_fix_retry_20260918/: clean-template qualification run.
- logs/cfg_completion_resetcopy_fit_20260918/: exact source-checked refit with
  the verified observation-copy clear exception, then multicorner STA.
  acquisition-clocks.tsv/log and clock-query-regression.log contain the actual
  native-clock enumeration and the scope-collision regression receipt.
- reset-pins-post-syn.txt in the clean-template qualification directory:
  exact pin/register evidence for both original stages and their ~SynDup copies.
- The unsuccessful OR experiment is isolated in
  /tmp/capcxl-stp-or-smoke-20260918 on giga and is not part of the image.
- Inventory includes only fitted observable aliases with verified native clocks.
  No complete one-DWORD write-payload capture is claimed at the encrypted parser
  output: no rx_st_data_o register matched the expanded inventory query.
  Sparse/internal bit aliases need their vendor semantics validated before
  interpreting a complete packet; header capture is not wire-level observation.
- capture-coverage.json reports all 128 named header bits on each of the four
  parser segments and a separate basic trigger collector for each. This is
  definition coverage, independently backed by the new exact synthesis
  connection gate (9448/9448 inputs connected). Decoder data candidates include
  complete named 256-bit and 32-bit vectors, without established payload mapping.
- External user CSR changes do not prove a fix of the encrypted normal config
  scheduler. New hardware evidence must match a fresh request/tag and a real
  completion before declaring configuration writes or DPC repaired.

No host reboot, flash write, boot-priority change, timeout relaxation or DPC/AER
masking was performed. Only one newly approved failing configuration write was
issued during the later capture run; it was not retried.
