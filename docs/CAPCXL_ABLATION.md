# CapCXL Ablation Demonstration

Historical snapshot before the fairness fix. See [Fair Admission And Security
Regression](CAPCXL_FAIRNESS.md) for the current arbitration, new security tests,
formal control proof, and post-fix measurements. The numbers below describe
the preserved pre-fix evidence, not the updated RTL.

Run date: 2026-09-28. VCS W-2024.09-SP1 on `root@192.168.115.128`,
with `/mnt/CapCXL` mounted read-only over NFS; independently repeated with
local Verilator 5.032. All numbers assume a 4 ns clock (250 MHz).

**Core ablations are demonstrated. Full PCIe/CXL integration is BLOCKED, not
passed.** A real Intel IP elaboration was attempted and fails on missing
vendor simulation libraries. The separately rerun VIP-to-VIP control passes
but contains no CapCXL datapath. No FPGA was programmed or SOF rebuilt.

## Findings

- All 11 deliberately unsafe variants are caught by their targeted tests in
  both simulators, with and without response backpressure.
- The protected configurations pass: normal SAT + SRAM 25/25, SAT with one
  lookup register removed 24/24, and SAT + real MC request frontend 22/22.
  Across all protected and faulty builds there are **343 correctness profiles
  per simulator**. This does not mean 343 tests passed on each faulty design.
- All **48 bulk measurement rows and 192 stream measurement rows match
  exactly** between VCS and Verilator. Source hashes also match.
- SAT adds five cycles to the matched SRAM transaction latency. Removing the
  bank-reduction register removes exactly one cycle, without removing policy.
- Offered queue depth 1, 4, 16, or 64 does not increase accepted concurrency.
  Normal SAT holds at most one read and one write; board mode holds one total.
- The board-mode mixed stream exposes read starvation behind writes:
  **14.338 us maximum read admission wait** during a 512-write batch without
  response stalls. This is distinct from its 24 ns accepted-request latency.
- PF0 still fails closed: checks occur, but zero payload bytes reach SRAM
  because the active address interface does not deliver the token bits.

These are directed tests of selected properties, not exhaustive security,
protocol, fairness, or implementation sign-off.

## Correctness Ablations

Mutants are generated only under each build directory. The production RTL
is not edited, and no insecure build is added to the Quartus project.
Every generated replacement checks its expected match count, saves a diff,
and hashes the actual simulator input. Both simulators execute the same tests.

| Removed property | Directed witness | Observed failure in both simulators |
| --- | --- | --- |
| Host-ID comparison | `host_snapshot` | Unauthorized host receives the wrong completion status |
| Full-burst footprint; check start only | `read_boundary` | Boundary-crossing read leaks data or returns success |
| All region comparisons | `read_boundary` | Out-of-region access succeeds |
| Permission bits | `concurrent_matrix` | Forbidden operation receives success |
| Latched lookup owner | `concurrent_owner` | Denied write reaches SRAM using allowed read decision |
| Captured host ID | `host_snapshot` | Later host value changes the accepted request's permission |
| Correct denied-read RLAST | `denied_read_burst` | RLAST asserted on beat 0 instead of beat 15 |
| Denied-write data drain | `denied_write` | B response before W data consumption |
| Ownership through final read response | `response_ownership` | Outstanding response ownership lost |
| Supported-shape validation | `footprint_matrix` | Unsupported burst returns wrong response |
| Board single-line/coupled-AW-W mode | `late_write_data` | MC request contract violation, already during setup writes |

The last mutation fails at the real MC frontend's AW/W contract before the
named test's late-data phase; its other case failures are not independent
witnesses. The strongest statement here is that the removed adapter contract
breaks even ordinary writes. The fully enabled board variant passes the
late-data, concurrency, denied-burst, and recovery cases.

The normal tests additionally cover concurrent arrival skews, all R/W
permission combinations, response stalls, backend stalls, changing host ID,
malformed and overflowing footprints, 4 KiB crossings, and denied bursts up
to the interface's 1024-beat LEN value. Standalone SAT unit tests and prior
fix details are documented in [the correctness audit](CAPCXL_CORRECTNESS_AUDIT.md).

`no_bank_register` preserves the comparisons but directly reduces registered
entry results into the final result register. Its original fixed-28-ns trace
assertion is intentionally inapplicable; its measured latency is 24 ns.
The wider combinational reduction has **not** been shown to meet FPGA timing.

## Matched SRAM Performance

Same existing serial driver, SRAM target, 512 transactions per phase, no
receiver stalls; payload throughput is decimal bytes per simulated ns.

