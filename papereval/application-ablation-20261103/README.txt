S21 application-check ablation — 2026-11-03

322/322 native hardware jobs passed: 23 configurations x 2 arms x 7 repetitions.
Same boot, S21 image, kernel 6.18-rc5 + LAM, UC CXL mappings, CPUs 8/10.
Both arms retain FPGA protection and PID grant/import/withdraw. This is NOT
full CapCXL versus unprotected DAX. No FPGA reprogramming or reboot occurred.

Percent difference = 100 * (median(on makespan)/median(off makespan) - 1).
Observed descriptive differences; seven adjacent pairs in randomized order.
No confidence intervals or causal speedup claim. Setup/lifecycle excluded.

Family/configuration          on ms       off ms     difference
arvm/append                     901.851    899.428     +0.27%
arvm/mixed                      723.130    744.792     -2.91%
arvm/read                       859.235    854.758     +0.52%
arvm/search                    7537.809   7560.823     -0.30%
gapbs/bfs                        46.536     50.197     -7.29%
gapbs/cc                         98.254     96.941     +1.35%
gapbs/pr                       1032.495   1034.521     -0.20%
gapbs/sssp                      147.353    146.477     +0.60%
gapbs/tc                       1053.326   1067.262     -1.31%
libpgas/get4096               36918.765  37006.329     -0.24%
libpgas/get512                  321.348    321.659     -0.10%
libpgas/get64                    35.269     37.411     -5.73%
libpgas/put4096               43203.941  43296.246     -0.21%
libpgas/put512                  371.515    371.358     +0.04%
libpgas/put64                    42.885     41.677     +2.90%
memcached-pgas/0                 32.241     32.204     +0.11%
memcached-pgas/100               18.492     18.137     +1.96%
memcached-pgas/50                22.851     24.021     -4.87%
memcached-pgas/95                18.264     18.552     -1.55%
tigon/0                         363.154    364.131     -0.27%
tigon/100                       180.820    179.468     +0.75%
tigon/50                        271.889    271.929     -0.01%
tigon/95                        188.341    189.792     -0.76%

Interpretation:
- PGAS, Memcached PGAS and GAPBS toggle runtime permission validation.
  The off arm retains check calls/counters, metadata tables and allocation.
- arVM toggles SandboxStore/DSec versus Store, including permission and
  registry/pin synchronization; it is not an isolated lookup measurement.
- Tigon has unchanged behavior: -0.76% to +0.75% is a negative control.
- Negative differences are observations, not evidence of a protective speedup.
- Bulk 4 KiB PGAS remains slow in both arms (about 37 s GET / 43 s PUT).
  Disabling this application check does not remove that bottleneck.
  UC memory, copies, and FPGA path costs remain; this run does not isolate them.
- All 322 jobs passed payload, pregrant-denial and withdrawal checks, with
  unchanged PCIe counters and accepted kernel-log deltas. This is two-process,
  trusted-kernel validation in the scoped backing region, not multi-host or
  hostile-OS enforcement and not a new full-capacity memory sweep.

Paper-ready observation:
On the existing S21 prototype, 161 matched pairs across 23 configurations
keep LAM, UC mappings, and hardware enforcement enabled in both arms. Runtime
permission-check toggles in libpgas, Memcached PGAS and GAPBS yield observed
configuration-median differences of -7.29% to +2.90%. arVM DSec versus Store
ranges from -2.91% to +0.52%, while an unchanged Tigon control ranges from
-0.76% to +0.75%. These descriptive differences do not measure full CapCXL
overhead relative to unprotected DAX or establish isolated CEU cost.

Reproduce aggregation: extract app-ablation-evidence.tar.gz, then run
python3 tools/summarize_capcxl_application_ablation.py --input app-ablation --output SUMMARY
Raw sample ranges, source/binary identities and hashes are in analysis/summary.json
and the evidence archive; audit.json records independent ratio and tamper checks.
Source: results/application-ablation-20261103
