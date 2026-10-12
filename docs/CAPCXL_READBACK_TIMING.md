# SAT readback timing repair

The September 30 full-interceptor fit missed its 4 ns (250 MHz) target in the
configuration readback mux. An uncapped timing query found 21 failing setup
paths: 12 at `2_slow_vid2_100c` and 9 at `2_slow_vid2b_100c`. They are 11 distinct
start/end register pairs, all from `sat_cfg_address_q` into
`u_interceptor|u_sat|cfg_readdata`. All hold, recovery, removal, and pulse/period
checks passed. The other three analyzed corners had no setup failures.

The repair registers sixteen local readback banks, then combines their results.
This adds one configuration response cycle, with one read still accepted per
cycle. The snapshot is taken at acceptance, before any same-edge delayed write
commit. Pending read responses are flushed by reset. Memory authorization,
retirement/admission arbitration, configuration writes, and timing constraints
are unchanged.

The new physical fit passes at 250 MHz, with worst setup slack **+0.239 ns**.
The uncapped post-fit audit finds **zero failing paths** across all five
corners. Clock, unconstrained-path, loop, and uncertainty checks also pass.

## Complete pre-fix violation inventory

All values are slack in ns. A dash means this pair has no violating path at that
corner. Two values in a cell are two distinct timing paths between the same
register pair. This table accounts for all 21 paths, not just the ten worst.

| Address bit | Read-data bit | Slow vid2 100C | Slow vid2b 100C |
|---:|---:|---:|---:|
| 8 | 19 | -0.169 | -0.156 |
| 8 | 59 | -0.105 | -0.104 |
| 12 | 41 | -0.042 | -0.045 |
| 8 | 9 | -0.027 | -0.015 |
| 7 | 9 | -0.022 | -0.016 |
| 6 | 6 | -0.019 | -0.008 |
| 10 | 22 | -0.016, -0.007 | -0.006 |
| 8 | 13 | -0.015 | -0.007 |
| 10 | 1 | -0.013 | -0.002 |
| 10 | 2 | -0.008 | — |
| 8 | 7 | -0.001 | — |

Raw evidence: [all paths](../build/readback-timing-20260930/before/violations/violations.tsv),
[counts by check and corner](../build/readback-timing-20260930/before/violations/violation_counts.tsv),
and [complete slow-corner path details](../build/readback-timing-20260930/before/violations/2_slow_vid2_100c_setup_violations.rpt).

The worst path has five logic levels and 4.091 ns data delay: 3.397 ns
interconnect (83%), 0.459 ns cell delay, and 0.235 ns clock-to-Q. Address bit 8
has fanout 3,957. The large 256-entry, multi-field mux requires long routes;
clock skew (-0.148 ns) and uncertainty (0.030 ns) further reduce the available
budget. This is a routing-heavy configuration readback failure. The measured
admission-output, request-capture, and interceptor-state endpoint groups passed
in the same baseline fit.

## Completed fit

Both runs use the same device, seed 5, 4 ns clock, shell, and byte-identical SDC.
All 256 SAT entries remain present. These are results for this fit, rather than
a claim of closure for other seeds or the full board.

| Metric | Before | After |
|---|---:|---:|
| Failing setup paths, all corners | 21 | **0** |
| Worst setup slack | -0.169 ns | **+0.239 ns** |
| Worst hold slack | +0.002 ns | 0.000 ns, no violation |
| Worst recovery slack | +1.472 ns | +1.042 ns |
| Worst removal slack | +0.205 ns | +0.214 ns |
| Minimum pulse/period slack | +1.536 ns | +1.533 ns |
| Minimum reported restricted Fmax | 239.87 MHz | 265.89 MHz |
| ALMs needed | 54,158 | 56,340 (+4.0%) |
| Final dedicated registers | 94,943 | 129,952 (+36.9%) |
| Additional reset cycles reported by retimer | 2 | 2 |

The fitter retimes and duplicates registers, so physical register growth is
larger than the 1,025 registers added directly in the RTL. The repair therefore
trades configuration response latency and fitted resources for timing margin.
The reported Fmax is an estimate from the 4 ns targeted fit, not a separate
frequency qualification or hardware throughput result. Hold passes with a
reported minimum of 0.000 ns, so no positive hold margin is claimed.

