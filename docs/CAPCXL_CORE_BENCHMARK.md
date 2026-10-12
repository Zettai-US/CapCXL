# Core RTL Benchmark

For the 2026-09-28 fault-injection ablations, sustained 64-byte concurrency
sweeps, and full-integration attempt, see [the ablation report](CAPCXL_ABLATION.md).
The subsequent [fair-admission regression](CAPCXL_FAIRNESS.md) fixes the board
read-starvation finding without changing the matched throughput results.

This benchmark drives the real 52-bit HDM interfaces with 512-bit AXI data.
It does not use PCIe/CXL VIP, R-Tile, the DDR controller, or an Ethernet path.
It exercises the current production SAT RTL with an SRAM target.

**Correctness status:** the [directed audit](CAPCXL_CORRECTNESS_AUDIT.md)
found SAT burst-boundary, concurrent-authorization, and denied-response bugs.
They are now fixed, with 26 SRAM correctness cases and 23 board-frontend cases
passing in both simulators. These are directed tests, not exhaustive security
sign-off. PF0 metadata delivery and board integration limits remain unresolved.

## Post-Fix Run: 2026-09-28

The fixed RTL again passes all 16 performance cases and four negative
controls, with all 32 measurement rows matching between VCS and Verilator.
At an assumed 250 MHz and 512 transactions per phase:

| SAT + SRAM workload | Payload GB/s | Mean latency ns | Baseline retained |
| --- | ---: | ---: | ---: |
| 4 KiB write | 14.222222 | 280.0 | 93.056% |
| 4 KiB read | 7.585185 | 532.0 | 96.296% |
| Independent serial 64-byte write | 1.777778 | 28.0 | 44.444% |
| Independent serial 64-byte read | 1.777778 | 28.0 | 44.444% |

The bulk results are effectively unchanged. Removing the old arbitration
direction-switch bubble makes the single-beat mean exactly 28 ns instead of
28.008 ns. The 128- and 512-transaction windows now give identical throughput
at reported precision. Evidence is in `build/core-bench-fixed-vcs/` and
`build/core-bench-fixed-verilator/`.

The benchmark uses `MC_SINGLE_BEAT=0`, one outstanding transaction, and the
real SRAM RTL. The board top instead selects `MC_SINGLE_BEAT=1` because its
mc_top frontend only accepts single cache lines with coupled AW/W and cannot
accept simultaneous read/write requests safely. Consequently **the 4 KiB
results do not describe the board DDR path**, which now rejects such bursts.

## Original Pre-Fix Run: 2026-09-28

VCS W-2024.09-SP1 on `192.168.115.128` ran against the read-only NFS source
mount at `/mnt/CapCXL`. At the assumed 250 MHz clock, 512 transactions per
phase, one outstanding transaction, sequential addresses and no backpressure:

| Path | 4 KiB burst write GB/s | 4 KiB burst read GB/s | Single-beat read latency ns |
| --- | ---: | ---: | ---: |
| SRAM baseline | 15.284 | 7.877 | 8.0 |
| SAT + SRAM | 14.222 | 7.585 | 28.0 |
| Active PF0 CEU + SRAM | Blocked | Blocked | No successful read |

All 16 traffic cases passed. The four backend-block/data-corruption negative
controls were detected. A separate Verilator run reproduced all 32 measurement
rows exactly; source hashes match. Increasing the phase length from 128 to 512
transactions changed throughput by at most 0.0650%.

Full VCS evidence is in `build/core-bench-vcs-20260928/results.json` and
`results.md`, with per-case logs in its subdirectories. The matching local
run is in `build/core-bench-verilator/`. These generated build directories
are ignored by Git. This run establishes core behavior only; it does not
validate the board image, DDR performance, or host-to-device latency.

## Paths

| Mode | Instantiated path | Interpretation |
| --- | --- | --- |
| 0 | Driver -> `capcxl_axi_sram` | Matched SRAM baseline |
| 1 | Driver -> `capcxl_sat_interceptor` -> `capcxl_access_control` -> SRAM | SAT core overhead with a controlled SRAM target, not DDR performance |
| 2 | Driver -> `capcxl_hdm_interceptor` -> `capability_extension_unit` -> SRAM | Reproduces the current PF0 address-contract failure |

