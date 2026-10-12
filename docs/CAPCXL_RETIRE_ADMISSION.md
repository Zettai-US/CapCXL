# SAT response retirement and next-request admission

Date: 2026-09-30. Implemented on the PF1/SAT board frontend path.

Board mode can now accept the next AW or AR on the same edge that consumes
the old transaction's final response. It retains one outstanding transaction,
round-robin read/write admission, coupled backend AW/W, full-footprint
authorization, denied-write draining, and complete denied-read responses.
Ordinary AXI mode retains its existing admission behavior.

## Implementation

`capcxl_sat_interceptor` considers each direction available when it is idle,
or, in `MC_SINGLE_BEAT` mode, when its response is retiring:

- Write retirement requires `BVALID && BREADY`.
- Read retirement requires `RVALID && RREADY && RLAST`, including denied reads.
- Both directions must be available before reusing the shared board slot;
  the existing round-robin preference chooses one pending direction.
- New request capture takes priority over the old state machine's return to
  idle. The old response uses the old metadata through the handshake edge;
  the new ID, address, footprint and host ID then belong to the new request.
- The new request still waits for its own SAT decision before backend access.

This removes an admission bubble. It does not overlap backend transactions,
shorten the SAT pipeline, add speculative access, or introduce a request queue.
It creates response-handshake-to-address-ready and request-capture paths that
must be included in timing analysis.

## Matched simulation results

VCS and Verilator, 4 ns modeled clock, 64-byte lines, 512 transactions per active
direction, offered credit 4, no receiver stalls. The backend delay is an
**additional responder countdown**, not total memory latency or a DDR model.
The benchmark instantiates the actual MC request frontend and behavioral
storage/response logic.

| Extra backend cycles | Read or write before GB/s | Read or write after GB/s | Improvement |
|---|---:|---:|---:|
| 0 | 2.285395 | 2.665365 | 16.63% |
| 4 | 1.454416 | 1.599531 | 9.98% |
| 20 | 0.592571 | 0.615315 | 3.84% |
| 80 | 0.183906 | 0.186040 | 1.16% |

At zero extra delay, mixed read/write aggregate throughput increases from
2.285555 to 2.666016 GB/s (+16.65%). The shared slot still serializes reads and
writes; this is aggregate payload bandwidth, not independent simultaneous rates.
The steady admission interval falls from seven cycles to six. Accepted-request
latency stays at six cycles (24 ns) without stalls.

The full comparison has 336 matched profiles: the previous 192-profile matrix
plus three extra backend delays for the 48 board profiles. Across these profiles:

- No throughput decreases; all 144 non-board profiles match exactly.
- Board outstanding occupancy remains one.
- Every unstalled saved cycle reconciles with a simultaneous retirement and
  admission. For 512 unidirectional requests, 511 idle cycles disappear;
  for 1,024 mixed requests, 1,023 disappear.
- Single-direction offered credit one does not benefit: that driver waits for
  completion before presenting another request. Mixed credit one can benefit
  because the other direction can already be pending.

**Periodic response stalls can absorb the gain and increase measured latency.**
For the mixed, zero-extra-delay, credit-four, 512-request profile, throughput
stays at 2.284599 GB/s. Mean accepted-read latency rises from 24 to 28 ns:
admission occurs earlier but the response hits a blocked receiver cycle.
Across the matrix, accepted-response p99 increases by up to 8 ns and maximum
request-present-to-response time by up to 4 ns. These are deterministic phase
effects under the tested three-of-seven-cycle receiver stalls, not universal
latency bounds. The comparison report records latency increases separately
from throughput changes.

Cycle attribution uses disjoint idle, authorization/front-end wait, forward,
backend-wait, response-stall and completion buckets. Completion can include
admission; the overlap count is a subset, not another additive bucket. Payload
bytes, completion counts, cycle totals, elapsed simulated time and raw log
records are independently reconciled before comparison.

## Correctness evidence

- The new `retire_admission` test fails on the preserved original interceptor
  and passes on the optimized interceptor, with and without receiver stalls.
  It exercises all R/R, R/W, W/R and W/W handoffs, old/new allowed and denied
  requests, four-beat denied old requests, stalled responses, distinct IDs,
  and a host-ID change immediately after replacement admission.
- 45/45 board correctness profiles and 44/44 ordinary SAT/SRAM profiles pass,
  in each simulator, including eight policy seeds per response-stall mode and SAT unit assertions.
- 14 deliberate unsafe variants are detected by their targeted tests. The two
  new variants remove the final-beat check or the receiver-ready requirement
  from read retirement. The combined mutation matrix has 497 executions per simulator,
  including intentional failures. All 48 bulk performance rows and six
  backend-block/read-corruption negative controls pass their expectations.
- Sixteen interceptor control assertions prove by temporal induction at length
  two. SAT outputs are unconstrained symbolic inputs; only initial sampled
  reset is assumed. Four reachability witnesses demonstrate same-cycle R/R,
  R/W, W/R and W/W handoffs followed by forwarding of the replacement.
  Write-priority, early-read-retirement and stalled-read-retirement mutations
  produce counterexamples. This proves control properties, not SAT policy,
  absolute latency, backend progress, asynchronous reset behavior or CDC.
- The timing shell passes Verilator lint with existing unused-signal/parameter
  warnings. The 52 Python regression tests pass.

PF0 still fails closed with zero backend payload bytes. Its missing capability
metadata transport is unchanged. The optimized path has no full CXL/DDR or
hardware performance claim.

