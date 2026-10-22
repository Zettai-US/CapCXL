CXL + LAM versus CXL: same native memory path
============================================
400 existing native jobs; 40 configurations; five paired repeats. No new hardware run.
Native UC CXL, LAM off; same SAT/CEU, grants and application checks as LAM on.
Per repetition T(CXL+LAM)/T(CXL); summarize five paired ratios by median. Values above 1 are slower.

Family                  Configs   CXL baseline   CXL+LAM normalized time    LAM overhead
libpgas                     6       1.000       0.9938 .. 1.0123          -0.62% .. +1.23%
gapbs                      10       1.000       0.9640 .. 1.0421          -3.60% .. +4.21%
memcached-pgas              8       1.000       0.9800 .. 1.0005          -2.00% .. +0.05%
arvm                        8       1.000       0.9903 .. 1.0080          -0.97% .. +0.80%
tigon                       8       1.000       0.9973 .. 1.0044          -0.27% .. +0.44%

Ranges span configuration medians; not confidence intervals or pooled workload averages.
Observed min/max and all five samples, not confidence intervals. Negative deltas do not establish speedups.

configurations.csv: all 40 configurations, absolute median two-worker times (ms),
combined throughput and paired time/throughput ratios. GAPBS uses graph runs/s.
Median paired ratios need not equal the ratio of separately reported median times.
pairs.csv: all 200 pairs, including per-pair time and throughput changes.
comparison.pdf/svg/png: every configuration and all five pairs; shared axis.
LAM is a local handle; keys use grant/import. No hardware CEU-ablation claim.
Reproduce from repo root: python3 papereval/export_lam_cxl_only.py