The Mode 2 CEU receives a key and a valid read/write shadow entry through
its MMIO interface. Its request is still rejected: the 52-bit interceptor
zero-extends the address, while the CEU requires nonzero token bits at 62:57.
The probe verifies a CEU check occurred and no SRAM read occurred, and then
fails with `PF0_ADDRESS_CONTRACT`. No high address bits are injected and no
security check is bypassed. This is a blocked path, not a bandwidth result.

The newer CHERI CEU/page walker is not instantiated by this benchmark or the
current FPGA top. Fixing PF0 requires an explicit trusted metadata/context
interface; merely widening a testbench address would not fix the board path.

## Run

Local validation with Verilator:

```sh
python3 tools/bench_capcxl_core.py --simulator verilator
```

On the VCS server with the project mounted at `/mnt/CapCXL`:

```sh
python3 /mnt/CapCXL/tools/bench_capcxl_core.py \
  --simulator vcs --build-dir /tmp/capcxl-core-bench-vcs
```

The runner writes `results.md`, `results.json`, build logs, and individual
simulation logs into the build directory. Exit status **2** means the
measurements completed but PF0 is blocked as reproduced above. Status **1**
means compilation, a normal traffic case, or an expected-failure check failed.
The runner checks fatal messages explicitly because VCS may return zero after
SystemVerilog `$fatal`.

## Measurement Contract

- Default clock: **4 ns / 250 MHz**, a simulation assumption, not a measured
  FPGA frequency. Change with `--clock-ns`.
- One outstanding transaction, aligned full-width INCR bursts, all byte strobes
  asserted. Write and read phases run separately. No burst crosses 4 KiB.
- Compare 1-, 16-, and 64-beat bursts (64 B, 1 KiB, 4 KiB), using 128 and 512
  transactions per direction. `--counts SHORT LONG` changes the windows.
- Additional cases use a deterministic permutation of addresses for 64-byte
  accesses, and receiver backpressure for 16-beat accesses. Backpressure holds
  RREADY/BREADY low for three of every seven cycles. This is not DDR timing.
- The SRAM is the unmodified 4096-word, 256 KiB target. Larger batches wrap
  over this working set. Payloads depend on address and lane; every received
  write beat is checked at the SRAM boundary and all read beats are compared.
- Reset, MMIO initialization, and eight write/read warm-up pairs are excluded.
- Throughput is payload bytes divided by the phase's simulated duration,
  including driver turnaround and the final transaction's completion. The
  driver has one idle cycle between transactions; the baseline uses the same
  driver. These are observed workload rates, not a saturation-bandwidth claim.
- Read latency runs from AR acceptance to acceptance of the last checked R
  beat. Write latency runs from AW acceptance to B acceptance. Mean, p50, p99,
  and mean presentation-to-address-acceptance delay are reported in ns.
- Counters reconcile backend addresses, received write bytes, and returned
  bytes against independently checked read bytes. Response IDs, status, last
  beats, SAT-check counts, and response stability under backpressure are checked.
- A denied-host single-beat read must return SLVERR without a backend access;
  a subsequent allowed-host read must recover. This does not validate denied
  writes, bursts crossing protected-region boundaries, or concurrent read/write
  arbitration; those are exercised by `check_capcxl_core_correctness.py`.
- Negative controls run independently for both usable paths: blocking backend
  requests must time out; flipping a returned data bit must fail the checker.

`results.json` includes the source hashes, host, UTC run time, compilation/run
wall time, per-case log paths, baseline-relative throughput and added latency,
and throughput changes between the shorter and longer measurement windows.
Simulator execution time is separate from simulated datapath time.

## Interpreting the Bottleneck

At 250 MHz, a 512-bit interface can carry 16 GB/s if it transfers every cycle.
This SRAM RTL writes one beat per cycle while a burst is active. Its read FSM
issues the next memory read only after the previous response is consumed, so
un-stalled long reads approach one beat every two cycles. SAT adds request
validation latency that is amortized over longer bursts. These limits belong
to this core-only configuration, not to the physical CXL link or DDR subsystem.
