Shared-object optimization evidence — 2026-10-14
================================================
Status: source and functional simulation complete; CXL performance UNMEASURED.
Frozen prior baseline: a7822a8fc2c8714c0869c8da9e59d9c4472f5b52.
The existing card was assigned to another experiment; no hardware changes or
new payload tests were made. IC_EDA ran only isolated VCS simulations.

Authoritative package:
* validated-v2/: six allocator cases, three paired-object mutants, 144 local
  cache/shared-tier configurations, one stale-version mutant, eight YCSB
  packing/directory controls, complete source/allocator snapshots and ABI data.
  Both YCSB and TPCC build; only YCSB is run. Source and binary hashes are kept.
* rtl/{verilator,vcs}/: three positive depths and three mutation controls each,
  exact tested candidates and raw compile/run logs. No board integration.
* audit.json: independent raw-log, deterministic operation-count, budget,
  directory-size, paired-saving and cross-simulator reconciliation.
* ../../docs/CAPCXL_SHARED_OPTIMIZATION.txt: contracts, use and reproduction.

The local canonical arena is POSIX DRAM, so a modeled 50% cache/tier budget is
not a local physical-DRAM-saving result. Runtime/OS RSS is excluded; explicit
algorithm structures and a per-participant scratch reserve count. Hardware
slowdown <1.2x remains unverified. CXL wire requests are not coalesced; only
candidate authorization queries are batched. Retain nonadjacent/fallback
regressions. Current positive-map storage is a lower bound and uses revised
descriptors, not the original old-commit layout.

papereval/data/shared-*.csv retains all configurations; shared-*.pdf/svg and
system-shared-objects.pdf are vector exports. The main paper stays a separate
12-page draft, with a four-page shared-optimization research note. The note
is a companion artifact, not a submission-page-limit exemption.
