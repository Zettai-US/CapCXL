Native LAM + CXL two-process workload evidence, 2026-10-22
========================================================

800 accepted jobs: 40 configurations x four memory/tag modes x five repeats.
400 jobs use real UC CXL PID windows, including 200 with CPU LAM enabled in
both processes. The other 400 use shared cached DRAM with the same workload
and operation count. Each job launches two actual Linux processes at distinct
VAs. All CXL jobs check same-key denial before grant, successful data sharing,
and a fault on the recipient mapping after withdrawal. Kernel/driver/image
identity, all PCI AER counters and zero remaining window users are guarded.

Read analysis/summary.txt first. Per-configuration estimates and all five
paired ratios are in analysis/report.json and analysis/paired-ratios.csv.
analysis/measurements.csv contains every timed result. comparisons.pdf/svg
shows all configuration pairs; absolute-throughput.pdf has one page per family.
Min/max bars are observed ranges, not confidence intervals. Negative measured
LAM overhead does not prove a speedup on this shared, variable-frequency host.

Matrix workload scopes:
  libpgas: 6 GET/PUT configurations, 1,024 objects, 64/512/4096 B.
  GAPBS: 10 graph configurations, BFS/PR/CC/unit-SSSP/TC, 4K/16K vertices.
  Memcached: 8 PGAS GET/INCR storage-engine configurations, 64/512 keys.
  arVM: 8 actual Damer Store/DSec configurations, 4 KiB/64 KiB capacity.
  Tigon: 8 CCHashTable/TwoPL sharing configurations, 64/512 YCSB keys.
Memcached and Tigon sweep read percentages 100/95/50/0.
This is not distributed Tigon, a Memcached network service, or LLM inference.

Trust and timing scope:
  Kernel 6.18.0-rc5-capcxl-lam-20261017, accepted S21 image, same boot as
  ../shared-lam-native-20261022/activation. No reboot/reflash/driver reload.
  Trusted-kernel TGID grants; both processes run as root. A full logical key
  crosses export/grant/import control operations. LAM is a local handle.
  No per-load CXL key transport, hostile-OS security or physical multi-host claim.
  One arena is one granted object; internal records lack independent keys.
  CXL uses UC mappings; DRAM is cached. Tier ratios are not isolated CEU cost.
  Timing excludes setup, grant/import/withdraw and final correctness checks;
  initial recipient mapping faults may remain. Synchronization, inline checks
  and arVM logging stay timed. API latency is reported separately.
  Harness DRAM control reserves 2,752,728 B, plus family-specific bookkeeping.
  This cohort does not validate the earlier 50%-DRAM hybrid capacity target.

Archive contents:
  matrix/       Complete plan, raw logs, 800 records, source/artifact hashes,
                boot/module identity, AER snapshots, hash-linked kernel logs.
  validation/   60 successful preflight jobs, excluded from formal measurements.
  negative/     Five DRAM-only semantic mutations, sources and failure logs.
                Every independent oracle detects its corrupted operation.
  iterations/   Earlier Memcached decimal-growth scratch overflow, preserved
                as failed preflight evidence and excluded from measurements.
                The fix is applied only to this suite's isolated source copy.
  source-used/  Exact native adapter/runtime/UAPI sources; later offline
                analyzer/auditor; the final-state collection script.
                repository-map.json links maintained sources to repo paths.
  upstream-prepared-manifest.json  Hashes for the exact original prepared
                upstream inputs. The private/local source bundle is not copied.
                See ../../sw/workloads/baseline-provenance.json for availability.
  build-commands.json, build.log   Actual native compile commands and output.
  final-state.json  Post-matrix identity, zero window refs, no raw DAX, and
                fresh checks of every source/binary hash and module version.
  analysis/     Derived ratios, data and standalone scientific figures.
  SHA256SUMS    Every archive file except this manifest and root audit.json.
  audit.json    Independent source/raw-log/paired-ratio/negative-control audit.

Offline reproduction from the repository root:
  python3 sw/workloads/lam_shared/analyze.py \
    --evidence results/lam-workloads-20261022/matrix \
    --output results/lam-workloads-20261022/analysis
  python3 tools/audit_capcxl_lam_workloads.py
  python3 papereval/export_lam_workloads.py
No hardware is accessed by these analysis commands. Native rerun prerequisites
and complete workload/timing definitions are in ../../docs/CAPCXL_LAM_WORKLOADS.txt.
Historical application performance cohorts and their denominators are unchanged.
