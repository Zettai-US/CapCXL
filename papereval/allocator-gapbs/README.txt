Native allocator / GAPBS optimization results (2026-10-24)
=========================================================

800 formal jobs passed, including 400 native CXL jobs; five repetitions for
every variant/configuration/memory/LAM combination. 80 smoke jobs are excluded.
Six compact-allocator native lifecycle runs, one KVM positive, three KVM
semantic allocator mutants, nine DRAM graph permission controls, and twelve
upstream software/mock test executions passed. All five workload families
also rebuilt cleanly; only GAPBS has new performance samples in this cohort.

The native allocator record shrank from 104 B to 32 B while retaining full
128-bit keys and grant fds. That saves 1152 B in its fixed 16-record array.
It does not expand the hardware windows or shrink total FPGA metadata.
The 32-B-only traversal ratio is approximately 1.00x: these records are not
looked up on every ordinary load. PGAS checks are separate and remain active.

CXL + LAM ON: same-configuration baseline104 versus index-cache32
----------------------------------------------------------------
Algorithm  Vertices  Baseline ms  Cache ms   Paired speedup  Five-pair range
BFS           4096       46.452    37.677           1.234x  1.232--1.236x
PR            4096      994.831   693.851           1.434x  1.433--1.598x
CC            4096       90.972    71.354           1.275x  1.273--1.277x
SSSP          4096      136.257   106.141           1.284x  1.282--1.288x
TC            4096     1042.262   859.641           1.212x  1.212--1.215x
BFS          16384      187.827   152.443           1.232x  1.230--1.235x
PR           16384     3999.271  2792.947           1.432x  1.430--1.433x
CC           16384      374.482   289.325           1.272x  1.263--1.307x
SSSP         16384      731.568   565.992           1.291x  1.290--1.293x
TC           16384     4193.811  3459.588           1.212x  1.208--1.213x

Times are medians; speedup is the median of five per-repetition paired ratios,
so it need not equal the ratio of displayed time medians. Index cache fill is
inside the timed traversal; lifecycle and reference generation are outside.
Both processes compute and validate a result over the same immutable graph.
Private index element storage is 32776/131080 B per process, in addition to
existing DRAM state, vector headers and libc bookkeeping. Adjacency remains
in CXL. Same source and graph binary, explicit old/new runtime selection.

The cache is beneficial on the CXL UC path in these samples, but introduces
small regressions in several cached-DRAM controls. All controls are retained
in the CSVs and the DRAM figure. Variable CPU frequency and a shared host
limit interpretation of small changes; min/max ranges are not confidence
intervals, and no significance claim is made.

After caching, the matched CXL/DRAM slowdown with LAM remains 40.95--174.72x across configuration medians.
This does not meet the earlier <1.2x DRAM slowdown target. UC versus cached
memory, the device path and application checks remain combined in that
comparison; it does not isolate hardware CEU overhead.

Evidence and reproduction
-------------------------
Raw logs and complete old/new source/binary bundles:
  results/allocator-gapbs-20261024/
Auditor (SHA manifest, sources, permissions, oracles, boot/module/AER/log state):
  python3 tools/audit_capcxl_allocator_gapbs.py
Figures (all 40 graph-size/memory/LAM combinations):
  python3 papereval/export_allocator_gapbs.py
Full raw paired numbers: paired.csv; LAM/tier comparisons: tier-pairs.csv.
All lifecycle medians/ranges and cache-fill times: report.json.
Source-backed plot values and hashes: figure-data.json.
Implementation/API and native commands:
  docs/CAPCXL_ALLOCATOR_GAPBS_OPTIMIZATION.txt

No reboot, reflash or driver reload. Final CEU ready, zero window users,
raw DAX still excluded, AER unchanged. Trusted kernel, arena-level hardware
grants and local LAM handles; no per-load key transport or hostile-OS claim.
