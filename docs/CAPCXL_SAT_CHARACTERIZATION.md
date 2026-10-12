# SAT Physical Characterization

This experiment compares the production three-stage SAT lookup with the
build-local `no_bank_register` ablation. It measures the isolated checker,
not the complete AXI interceptor, PCIe/CXL IP, DDR subsystem, or board design.
Production RTL and the existing SOF are not modified.

## Results

Date: 2026-09-28. Evidence directory:
[`build/sat-timing-licensed-20260928`](../build/sat-timing-licensed-20260928/).

| Final fitted metric | Full SAT, three stages | No bank register, two stages |
|---|---:|---:|
| Worst setup slack at 4 ns | +0.044 ns | +0.048 ns |
| Worst hold slack | +0.001 ns | 0.000 ns |
| Worst recovery slack | +1.643 ns | +1.467 ns |
| Worst removal slack | +0.228 ns | +0.225 ns |
| Minimum pulse-width/period slack | +1.548 ns | +1.550 ns |
| Minimum restricted Fmax across reported corners | 252.78 MHz | 253.04 MHz |
| ALMs needed (Quartus packing estimate) | 53,290 | 53,276 |
| ALMs used in final placement | 60,684 | 60,558 |
| Final dedicated logic registers | 87,975 | 89,161 |
| M20K blocks / MLAB memory bits | 0 / 0 | 0 / 0 |
| Distinct retained SAT entries | 256 | 256 |

Both variants have nonnegative setup, hold, recovery and removal slacks across
five available operating conditions. Explicit `-less_than_slack 0` queries also
find no violating path; the two-stage variant's zero-rounded hold slack is not
treated as a pass merely because of display rounding. Minimum pulse/period,
unconstrained-path and clock-coverage checks pass. Setup margin is small, and
the two-stage variant has no reported positive worst-case hold margin.

The baseline's worst setup path is
`in_q.cfg_addr[6] -> u_sat|cfg_readdata[24]`: configuration readback, not the
lookup reduction tree. The two-stage variant is likewise limited by readback:
`in_q.cfg_addr[8] -> u_sat|cfg_readdata[27]`. Both have their worst setup corner
at `2_slow_vid2_100c`.

**Conclusion:** this matched, single-seed experiment supports 250 MHz for the
isolated checker in either variant, but does not establish a meaningful Fmax or
area advantage from removing the bank register. The differences are 14 ALMs
needed (0.026%), 126 placed ALMs (0.208%), and 0.26 MHz reported Fmax (0.103%).
The shorter RTL pipeline actually has 1,186 more final physical registers
(1.35%) in this fit, after differing duplication and retiming decisions. These
small differences must not be interpreted as exact marginal costs of one stage.

The earlier core simulations show a one-cycle benefit for the two-stage
ablation: 24 ns instead of 28 ns at the assumed 250 MHz. This experiment does
not fit the full interceptor/backend path and therefore does not establish
timing for that complete simulated system. Production remains three-stage.

The next focused optimization is banked/pipelined MMIO readback, with its
response-valid timing verified and no changes to authorization semantics.
Then fit at the actual integration clock and sweep seeds before choosing a
production pipeline variant or adding request queues. This is a proposed next
step, not an RTL change made by this experiment.

The placement-stage text report is **not** the final register count. Placement
reported 60,298 registers, while routing/retiming/finalization raised the final
count to 87,975, including 21,176 Hyper-Registers. The two-stage fit contains
24,540 Hyper-Registers. The report-database resource
table is updated after finalization despite remaining under the `Place Stage`
folder. The runner also reads `Fitter Summary` independently to retain final
counts. Similarly, ALMs needed are a packing estimate, not the placed ALM count.

The saved VCS/Verilator functional evidence was revalidated against current
sources: 431 correctness profiles per simulator, 12 detected fault variants,
48 matching bulk rows and 192 matching stream rows. This was a revalidation of
existing simulator logs, not a new hardware or full-integration test. See
[`functional-validation.json`](../build/sat-timing-licensed-20260928/functional-validation.json).
The final machine-readable physical results are in
[`characterization.json`](../build/sat-timing-licensed-20260928/characterization.json).
Source snapshots, exact mutation diff, raw reports, entry inventories and
artifact hashes are retained. All 49 Python regression tests pass; the timing
shell passes Verilator lint apart from unused constants in the shared package.

The first two attempts stopped at licensing before elaboration. The successful
run used the project's documented license environment. Its initial manifest
predated the reporting fixes and was intentionally rejected by the source-hash
guard when the report script changed. It is preserved as
`characterization.pilot.json`. The final `--resume` run verified the unchanged
fit inputs and RTL, reused both completed databases, and re-extracted all
reports with the corrected reporter. The fitted RTL did not change during
either physical run, and no timing result came from a failed license attempt.

