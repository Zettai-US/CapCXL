CapCXL workload evaluation: 2026-10-12
========================================

Application comparison COMPLETE: 612 accepted jobs, 98 configurations,
2,744 samples, seven paired repetitions for each backend/configuration.
All five workload families ran on real native CapCXL DAX and DRAM controls.
6787p was not rebooted; its active FPGA image and driver were not switched.
Hardware CEU on/off comparison: NOT MEASURED under the current no-reboot hold.

Representative DAX measurements
-------------------------------
These configurations were selected before completion (provenance/report-plan.json).
Intervals below are exploratory 95% bootstrap intervals, without multiplicity correction.
Overhead is the median paired time_on/time_off ratio minus one, as a percentage.
The tier ratio compares median DAX/DRAM times with application checks ON.
Tigon time is inverse reported commit rate; it is not transaction latency.

PGAS get, 4,096 B
  Application overhead: +0.87% [-4.69, +1.01]
  DAX/DRAM tier ratio: 2.045x [2.030, 2.176]
PGAS put-change, 4,096 B
  Application overhead: -0.93% [-1.04, -0.79]
  DAX/DRAM tier ratio: 4.188x [4.180, 4.191]
PGAS atomic, 64 B
  Application overhead: +8.36% [+6.78, +9.70]
  DAX/DRAM tier ratio: 1.024x [0.995, 1.069]
GAPBS BFS, 65,536 vertices, 4 workers
  Application overhead: +1.26% [-1.38, +2.72]
  DAX/DRAM tier ratio: 2.369x [1.714, 3.230]
GAPBS PR, 65,536 vertices, 4 workers
  Application overhead: +3.49% [+0.32, +4.23]
  DAX/DRAM tier ratio: 1.553x [0.964, 1.940]
GAPBS CC, 65,536 vertices, 1 worker
  Application overhead: +2.58% [+0.89, +2.89]
  DAX/DRAM tier ratio: 1.615x [1.596, 1.630]
GAPBS TC, 65,536 vertices, 4 workers
  Application overhead: +1.58% [+1.10, +2.38]
  DAX/DRAM tier ratio: 1.107x [1.102, 1.115]
GAPBS SSSP, 65,536 vertices, 1 worker
  Application overhead: +7.16% [+4.72, +7.77]
  DAX/DRAM tier ratio: 1.104x [1.088, 1.148]
Memcached: 4 KiB, 4,096 keys, GET 95%, 1 worker
  Application overhead: -1.17% [-5.73, +1.09]
  DAX/DRAM tier ratio: 1.445x [1.402, 1.457]
arVM: mixed, 64 KiB capacity, 4 agents
  Application overhead: +18.35% [+7.25, +24.20]
  DAX/DRAM tier ratio: 1.025x [0.977, 1.049]
Tigon: 65,536 keys, read 95%, 4 workers
  Application overhead: +53.17% [+47.01, +55.45]
  DAX/DRAM tier ratio: 1.172x [1.050, 1.299]

Complete configuration ranges
-----------------------------
Ranges show the smallest/largest configuration point estimates, not pooled averages
or confidence intervals. Different families enforce different policies.

libpgas: 10 configurations; DAX overhead -1.96% to +19.28%; checks-on DAX/DRAM 1.024x to 6.289x.
Splash GAPBS: 24 configurations; DAX overhead -2.81% to +16.32%; checks-on DAX/DRAM 1.018x to 3.468x.
Splash memcached engine: 12 configurations; DAX overhead -6.15% to +3.01%; checks-on DAX/DRAM 0.892x to 4.787x.
Damer arVM sharing API: 36 configurations; DAX overhead -6.39% to +75.70%; checks-on DAX/DRAM 0.834x to 1.058x.
Tigon YCSB RMW: 16 configurations; DAX overhead +7.54% to +116.43%; checks-on DAX/DRAM 0.845x to 1.172x.

