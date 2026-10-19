ABI-4 trusted-kernel native mapping windows: functional checkpoint
================================================================

This cohort does not demonstrate a physical CPU-to-FPGA memory transfer.
The full key crosses privileged MMIO at registration; a trusted kernel
installs UC physical-window mappings. LAM tags do not reach the device and
do not select authority. See docs/CAPCXL_NATIVE_WINDOWS.txt for the contract.

Verified against the pinned implementation:

* Verilator and VCS: window table, complete CSR ingress, and the SAT/context
  CEU -> window resolver -> backing-object CEU -> real mc_top control path.
  Both simulators report 3,970 allowed and 1,173 denied accesses, 1,169
  partial writes, all 16 windows, two concurrent stripes, four shared pages,
  64 retired-page lines and 4,096 deterministic stress operations.
  DDR contents and FIFO storage are simulation models, not physical DIMMs.
* Four RTL negative controls per simulator: shortened key, missing rights,
  wrong backing translation, and revoke before the held response retires.
* Linux 6.18.0-rc5-capcxl-lam-20261017 in KVM on 6787p: 4,428 checks at each
  of 1, 4 and 8 vCPUs. Real LAM and VMAs; guest RAM and modeled MMIO.
  Includes 4,096 cross-tag reads, all 128 single-bit key changes, concurrent
  PTE invalidation/refault, cross-process import, revoke/reuse and cleanup.
* Four kernel negative controls: shortened key, omitted PTE zap, stale-fault
  remapping and missing mmap extent check. Each reaches its expected semantic
  failure; compilation failure is not accepted as a negative-control pass.
* Production module compiles against both requested 6.18-rc5 and installed
  7.0 headers. On the current revision-02 NIC image, its pre-MMIO identity
  guard rejects loading with ENODEV; boot and NIC binding remain unchanged.
* The prepared native sparse test's data oracle is separately checked with
  memfd-backed windows in a LAM guest. All 337 selected pages pass; ignoring
  backing translation or dropping PA bit 28 produces the expected data
  mismatch. This validates the test oracle only, with no driver or FPGA.
  The 6787p deployment stage remains unloaded; its identity is archived.

The separate s15-vcs directory contains the predecessor timing-repair
regression: 21 suites, 105 reported cases, 9 negative controls. It is not
evidence that every legacy mode exercises the new ABI-4 transport.

S15b and S16 synthesis completed. Their 450 MHz full-board fit/timing/CDC
pipelines are still running at this checkpoint. No candidate has been
assembled or programmed. The Quartus 25.1 non-final device timing model
remains a separate vendor signoff limitation.

Re-audit source/artifact identities and semantic evidence:

  python3 tools/audit_capcxl_windows.py

The audit intentionally returns hardware_evidence=false and
physical_timing_accepted=false. It cannot authorize a flash by itself.
The package gate additionally requires fitted window/bounds retention,
matched unit/backend/CSR tests in both simulators, physical timing closure,
reset/CDC checks and an explicit trusted-kernel UC transport review.

Exploratory failures are preserved under build/board-20261020: early VCS
forward declarations, a test comment parsed as a simulator directive, and
signed 8-bit transaction-ID expectations were corrected before these final
functional runs. They did not justify weakening any protocol/data oracle.