## Physical timing and second-simulator status

Follow-up: the [SAT readback timing repair](CAPCXL_READBACK_TIMING.md) closes
this same 250 MHz full-interceptor shell, with +0.239 ns worst setup slack and
zero failing paths. The measurements below describe the original retirement
change before that repair and remain as its baseline evidence.

The isolated full-interceptor timing run includes the production 256-entry SAT,
all request/control inputs, response-to-admission logic, request capture, and
MMIO readback. Registered boundary ports and the existing reset synchronizer
make internal paths measurable without external CXL/DDR IP. The run targets
`AGIB023R18A1E2VR0`, seed 5, at 4 ns. The completed fit **does not close at
250 MHz**:

| Final fitted metric | Result |
|---|---:|
| Worst setup slack | **−0.169 ns** |
| Worst hold slack | +0.002 ns |
| Worst recovery / removal slack | +1.472 / +0.205 ns |
| Minimum pulse/period slack | +1.536 ns |
| Minimum reported restricted Fmax | 239.87 MHz |
| ALMs needed / final dedicated registers | 54,158 / 94,943 |
| Distinct retained SAT entries | 256 |

The worst setup path is `sat_cfg_address_q[8]` to
`u_interceptor|u_sat|cfg_readdata[19]` at the `2_slow_vid2_100c` corner.
Explicit negative-slack queries confirm the violation. Clock coverage,
unconstrained-path and loop checks pass. The reported request-buffer capture
and interceptor-state endpoint groups have worst setup slacks of +0.486 and
+0.487 ns, respectively; those groups are not an exhaustive isolated measure
of the added logic's marginal timing cost.

This is a full-interceptor fit, unlike the earlier SAT-only characterization.
There is no matched pre-change full-interceptor fit, so neither the setup
failure nor the area difference can be attributed solely to this optimization.
The 239.87 MHz value is the estimate for this specific 4 ns targeted fit, not
an independently validated operating frequency. Simulated 250 MHz throughput
must not be presented as achieved hardware bandwidth. Board integration and
its actual required clock still need separate timing closure.

The first sandboxed attempt stopped at licensing before elaboration. The
host-side run uses the existing license environment. Neither generates a SOF.
Virtual-pin/clock-placement and missing board Reset Release IP warnings are
expected limitations of the characterization shell; it is not a board image.
Quartus also reports that this device's timing characteristics are preliminary;
the warning is retained in the fit log.

VCS W-2024.09-SP1 ran the same source snapshot on the existing IC_EDA VM.
All 336 stream rows, 48 bulk rows, 497 mutation-profile outcomes, and the
45 board / 44 SRAM correctness profiles match Verilator. Compiled-source
hashes match as well. Logs and reports are collected locally under `vcs/`;
`validation.json` and `comparison.json` record the reconciled evidence.
The VCS working directory is `/tmp/capcxl-retire-C7yu22jS` on IC_EDA.
This agreement strengthens the RTL evidence but does not replace physical
CXL/DDR integration or hardware measurements.

## Reproduce and inspect

```sh
python3 tools/check_capcxl_core_correctness.py --mc-frontend \
  --random-seeds 1 2 3 0x12345678 0xdeadbeef 0x10203040 0xa5a5a5a5 0xffffffff \
  --build-dir build/retire-correctness-new
python3 tools/prove_capcxl_admission.py --build-dir build/retire-formal-new
python3 tools/bench_capcxl_stream.py --backend-delays 0 4 20 80 \
  --build-dir build/retire-streams-new
python3 tools/ablate_capcxl_core.py --build-dir build/retire-ablation-new
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
python3 tools/characterize_capcxl_interceptor.py \
  --build-dir build/retire-timing-new --period-ns 4 --seeds 5 --jobs 4
```

For a baseline, pass `--interceptor-source` with the preserved pre-change RTL
to the same stream runner. Both runs use the same benchmark and responder.
The baseline copy is retained under the evidence directory; it is not a
security-disabled production build. Use fresh benchmark directories.

```sh
python3 tools/compare_capcxl_streams.py \
  --before build/retire-admit-20260930/baseline-final \
  --after build/retire-admit-20260930/optimized-final \
  --cross-check build/retire-admit-20260930/vcs/streams \
  --output build/retire-admit-20260930/comparison.json
```

Evidence under `build/retire-admit-20260930/` (ignored by Git):

- `before/capcxl_sat_interceptor.sv`: exact pre-change source snapshot.
- `baseline-final/streams.json`, `optimized-final/streams.json`, `comparison.json`:
  source hashes, checked rows, raw logs, cycle and latency comparisons.
- `before-correctness/correctness.json`: original handoff failure.
- `after-correctness-{mc,sram}/correctness.json`: expanded passing regressions.
- `ablation-verilator/ablation-all.json`: combined 17-variant report; source
  and log integrity checked by `validate_ablation`.
- `vcs/`, `validation.json`: second-simulator logs and reconciled checks.
- `formal-final/formal.json`: proof, four handoff VCDs and negative controls.
- `timing-host/characterization.json`: full-interceptor physical characterization.

The configuration-readback critical path has since been repaired in the
[follow-up fit](CAPCXL_READBACK_TIMING.md). Before a hardware performance claim,
repeat timing for the full board at the actual integration clock. Subsequent
architectural work should be driven by the delay sweep: longer backend waits
dominate once this single-cycle gap is removed. Request buffering or
overlapped authorization would need new ownership, ordering and revocation
rules and is outside this change.