| Configuration | 64 B read/write GB/s | 64 B accepted latency | 4 KiB write GB/s | 4 KiB read GB/s |
| --- | ---: | ---: | ---: | ---: |
| SRAM, no SAT | 4.000 | 8 ns | 15.284 | 7.877 |
| Full SAT + SRAM | 1.778 | 28 ns | 14.222 | 7.585 |
| SAT, bank register removed | 2.000 | 24 ns | 14.423 | 7.642 |

The full SAT retains **93.06% write and 96.30% read throughput** for 4 KiB
bursts, but only **44.44%** for independent serial 64-byte transactions.
The bulk effect is a fixed five-cycle cost per transaction, not per beat.
The one-register ablation improves serial 64-byte throughput by 12.5%, with
only about 1.41% write / 0.75% read improvement for 4 KiB bursts.

The full matrix includes 64 B, 1 KiB, and 4 KiB transfers; 128- and
512-transaction windows; random-address 64 B traffic; and periodically stalled
1 KiB responses. All six backend-block/data-corruption negative controls
(two per measured configuration) fail as expected. Performance rows require
a positive data-check completion marker; VCS's zero exit code after some
`$fatal` calls is never treated as success.

## Sustained 64-Byte Streams

The new stream driver offers the next address without waiting for the previous
response when credit permits. It drives read and write channels independently.
Read and write streams use separate, seeded cache lines, checking every
response ID/status, R data, backend payload count, and SAT lookup count.
Writes also get post-measurement readback. This is not a random mixed-memory
or read-after-write coherence benchmark.

512 transactions per active direction; no response stalls:

| Configuration | Read only GB/s | Write only GB/s | Mixed aggregate GB/s | Accepted read/write latency | Max accepted total in mixed |
| --- | ---: | ---: | ---: | --- | ---: |
| SRAM baseline | 5.332 | 5.332 | 10.663 | 8 / 8 ns | 2 |
| Full SAT + SRAM | 2.000 | 2.000 | 3.996 | about 28 / 28 ns | 2 |
| SAT without bank register | 2.285 | 2.285 | 4.567 | about 24 / 24 ns | 2 |
| Full SAT + board request frontend + minimal responder | 2.285 | 2.285 | 2.286 | 24 / 24 ns | 1 |

These values are the same at offered credit 1, 4, 16, and 64. Offered credit
is an upper bound, **not proof that many requests were accepted**. Credit one
already permits continuous use of this single-outstanding implementation.
Steady acceptance intervals are 12 ns for SRAM, 32 ns for full SAT + SRAM,
and 28 ns with either the shorter SAT pipeline or the minimal MC responder.

The 2.000 GB/s SAT value is higher than the earlier 1.778 GB/s because the
stream driver eliminates an extra inter-transaction idle cycle. It is not an
RTL optimization, and each result must use its own matched driver baseline.

Mixed throughput is the sum of verified read and write bytes divided by a
common window. It is **not** two host links or two CXL channels. Board mode
serializes both directions; its mixed value is about 1.143 GB/s per direction
over the entire batch, not simultaneous 2.286 GB/s streams.

The 192-profile matrix is four configurations x two window lengths x three
direction mixes x four offered credits x two receiver-stall modes. The largest
128-vs-512 window throughput difference is 0.5402%, from finite-run boundaries
and the deterministic stall schedule. Backpressure is three low-ready cycles
in each seven-cycle period; this is not randomized DDR timing.

### Admission Delay And Fairness

For full SAT + SRAM mixed traffic with response stalls, throughput is
3.424 GB/s aggregate and accepted-response p99 is 44 ns in each direction.

Board mode's write-priority admission prevents simultaneous requests reaching
the single-line MC frontend. It also lets continuously offered writes delay
reads for the entire write batch. At 512 writes, offered credit 64:

| Board mixed case | Read admission maximum | Read present-to-response maximum | Accepted-read p99 |
| --- | ---: | ---: | ---: |
| No response stalls | 14,338 ns | 14,362 ns | 24 ns |
| Periodic response stalls | 14,350 ns | 14,374 ns | 24 ns |

The low p99 does not reveal the one initial starved read, fewer than 1% of
512 reads. The maximum and the admission timestamp are necessary here.
An endless write stream has no fairness bound in the current write-priority
admission logic. Arbitration fairness remains a separate engineering issue;
these tests establish finite-batch completion, not starvation freedom.

## Full Integration Attempt

1. Located the reference project's actual `cxl_t3_2slice` simulation tree,
   generated with Quartus 24.3.1. Staged a copy under ignored
   `build/integration-probe/vendor/`, visible to VCS through existing NFS.
2. Evaluated its generated Tcl file list with Tcl: all **597** design-file
   inputs exist. This avoids the handwritten legacy `qsys_vcs` collector.
3. Ran the unmodified vendor `vcs_setup.sh` with simulation disabled, requesting
   real IP elaboration. VCS stops with `Error-[SFCOR]` at missing
   `/opt/altera_pro/25.1/quartus/eda/sim_lib/altera_lnsim.sv`.