## Method

- Quartus Prime Pro 25.1.0 Build 129, patches 0.36.
- Target `AGIB023R18A1E2VR0`, as selected by `ia780i_device_bbrev1.tcl`.
  This is not the speed-grade-1 part named by the old SOF header.
- Clock period 4 ns (250 MHz), fitter seed 5, four workers, 0 to 100 C.
- All 256 SAT entries remain programmable. Address and region arithmetic retain
  the production 64-bit address / 65-bit exclusive-end widths.
  All request bits are dynamic here. The active interceptor zero-extends a
  narrower address, so integrated synthesis can optimize differently; these
  counts are not the exact incremental area of enabling SAT in the board top.
- `rtl/synth/capcxl_sat_timing_top.sv` registers all data/configuration inputs and
  outputs. It is a timing shell, not a functioning protocol adapter. Its area is
  included in the reported total; its extra cycles are not added to the existing
  transaction-level simulation latency measurements.
- Non-clock ports are virtual pins; the clock pin is fitter-assigned. False paths
  exclude only the shell's exterior port-to-register and register-to-port paths.
  Every internal register-to-register path, including MMIO readback and region
  limit updates, remains timed. There are no internal false/multicycle paths.
- The existing three-flop reset synchronizer drives the checker. External reset
  assertion into the synchronizer is excluded with the other shell inputs;
  internal reset-release recovery and removal remain timed.
- The runner saves source hashes, exact mutation diff, QSF/SDC, synthesis/fitter
  reports, resource database exports, corner-by-corner timing and path reports.
  Reporting verifies all 256 distinct SAT entry indices remain implemented;
  duplicated registers cannot disguise a missing entry.
- A successful tool exit means the experiment ran, not that timing passed.
  Negative slack is a measured timing failure. Fmax summaries do not replace
  setup, hold, recovery/removal, minimum pulse/period, clock coverage, and
  unconstrained-path checks.
- Fmax is the estimate for this particular targeted fit. Quartus explicitly
  optimizes to the specified requirement; this is not a frequency sweep or a
  claim that no other placement/settings can achieve a higher clock.
- Named-stage endpoint groups in `stages.tsv` include control/enable paths and
  retimed registers. They are not measurements of pure combinational stages in
  the original RTL.

## Reproduce

Use the existing local license configuration or another valid licensed setup:

```sh
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
python3 tools/characterize_capcxl_sat.py \
  --build-dir build/sat-characterization-new --seeds 5 --jobs 4
```

The output directory must be new. With matching sources, device, tool version,
clock, and run list, `--resume` reuses completed fits and re-extracts the reports.
It does not silently accept changed fitted RTL or build configuration.
Use `--seeds 5 11 23` for a multi-seed follow-up; single-seed differences can
include placement variation and should not be treated as exact marginal costs.

```sh
python3 -m unittest discover -s tools -p 'test_capcxl_*.py'
verilator --lint-only -Wall -Wno-fatal --top-module capcxl_sat_timing_top \
  rtl/capcxl_pkg.sv rtl/capcxl_reset_sync.sv rtl/capcxl_access_control.sv \
  rtl/synth/capcxl_sat_timing_top.sv
```

## Scope Limits

This experiment does not generate or program a bitstream. Missing board pin
constraints and the Agilex configuration Reset Release IP are intentional in the
isolated shell, not acceptable omissions in a deployable board design. Vendor
warnings about the selected device's timing-model maturity must be retained.
The fitter also lists `VIRTUAL_PIN OFF` for the clock as ignored; its physical
pin report confirms that the clock is a real, automatically placed pin (the
only nonvirtual signal pin). This is not an unconstrained internal clock.

The shell affects optimization. In the baseline, automatic duplication of
several input-boundary configuration-address registers was rejected because
Quartus classified them as synchronization registers. The observed readback
fanout and Fmax therefore describe this shell and constraint set, not an
intrinsic lower/upper bound for every possible integration of the SAT checker.

Core timing does not establish timing closure for the larger board design.
This is static timing analysis, not post-fit functional simulation or a measured
hardware result. Functional evidence comes from the separate RTL regressions.
Likewise, the existing 24 ns versus 28 ns core simulation latency assumes 250 MHz;
removing a stage is only a useful optimization if the resulting physical design
can operate at its required clock and preserves all checks.
The RTL's 450 MHz comment is not a timing result. A 250 MHz characterization
does not close a 450 MHz board clock; that requires a separately constrained fit.

PF0's metadata-delivery blocker and the missing vendor simulation libraries for
full PCIe/CXL integration are unchanged. See
[fairness results](CAPCXL_FAIRNESS.md) and
[PF0 metadata contract](CAPCXL_PF0_METADATA_CONTRACT.md).