Interpretation and scope
------------------------
Application checks materially affect some Tigon and arVM configurations. Tigon
uses object-map lookup, synchronization and Kaustav cap_deref even on local-cache
hits. arVM enables the full DSec access lifecycle. Their costs cover more work
than libpgas's local handle lookup or GAPBS's checked adjacency borrow.
CPU caches and application caches remain enabled. A DAX mapping does not imply
every logical access reaches the FPGA, and authorization counts are not bus traffic.

Some checked configurations run faster in this sample, including five DAX rows
whose unadjusted exploratory interval lies below zero. For example, changing-value
4 KiB PUT is -0.93% [-1.04%, -0.79%]. All samples are retained. This experiment
does not isolate the cause of those negative ratios: caching, scheduling, code
layout and unfixed CPU frequency can contribute. It does not establish a hardware
capability speedup. A negative estimate with an interval crossing zero is also
compatible with no stable difference.

libpgas: real get/put/atomic APIs; trusted process-local handle metadata, bounds,
permissions and liveness. The fixed-value PUT primary and changing-value PUT
supplement use different harness versions and must be analyzed as separate variants.
Splash GAPBS: actual PGAS-backed CSR arrays; algorithm/property vectors stay in DRAM.
BFS, PageRank, triangle counting, CC and unit-weight SSSP use independent result
oracles. CC/SSSP are single-worker. This is not full weighted-GAPBS compliance.
Splash memcached: actual in-process GET/SET PGAS storage engine, one worker;
no TCP/BPF service measurement. Each API call is timed; payload verification is outside it.
arVM: real Store/DSec/native SpinLock with deterministic read/search/append/mixed
agent traces. LLM inference is excluded. Reported ns sum worker API latencies;
concurrent_wall_ns includes startup and is not pure throughput. DRAM payload uses
tmpfs; DRAM control arenas use ordinary file-backed page cache. Capacity is an
allocation limit. The data, live records and lock words use DAX in the DAX arm.
Tigon: single-process TwoPLPasha YCSB RMW, pre_migrate=All, NoOP coherence and a
Kaustav DAX/POSIX allocator adapter. The original Rust allocator and physical
multi-host deployment are outside this experiment. Final schema/content is checked;
write runs do not provide a serializability oracle. TPC-C was not measured.

Both on/off arms use the same executable and image, retaining allocation, mapping
and common instrumentation. Initialization/admission is outside timing where the
harness initializes a trial. These are incremental runtime checks/lifecycle costs,
with an instrumented checks-off baseline. The unchecked arm has weaker application
authorization. The software checks are trusted-runtime instrumentation, not a
hostile-process boundary against arbitrary unchecked native memory accesses.

Hardware and methodology
------------------------
Host 6787p: Xeon 6710E, 64 cores, Linux 6.18.0-rc5. One NUMA node; DRAM allocations
bind to node 0. CPU affinity is fixed per job; governor is powersave, frequency
is not fixed. Compiler versions and actual build commands are in provenance/.
/dev/dax0.0: 4 GiB device_dax, HPA 0x4080000000, 2 MiB alignment, no kmem mode.
Both DDR channels were initialized; native SAT/context-range CEU remained enabled.
The driver reports pointer_tags=false. This is not x86 per-object pointer-tag
enforcement. The exposed 4 GiB is the validated range, not all installed DIMM capacity.
Accepted RBF SHA256: 6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668
Boot ID: 7ad55272-1ffb-44bb-9d7c-da434dd497c5

Primary sampling: 05:37:32 to 07:12:33 UTC; changing-PUT supplement: 07:13:26 to
07:14:09 UTC, 2026-10-12. Precise timestamp provenance is in provenance/run-windows.json.
Order alternates on/off by repetition; groups are shuffled with seed 9917. Each
configuration has seven pairs on each backend. Overhead intervals resample paired
ratios; tier intervals independently resample backend medians, 10,000 draws each.
Tigon had 448 complete runs with seven nominal bins, discarding two warmup bins.
All printed rates reconcile to commits/5 seconds. Observed post-warmup timestamp
spans were 5.000424 to 5.002103 seconds; the largest nominal-window drift was 0.0421%.

