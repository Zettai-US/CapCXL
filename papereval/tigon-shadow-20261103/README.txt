Tigon row-shadow optimization on accepted S21, 2026-11-03
=======================================================

Measured scope: actual Tigon CCHashTable, YCSB value and TwoPLHelper in the
CapCXL two-process fixture. 84/84 protected CXL jobs pass: four read mixes
(0, 50, 95, 100 percent), three shadow capacities (0, 50, 100 percent),
seven randomized same-boot repeats each. The same host also passes 28/28
cacheable DRAM controls. All CXL arms use LAM, UC process windows, S21 CEU,
SAT and grant/withdrawal. The pre-grant and revoked-mapping tests pass;
PCIe error counters do not change, and no windows remain referenced.

Under the existing TwoPL row locks, selected rows are read from a shared
DRAM copy; every update writes through to the original CXL row and refreshes
the copy before lock release. All rows remain in CXL. A final independent
YCSB oracle verifies the CXL values and byte-for-byte agreement with each
shadow row. An omitted write-through mutation fails that oracle.

Read mix        Baseline CXL ms   50% DRAM ms  Speedup   100% DRAM ms  Speedup
0%                330.275          257.449     1.283x         183.128     1.804x
50%                247.817          174.960     1.416x         101.341     2.445x
95%                173.716          100.972     1.720x          28.127     6.176x
100%                165.812           93.111     1.781x          19.901     8.332x

50% shadow uses 258,560 additional shared DRAM bytes for 512 keys, versus
577,600 used CXL arena bytes (44.8% of the CXL used footprint). The 100%
shadow uses 517,120 bytes (89.5%) and is a diagnostic upper bound, exceeding
a 50%-of-CXL DRAM capacity budget. These percentages exclude existing DRAM
control/lock structures and allocator overhead. Each arm processes 8,192
operations and validates the same final state. Setup and shadow fill precede
timing; the experiment measures warmed steady-state access and does not
establish allocation-churn performance or total application energy/latency.

The separate DRAM control takes roughly 2 ms; the 50% shadow remains 54.5x
to 113.3x slower than that control, depending on mix. It materially improves
Tigon but does not achieve a near-DRAM slowdown. Uniform keys leave half the
row reads on UC CXL, which bounds gains without more locality or a change in
cache attributes. This comparison includes UC versus cacheable DRAM effects
and cannot isolate CEU latency.

Security boundary: a shared DRAM copy is readable without an endpoint request.
In this trusted-kernel fixture, the copy is private to the granted pair and
all work ends before withdrawal. A deployable hostile-OS design needs a host
cache access and revocation protocol; the current prototype does not provide
one. Do not present this as preserving endpoint enforcement for cache hits.

Reproduce/audit:
  python3 tools/summarize_capcxl_tigon_shadow.py \
    --input EXTRACTED/tigon-shadow-full --output summary.json
The raw archive, source/binary identities, each workload log, kernel/AER
attestations, and DRAM controls are in this directory. summary.json contains
all seven-sample observed ranges and absolute medians. No confidence
interval or causal CEU-attribution claim is made.

To rebuild and rerun on an idle accepted S21 host:
  python3 tools/build_capcxl_tigon_shadow.py \
    --baseline-suite ACCEPTED_SUITE --output NEW_SUITE
  python3 tools/run_capcxl_dax_comparison.py --suite NEW_SUITE \
    --activation ACCEPTED_S21 --mode protected --pilot \
    --tigon-shadow-scan --reps 7 --output NEW_RUN
The builder checks every input source/binary hash and rebuilds only the
protected Tigon executable. The runner verifies boot, image, modules,
source/binary hashes, CEU state, data oracles, AER and kernel log deltas.
