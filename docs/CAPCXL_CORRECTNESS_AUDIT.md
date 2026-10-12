# CapCXL Core Correctness Audit

Date: 2026-09-28. Audit followed by production RTL fixes and regression runs.

Follow-up: [Fair Admission And Security Regression](CAPCXL_FAIRNESS.md) adds
round-robin board admission, eight-seed policy tests, quiesced revocation,
and a formal interceptor-control proof. Counts below are the initial audit;
the follow-up records the current expanded regression results.

The original throughput arithmetic is valid for its tested, single-outstanding,
authorized SRAM workload. It does not establish correct access enforcement.
The initial directed probes reproduced **five failures** and one passing timing
check in VCS W-2024.09-SP1 and Verilator. Those five failures are now fixed.

## Fixed And Verified

- SAT ownership is latched on the request handshake and retained until the
  result is consumed. Each AXI request produces exactly one lookup. Host ID
  is sampled with AW/AR, not read from a mutable input during the lookup.
- Authorization covers the entire burst using a 65-bit exclusive end. One
  SAT entry must grant the complete footprint and all requested permissions.
  Empty ranges, address overflow, overflowing regions and zero permissions
  fail closed. A region ending exactly at 2^64 is represented without wrap.
- Denied reads return ARLEN+1 zero-data SLVERR beats, retaining RID and holding
  each beat stable under backpressure. RLAST is asserted only on the last beat.
- Denied writes consume AWLEN+1 W beats locally, never forwarding AW/W to the
  backend, and only then return SLVERR. Subsequent allowed transfers recover.
- Normal AXI mode retains one transaction per direction through its final
  response. Simultaneous reads/writes remain supported; newer requests cannot
  overwrite stalled response IDs or redirect write data.

The supported AXI subset is explicit: aligned, full-width INCR bursts within
one 4 KiB page, plus single-beat FIXED transfers. Narrow, unaligned, WRAP,
multibeat FIXED, reserved burst types and oversized transfers are rejected.
The SRAM and board frontend do not implement those other transfer shapes;
authorizing their theoretical AXI footprint would not protect actual backend
accesses. Partial WSTRB does not shrink the authorized footprint.

`capcxl_access_control` now requires `mem_req_end`; all checked-in callers are
updated. Its existing registered compare/bank/reduction pipeline remains.
Software must disable an entry before changing it, program base/size, then
enable it. Revocation of requests already accepted is not implemented.

### Board Frontend Contract

Inspection of `mc_single_chan_ip2hdm_axi_req_chans.sv` found that it samples
AW and W data together, ignores burst length/size, and prioritizes a write over
a simultaneous read even though both READY outputs are high. It is not a
general AXI burst slave. The board top now selects `MC_SINGLE_BEAT=1`:

- Only aligned single-cache-line operations reach this frontend.
- AW is not presented until W is valid; AW and W transfer together.
- Read and write admission is serialized through response completion so
  simultaneous requests cannot be dropped by the frontend's write priority.

`--mc-frontend` tests the **actual** request frontend with a small storage and
response model replacing CDC/ECC/DDR. Tests cover delayed W, concurrent
requests, backpressure, denied bursts and recovery. This is not a DDR model
or an integrated board performance result.

### Verification Results

Both simulators pass the same source-hashed regressions:

| Configuration | Result |
| --- | --- |
| SAT + SRAM correctness | 26/26 cases |
| SAT + actual mc_top request frontend | 23/23 cases |
| SAT unit assertions, included in each configuration | 42 passed, 0 failed |
| Matched SRAM performance suite | 16/16 traffic cases; all 32 measurements match |
| Backend-block and read-corruption negative controls | 4/4 detected |
| PF0 probe | Still blocked, with zero successful payload traffic |

Concurrency coverage includes all four read/write permission combinations
and nine relative arrival offsets, with and without receiver stalls. Other
checks cover host-ID changes after acceptance, response ownership, maximum
10-bit LEN error bursts, arithmetic boundaries, and one lookup per request.