Validation assessment: SHARE WITH CAVEATS
----------------------------------------
612/612 job guards passed: same accepted boot, CEU ready, SAT live, unchanged 195
AER files per job, no new logged hardware errors, successful correctness checks.
Every frozen runtime digest and per-job executable digest was checked. Primary
compiled inputs match the preserved source state; the supplement has its own binary.
Independent exact-fraction recomputation checked all 2,744 samples, 196 overhead
estimates and 196 tier estimates (calculation-audit.json). Seven figure pages were
visually reviewed: all configurations/intervals are visible, scales match across
pages of the same family, labels are readable and the CEU distinction is explicit.
20 arVM tests passed on DAX; Tigon bounds/permission/freed-object denials passed.
Graph jobs also test invalid footprint, overflow, permission and revoked handles.
The new PUT oracle rejects deliberate dropped writes in a separate local DRAM test.

Caveats: seven repeats, many unadjusted comparisons, short runs, variable CPU
frequency, workload/cache-specific behavior and differing enforcement scope.
Read confidence intervals before using individual point estimates. More repetitions
and fixed-frequency runs would strengthen publication-level significance claims.

Outstanding hardware comparison: the lab-only CEU switch has passed functional RTL
regressions. Its separate local build has zero modeled timing violations across
five corners, worst setup +0.008 ns, and passing scoped CSR/key/FIFO/BAR CDC checks.
The fitted native enable control crosses only through its intended synchronizer.
No experimental image/control path was installed. Image acceptance and a reviewed
lab control path must precede future on-board A/B. Existing Quartus 25.1 non-final
device timing-model and vendor CDC/signoff limitations are not resolved by these
application tests. The 342 NoClock items and Design Assistant high-severity findings
remain open. See hardware-preparation/status.json and the copied audit summaries.
No full vendor signoff or measured hardware-CEU saving is claimed.

Files and reproduction
----------------------
capability-overhead.csv: all 196 backend/configuration rows and intervals.
memory-tier.csv: all 196 configuration/check-mode comparisons and intervals.
measurements.jsonl: all 2,744 raw accepted samples; summary.json: complete analysis.
figures/all-configurations.pdf: seven pages; individual SVGs are editable.
audits/: original primary/supplement reports, input digests and job audits.
raw-evidence.tar.gz: complete accepted case logs/guards and aggregate evidence;
large intermediate arVM *-data/ directories are retained on 6787p, not in this archive.
functional-validation/: separate positive/negative functional checks, excluded from
the 2,744 performance samples. provenance/: code/build/environment metadata.

Primary harness source: 49c365c. Changing-PUT source: ece0fc0. Exact revisions,
analysis source hashes and frozen input hashes are retained in provenance/ and audits/.
Follow ../../sw/workloads/README.txt to rebuild or reanalyze. Reproducing sources
requires the pinned local upstream state or local baseline bundle: all 33 Damer
agent_sharing files and one unused Splash header were untracked upstream, so the
upstream HEAD alone is insufficient. That original-source bundle is preserved locally
and is not published here; baseline-provenance.json records its hash.
The interrupted application-matrix-v1 is diagnostic only and is excluded.

Example reanalysis from this repository (use new output directories):
  tar -xzf results/workloads-20261012/raw-evidence.tar.gz -C NEW_EMPTY_DIRECTORY
  python3 sw/workloads/summarize_suite.py --input NEW_EMPTY_DIRECTORY/application-matrix-v2 --output NEW_PRIMARY_SUMMARY
  python3 sw/workloads/summarize_suite.py --input NEW_EMPTY_DIRECTORY/pgas-updates-v1 --output NEW_PUT_SUMMARY
  python3 sw/workloads/audit_export.py --input results/workloads-20261012
Full combine/figure commands and machine acceptance prerequisites are documented in
sw/workloads/README.txt. Reanalysis does not access hardware.
