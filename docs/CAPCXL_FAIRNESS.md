# Fair Admission And Security Regression

Date: 2026-09-28. Core-only simulation at an assumed 250 MHz, not FPGA timing
closure or CXL/DDR hardware measurements.

## Implemented Change

`capcxl_sat_interceptor` now uses round-robin address admission when
`MC_SINGLE_BEAT=1`. A write handshake prefers the next read; a read handshake
prefers the next write. A lone requester is never held off to wait for the
other direction. Reset gives the first contested slot to writes.

The shared slot is still held until final response consumption. AW/W coupling,
full-footprint authorization, denied-write draining, denied-read response
length, and ownership through completion are unchanged. Normal AXI mode keeps
its separate read/write slots and is unaffected by the preference bit.

A continuously valid pending request can now be bypassed by at most one
competing address handshake between resets. This is a grant-count bound, not
a universal cycle limit. Missing W data, unbounded memory stalls, or a receiver
that never accepts its response can still block the single shared slot.

## Before And After

Matched board-frontend model, independent read/write streams, 512 operations
per direction, offered credit 64, one 64-byte line per operation:

| Metric | Write-priority before | Round-robin after |
| --- | ---: | ---: |
| Maximum read admission wait, no stalls | 14,338 ns | 50 ns |
| Maximum write admission wait, no stalls | 22 ns | 50 ns |
| Maximum read present-to-response time, no stalls | 14,362 ns | 74 ns |
| Mixed aggregate throughput, no stalls | 2.285555 GB/s | 2.285555 GB/s |
| Accepted read/write mean latency, no stalls | 24 / 24 ns | 24 / 24 ns |
| Maximum read admission wait, periodic response stalls | 14,350 ns | 50 ns |
| Maximum write admission wait, periodic response stalls | 34 ns | 62 ns |
| Mixed aggregate throughput, periodic response stalls | 2.284599 GB/s | 2.284599 GB/s |

The reduction in read waiting is paid for by sharing service fairly with
writes, not by increasing memory capacity. The 50/62 ns limits are observed
in these model/traffic profiles; the formal result below does not claim these
nanosecond bounds for an arbitrary DDR backend.

All 192 before/after stream profiles retain identical aggregate throughput
and accepted mean latency. All non-board configurations, and board read-only
and write-only profiles, match their previous measurement rows exactly.
VCS and Verilator match all 192 post-fix stream rows and 48 bulk rows exactly.

## Regression Evidence

The new `admission_fairness` test first failed on the old RTL with
`AUDIT_FAIL: pending read bypassed twice`. The corrected design passes both
stall profiles. A build-local `board_write_priority` mutation restores the old
admission policy and reproduces the failure in both simulators.

Added `random_policy` sweeps host IDs, wildcard ownership, entry validity,
permissions, region bounds, supported/unsupported shapes, and AW/AR/W arrival
skews. A deterministic PRNG makes stimuli reproducible across simulators.
Each seed includes guaranteed allowed and denied populations; requests are
compared with an independently calculated policy expectation, and backend
address/byte counts must match. Legal reads and writes are data checked.

Eight seeds x two response-stall profiles x two backend modes exercise
4,096 policy transactions per simulator, excluding setup transfers. These
are finite seeded regressions, not exhaustive coverage or a policy proof.

Added `quiesced_revocation` drains traffic, disables an entry, changes its
region while invalid, then reenables it. The old region remains denied and
the newly provisioned region works. This does not promise revocation of
requests already accepted or safe concurrent management updates.

Post-fix results in each simulator:

| Suite | Result |
| --- | --- |
| Ordinary SAT/SRAM, including SAT unit test and eight policy seeds | 44/44 pass |
| Board request frontend, including SAT unit test and eight policy seeds | 43/43 pass |
| Full fault-injection matrix | All 12 unsafe variants detected by targeted witnesses |
| Matrix profile executions, including intentionally failing variants | 431 |
| Bulk throughput/latency rows | 48, exactly cross-matched |
| Stream throughput/latency rows | 192, exactly cross-matched |
| PF0 fail-closed probe | Still blocked; zero backend payload bytes |

## Formal Scope