Evidence: `build/core-correctness-fixed-{vcs,verilator}/`,
`build/core-correctness-mc-fixed-{vcs,verilator}/`, and
`build/core-bench-fixed-{vcs,verilator}/`. Original failing logs are preserved
in the earlier audit directories listed below.

## Historical Findings

Line numbers in this section refer to the pre-fix RTL, not the current files.

### P1: An In-Flight Read Decision Can Authorize a Denied Write

`rtl/capcxl_sat_interceptor.sv:432` recomputes `sat_arb_wr` from the currently
waiting channels. It does not preserve the owner of an accepted SAT request
until that request's permission result is consumed. The write state machine
at line 288 interprets the shared result using this mutable owner.

Reproducer: grant the host access to `[BASE, BASE+64)`. Accept a read at BASE,
then submit a write at BASE+128 while the read's SAT check is in flight.
The write becomes the arbiter's selected owner before the allowed read's
result returns. The unauthorized write address is accepted by the SRAM.
Both requests are single-beat, aligned, ordinary AXI transactions.

Evidence: `concurrent_owner.log`. The assertion fires on the unauthorized
backend AW handshake. The request is stopped there by the test, before its
write data is committed. This is more than a performance or ordering issue:
the wrong request receives an authorization decision.

Implemented correction: latch ownership at the check request handshake, route
exactly one result to that owner, and avoid duplicate check submissions.

### P1: Burst Authorization Covers Only the Starting Address

`rtl/capcxl_access_control.sv:127` checks one address against the SAT region.
The interceptor does not send burst length, transfer size, or the final byte
to this check. Its forwarding path retains the entire original burst.

Reproducer: configure a 64-byte region, then request two 64-byte INCR beats
starting at its base. This is within one 4 KiB AXI page, so the stimulus is
not an illegal AXI page-crossing burst. Reads return the unauthorized second
line with OKAY. Writes deliver 128 bytes to SRAM and complete with OKAY.

Evidence: `read_boundary.log` and `write_boundary.log`.

This particular reproducer uses a sub-page permission boundary accepted by
the current MMIO configuration interface. If only page-aligned regions are
intended, that restriction and the supported AXI transaction shapes must be
explicitly enforced. Otherwise authorization must cover every addressed byte,
including burst type, size, alignment, and arithmetic overflow.

### P1: Denied Reads Terminate the AXI Burst Early

`rtl/capcxl_sat_interceptor.sv:422` sets RLAST unconditionally in the error
state, and the state exits after one accepted R beat. A denied 16-beat read
therefore returns RLAST on beat 0 rather than beat 15.

Evidence: `denied_read_burst.log`. Error status does not cancel the remaining
AXI read transfers. The fault path must preserve ID, beat count and response
stability, and assert RLAST only on the final transfer.

### P1: Denied Writes Respond Without Consuming Write Data

`rtl/capcxl_sat_interceptor.sv:333` prevents W acceptance while in the fault
state, while line 336 immediately produces BVALID. A denied write receives
its B response before its single W beat is accepted.

Evidence: `denied_write.log`. This violates write-completion ordering and can
leave unconsumed W data in the upstream transaction stream. A denied write
must drain its data without forwarding it to memory, then return the error.

The read/write completion requirements are specified in
[Arm AMBA AXI and ACE, sections A3.3 and A3.4.4](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/IHI0022H_amba_axi_protocol_spec.pdf).

## PF0 Metadata Diagnosis

The existing PF0 finding remains valid: the interceptor zero-extends the
52-bit HDM address at `rtl/capcxl_hdm_interceptor.sv:410`, while
`rtl/capability_extension_unit.sv:263` rejects CXL requests without LAM bits.
The original provisioned probe completes with SLVERR and zero backend bytes.