The minimum setup slack to read-bank endpoints is +0.999 ns. The new worst
path remains within readback: retimed address bit 4 to retimed read-data bit 43,
with 3.723 ns data delay and +0.239 ns slack. Request capture, interceptor state,
and admission output endpoint groups have minima +1.127, +1.200, and +2.382 ns.
These endpoint summaries supplement the global audit; they do not replace it.

Final evidence: [physical characterization](../build/readback-timing-20260930/timing/characterization.json),
[uncapped post-fix counts](../build/readback-timing-20260930/after/violations/violation_counts.tsv),
[post-fix path list](../build/readback-timing-20260930/after/violations/violations.tsv),
and [reconciled validation](../build/readback-timing-20260930/validation.json).
Quartus marks this device's timing models as preliminary. The timing shell has
virtual pins and excludes board IP; it is not a programming image.

## Functional validation

- 11,513 direct readback responses per simulator: all 256 entries, all fields,
  ignored low address bits, invalid addresses, continuous reads, randomized
  writes, same-edge read/write ordering, and reset cancellation.
- 1,025 transactions through the real BAR width adapter, router, and SAT,
  including 512 delayed SAT reads and intervening immediate identity reads.
  The existing 4 KiB BAR aperture exposes 128 entries; the direct test covers all
  256. No aperture change is included in this repair.
- 45 board-mode and 44 ordinary-AXI correctness cases per simulator.
- 240 stream profiles: every measured metric exactly matches the prior RTL,
  and VCS exactly matches Verilator. These cover read/write/mixed traffic,
  counts 128/512, offered queue depths 1/4/16/64, response backpressure, and board
  backend delays 0/20/80 cycles. The old no-bank-register ablation and delay-4
  profiles are outside this comparison.
- Three negative controls detected: early valid, live-bus data instead of the
  accepted snapshot, and omission of the last bank. All 52 existing Python
  CapCXL tests pass.

Evidence is under [readback-timing-20260930](../build/readback-timing-20260930/).
VCS ran in the previously authorized IC_EDA staging directory, under
`/tmp/capcxl-retire-C7yu22jS/readback-timing-20260930`; source hashes and raw logs
were collected locally.

## Scope and older board reports

This experiment fits the full board-mode interceptor and all 256 SAT entries
inside registered boundaries on `AGIB023R18A1E2VR0`, seed 5, with Quartus 25.1
and a 4 ns clock. It does not include CXL hard IP, DDR, board pins, or integration
clock crossings. The baseline is the September 30
[full-interceptor fit](../build/retire-admit-20260930/timing-host/characterization.json).

The root `output_files/ia780i_golden_top_bbrev1.sta.rpt` is dated June 2, 2026.
It describes an older `pcie8x8x|chai_nvm_0` design at a 2 ns clock, not this
source-matched interceptor experiment. Its reported failure categories are:

| Historical category | Worst slack | Location |
|---|---:|---|
| Setup | -0.703 ns | `u_cache_top|u_buffer_vld_ram` to `u_mc_rsp_proc|u_mc_rsp_ctrl_pipe|sts_rqcnt_addr` |
| Recovery | -0.445 ns | `mcdma|dma_mode.mcdma_inst|dup_rst_n[3]` to `u_mc_rsp_proc|u_mreq_queue` RAM clear pins |

The stored historical report contains only ten paths per category. It is not
an exhaustive board violation inventory, nor evidence of current board closure.
A current full-board fit is needed to establish the current integration status.

## Reproduction

```sh
python3 tools/check_capcxl_readback.py --build-dir build/readback-check
python3 tools/check_capcxl_readback.py --simulator vcs --build-dir build/readback-vcs
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  python3 tools/characterize_capcxl_interceptor.py \
  --build-dir build/readback-fit --period-ns 4 --seeds 5 --jobs 4
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  /opt/altera_pro/25.1/quartus/bin/quartus_sta \
  -t tools/report_capcxl_violations.tcl \
  "$PWD/build/readback-fit/board_frontend_seed5" "$PWD/build/readback-violations"
```

`report_capcxl_violations.tcl` uses `get_timing_paths -npaths 0` without a
per-endpoint cap. Pulse/period reports retain the worst check at each corner;
nonnegative minima establish zero failures for those checks.
