Native workload optimization evidence, 2026-10-24
================================================
formal/: predeclared 840-job matrix, 30 configurations, five repeats,
         LAM-on DRAM/CXL, baseline/copy64/family-locality (libpgas: two arms).
smoke-r3/: 22 accepted positive preflight jobs, excluded from performance.
controls-r3b/: executed, repaired 21-control software suite and 13 mutants.
suite-evidence.tar.gz: complete hash-listed source and binary inputs for r3.
source-used/: exact tools/candidate/control inputs used for execution.
final-state.json: same accepted boot/image/module state, idle native windows.

Excluded attempts remain under excluded/:
- r2 suite, 20-job pilot and original controls: different candidate, no formal
  claim; observed copy-path regressions motivated r3's family-specific path.
- controls-r3: test-harness setup failure. A test tried restoring permission
  after restrict(0), although permissions may only narrow. The corrected
  test uses separate objects; no candidate production-path change was needed.
- initial local copy-boundary checks under copy-boundary/ predate r3.

The accepted r3 archive contains the then-copied old Memcached control source
as an UNUSED harness file. The actual repaired test is pinned in source-used/
sw/workloads/uc_optimization/memcached_control.c and controls-r3b/result.json.
This does not change the measured library or its source/binary manifest.

Memcached's common fix rejects failed PGAS GETs before consuming metadata or
payload; the matched baseline and both variants share it. All results are
fresh controls, not replacements for October 22 or allocator/GAPBS records.

Raw CR/LF or compiler logs are preserved byte for byte. SHA256SUMS covers every
file here except itself. The independent auditor verifies raw JSON/logs,
source patch replay, parent manifests, controls, scope, matrix coverage,
module/boot identity, AER and kernel deltas before recomputing paired results.
See docs/CAPCXL_WORKLOAD_OPTIMIZATION.txt for contracts and reproduction.