This is not repaired by widening a testbench wire. Intel documents that LAM57
masks bits 62:57 before paging in
[the architecture programming reference, sections 6.2 and 6.5](https://cdrdv2-public.intel.com/812218/architecture-instruction-set-extensions-programming-reference.pdf).
An address-only device interface cannot recover the original metadata once
it has been removed. An explicit, trusted capability/context delivery
contract is required. The audit introduces no token injection or bypass.

## Performance Accounting Check

The directed steady-state read trace confirms the proposed five-cycle cost:

| Event | Cycle relative to AR acceptance |
| --- | ---: |
| Frontend AR accepted | 0 |
| SAT check accepted | 1 |
| SAT result available | 4 |
| SRAM AR accepted | 5 |
| Final R beat accepted | 7 |

At the assumed 4 ns clock, this is 28 ns latency, versus 8 ns for direct
SRAM. The existing driver accepts a new serial read every nine cycles,
including its turnaround, giving approximately 1.777 GB/s for sustained
64-byte requests. That case was already measured in the original suite.
The old arbitration direction change added a cycle on the first transaction;
the original 512-transaction means were 28.008 ns. Fixed RTL measures exactly
28.000 ns for the unstalled single-beat workload.

The fixed RTL retains 93.056% for writes and 96.296% for reads, using the
reported six-decimal measurement records. No hardware frequency, DDR timing, or
end-to-end CXL latency is established. Actual R-Tile HDM burst formation and
multi-outstanding throughput remain unverified.

## Remaining Integration Limits

The board still hardwires `p1_host_id=1`; the tests validate the checker with
explicit host inputs, not authenticated multi-host identity on hardware.
The two-channel mc_top configuration strips channel-select address bit 6.
Addresses differing only in that bit alias if sent to the same channel.
The frontend test therefore seeds lines 128 bytes apart. Actual IP channel
routing and SAT region provisioning must be validated against this mapping
before claiming board-level isolation or a contiguous PF1 memory aperture.
No speculative address remapping or invented requester metadata was added.

Full Quartus synthesis/place-and-route was not run: referenced external IP
source trees are absent from this checkout. The wider comparison logic needs
fresh timing closure. No FPGA image was generated or programmed by this fix.

## Harness Scope

The benchmark counts accepted SRAM write bytes and independently verifies
returned data, IDs, status, last beats, and response stability. Its byte/ns
conversion and baseline comparison are consistent. The matching simulator
runs are useful, but share the same DUT and assertions.

Important coverage limits remain: address-dependent payloads repeat on
repeated writes, byte strobes are always full, and the performance driver
does not issue multiple outstanding requests. Thus it is not a complete
memory scoreboard, an AXI compliance suite, or a concurrency sign-off.

## Reproduce

```sh
python3 tools/check_capcxl_core_correctness.py --simulator verilator
python3 tools/check_capcxl_core_correctness.py --simulator verilator \
  --mc-frontend --build-dir build/core-correctness-mc

# On the VCS server; sources are read-only through NFS.
python3 /mnt/CapCXL/tools/check_capcxl_core_correctness.py \
  --simulator vcs --build-dir /tmp/capcxl-core-correctness
python3 /mnt/CapCXL/tools/check_capcxl_core_correctness.py \
  --simulator vcs --mc-frontend --build-dir /tmp/capcxl-mc-correctness
```

The runner returns **1** when correctness checks fail. Defects are not marked
as expected passes. It collects all cases instead of stopping at the first.
`correctness.json` records source hashes, statuses and evidence messages.

Local evidence from this audit:

- `build/core-correctness-vcs/`: VCS logs and `correctness.json`.
- `build/core-correctness-verilator/`: matching Verilator evidence.

The correctness driver is opt-in (`+EXTERNAL_DRIVER`). Normal performance
runs still use the ordinary AXI/SRAM mode, not the board's single-beat mode.
These passing directed tests are not exhaustive verification or security
sign-off; the integration limits above remain.