4. The remote installation lacks 19 referenced model/source files. The local
   Quartus tree is also incomplete, missing 17, including `tennm_atoms.sv`,
   `ctr_hssi_atoms.sv`, their encrypted companions, and `tennm_fm_hps.sv`.
   Copying the local tree would not resolve those missing files.
5. Existing `svt_capcxl_top.sv` and `svt_pcie_capcxl_top.sv` instantiate legacy
   `pcie8x8x`, whereas current protected RTL instantiates `cxl_t3_2slice`.
   `sim/ctr_tile_bb.sv` is a black box, not a usable link model.

The generated vendor script itself exits zero after its VCS compile failure;
the probe checks diagnostics and binary existence and reports **BLOCKED**.
No current-DUT enumeration, host-to-SAT/CEU transaction, DDR-model response,
or full-path negative control has been established.

Separately, reran the existing precompiled **VIP-to-VIP** executable as an
environment control. Both links enumerate at 32.692 and 32.716 us, with zero
UVM warnings/errors/fatals. That verifies the available VIP runtime, not the
current RTL, CXL.mem traffic, or an FPGA image. The executable hash and exact
runtime command are recorded in `build/vip-control-vcs-20260928/`.

To proceed requires a complete, licensed Intel simulation-library set matched
to the generated IP, valid project dependency paths, and a Synopsys host
harness wired to the **current** CXL IP/topology. Current protected CXL RTL
and the old two-x8 PCIe design are not interchangeable. After that, acceptance
must include enumeration, checked traffic crossing the actual SAT/CEU boundary,
real DDR timing where applicable, and a datapath-block negative control.

## Remaining Scope Limits

- PF0's token-transport contract is still unresolved. The probe provisions
  CEU state but does not inject imaginary high address bits or bypass CEU.
- The board's host ID is fixed to `16'h0001`. Testing configurable host IDs
  on a core interface does not establish authenticated multi-host identity.
- MC channel-local addressing drops bit 6 for two-channel interleaving. The
  core tests use distinct same-channel lines; they do not prove full-system
  routing and SAT-region alignment or address-alias isolation.
- Board measurements use the real request frontend with a minimal responder,
  not DDR calibration, ECC, CDC, EMIF, refresh, or controller scheduling.
- Board mode rejects multibeat requests. The 4 KiB SRAM result is not a board
  DDR throughput estimate.
- No timing-closure, area, power, or physical FPGA performance claim is made.
  Removing pipeline registers may reduce achievable frequency.
- Tests use deterministic patterns and stalls. They are not exhaustive or
  formal verification, and simulator agreement cannot exclude shared mistakes.

## Reproduction And Evidence

```sh
python3 tools/ablate_capcxl_core.py --simulator verilator --build-dir build/ablation-verilator-20260928
python3 tools/bench_capcxl_stream.py --simulator verilator --build-dir build/streams-verilator-20260928

ssh root@192.168.115.128 'python3 /mnt/CapCXL/tools/ablate_capcxl_core.py --simulator vcs --build-dir /tmp/capcxl-ablation-20260928'
ssh root@192.168.115.128 'python3 /mnt/CapCXL/tools/bench_capcxl_stream.py --simulator vcs --build-dir /tmp/capcxl-streams-20260928'
```

Collected evidence:

- [VCS ablation data](../build/ablation-vcs-20260928/ablation.json)
- [Verilator ablation data](../build/ablation-verilator-20260928/ablation.json)
- [VCS streams](../build/streams-vcs-20260928/streams.json)
- [Verilator streams](../build/streams-verilator-20260928/streams.json)
- [Independent validation](../build/ablation-validation-20260928.json)
- [Real IP integration blocker manifest](../build/integration-probe-vcs-20260928/integration.json)
- [Real IP compile log](../build/integration-probe-vcs-20260928/vendor_compile.log)
- [VIP-only control](../build/vip-control-vcs-20260928/vip_control.json)

Raw build artifacts are ignored by Git. Runners, testbench, and this report
remain in the source workspace. Each JSON result links its per-case logs.
After collecting remote outputs into the paths above, independently recheck:

```sh
python3 tools/check_capcxl_ablation_results.py \
  --vcs build/ablation-vcs-20260928 --verilator build/ablation-verilator-20260928 \
  --vcs-streams build/streams-vcs-20260928 --verilator-streams build/streams-verilator-20260928 \
  --output build/ablation-validation-20260928.json
```

The validator reconciles logs with verdicts, verifies current source hashes,
recomputes rates from payload bytes and simulated time, checks complete stream
profile coverage, and compares both simulators. It cannot turn a core result
or a VIP-only pass into an end-to-end integration result.