`tools/prove_capcxl_admission.py` converts the actual interceptor with sv2v
0.0.13, sets `MC_SINGLE_BEAT=1`, and uses Yosys 0.52's SAT temporal-induction engine. Twelve assertions
and supporting invariants are proven; induction closes at length two.

Checked control properties:

- Never admit read and write together in board mode.
- Never have both transaction state machines occupied in board mode.
- Admit a pending direction when the shared slot is idle.
- Never bypass a continuously pending direction with two competing grants.
- Present board AW only with valid W.
- Forward only after the current transaction has received an allow decision
  belonging to the correct SAT lookup owner.

Only initial sampled reset is assumed. The SAT instance is explicitly removed
from this proof and its outputs made unconstrained, per-cycle symbolic inputs.
The actual interceptor admission/state logic remains. Therefore this proves
control invariants despite arbitrary checker/response stalls; it **does not**
prove the SAT's host/bounds/permission policy, data integrity, absolute latency,
or eventual backend progress. Simulation checks the actual SAT and frontend.

Reachability also demonstrates accepted and forwarded read/write traffic after
reset, so the environment is not restricted to idle behavior. Restoring write
priority gives a bounded counterexample within the 16-step search. Proof logs,
input hashes, tool versions and both reachability/counterexample VCDs are saved.
This is a sampled synchronous RTL proof, not an asynchronous-reset/CDC proof.

## PF0 And Integration

Follow-up: [isolated SAT physical characterization](CAPCXL_SAT_CHARACTERIZATION.md)
compares the three-stage and two-stage checker in Quartus. It is not a fit of
the complete board or interceptor/backend path described by these simulations.

The active legacy CEU and board topology are deliberately unchanged. The new
[PF0 metadata contract](CAPCXL_PF0_METADATA_CONTRACT.md) records missing trusted
inputs and transport options without claiming a capability transport exists.
It preserves the existing hardware CHERI/page-walker direction and makes
clear why an ordinary region ACL is not a substitute for pointer provenance.

Full PCIe/CXL integration remains blocked by missing vendor models and the
legacy VIP-top mismatch documented in [the earlier ablation](CAPCXL_ABLATION.md).
No new FPGA image was built or programmed. Queued-request throughput changes,
core place-and-route, live revocation, and full host-to-device integration
remain separate work; none is claimed as completed here.

## Run And Inspect

```sh
python3 tools/prove_capcxl_admission.py --build-dir build/fairness-formal-final
python3 tools/check_capcxl_core_correctness.py --simulator verilator \
  --mc-frontend --build-dir build/fairness-correctness-mc-verilator \
  --random-seeds 1 2 3 0x12345678 0xdeadbeef 0x10203040 0xa5a5a5a5 0xffffffff
python3 tools/ablate_capcxl_core.py --simulator verilator --build-dir build/fairness-ablation-verilator
python3 tools/bench_capcxl_stream.py --simulator verilator --build-dir build/fairness-streams-verilator
```

Omit `--mc-frontend` to run the SRAM correctness profile. On the VCS machine,
use `/mnt/CapCXL/tools/...`, `--simulator vcs`, and writable `/tmp` build paths.
The source mount remains read-only. Collected local evidence:

- [VCS correctness](../build/fairness-correctness-vcs/correctness.json)
- [VCS board correctness](../build/fairness-correctness-mc-vcs/correctness.json)
- [VCS ablation](../build/fairness-ablation-vcs/ablation.json)
- [VCS streams](../build/fairness-streams-vcs/streams.json)
- [Formal proof and negative control](../build/fairness-formal-final/formal.json)
- [Independent cross-simulator validation](../build/fairness-validation.json)

Matching Verilator directories end in `-verilator`. The pre-fix fairness
failure is in `build/fairness-before-verilator/admission_fairness.log`;
pre-fix stream measurements remain in `build/streams-verilator-20260928/`.
Build directories are ignored by Git; source runners and documentation remain.

Reconcile the simulator results and preserved before/after measurements:

```sh
python3 tools/check_capcxl_ablation_results.py \
  --vcs build/fairness-ablation-vcs --verilator build/fairness-ablation-verilator \
  --vcs-streams build/fairness-streams-vcs --verilator-streams build/fairness-streams-verilator \
  --baseline-streams build/streams-verilator-20260928 --output build/fairness-validation.json
```
