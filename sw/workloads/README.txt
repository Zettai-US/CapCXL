CapCXL application capability comparisons
=======================================

This suite uses real /dev/dax0.0 mappings on the accepted native-memory
image. Its DRAM controls use explicit shared mappings bound to NUMA node 0.
It never reboots a host, loads a driver, or programs an FPGA. The accepted
image, boot ID, DAX ownership, context CEU state and AER counters are checked
by run_guarded.py before/after every job. A failed DAX mapping never falls
back to DRAM. The selected memory region is overwritten by the workloads.

Two distinct comparisons
------------------------
Application checks: same executable and active FPGA image, application
validation disabled/enabled. Native SAT and context CEU remain enabled in
both modes. The baseline intentionally omits application authorization; it
does not provide equivalent per-object protection. Do not present an
application ratio as the cost of the hardware CEU.
Both modes retain the same allocator, mapping adapters, metadata structures
and instrumentation. Initial allocation, capability issuance and arVM task
admission occur before timing where the harness initializes a trial. The
ratios measure the incremental checks/lifecycle exercised by the timed API
paths; they do not include a separate measurement of deployment or admission
cost, and the checks-off mode is an instrumented baseline.

Hardware CEU: CAPCXL_CEU_ABLATION builds a laboratory-only image in which
privileged policy bit 198 selects checking/bypass. Both choices retain
HDM translation/range and SAT enforcement. Default builds ignore that bit.
Both choices occupy the same fitted logic; this measures runtime checking,
not area/power savings from removing the checker. The host's production
driver rejects the experimental bypass policy. A separate reviewed control
path and image acceptance are required before using it on board.
As of 2026-10-12, the user has prohibited rebooting 6787p. The experimental
image has completed local fitting with zero modeled timing violations and
passing scoped CDC checks. Full vendor signoff remains open. It must not be
installed or used for hardware performance claims until that hold is lifted
and the image/control path pass acceptance. See results/workloads-20261012/
hardware-preparation/status.json for the precise audit status.

What each workload measures
--------------------------
Qwen3-0.6B: run_qwen_capcxl.py runs actual CPU inference with all unique
FP32 weights mapped directly into CapCXL DAX, keeping KV cache and scratch
in DRAM. It verifies tensor/operator placement and paired token outputs.
This is a separate memory-tier test, not the capability on/off matrix.
See docs/CAPCXL_QWEN_INFERENCE.txt for reproduction and metric definitions.

libpgas: actual get/put/atomic API operations over allocated shared memory,
with bounds, permissions and live bearer-handle checks. Metadata is trusted
process-local DRAM; these checks are not a hostile-process security boundary.
Handles are never reused within an initialized context. Atomic accesses
check their entire eight-byte footprint and alignment. Tests cover 64 B,
4 KiB and 32 KiB objects; atomic uses 64 B objects. Operation payloads are
verified after timing, including every byte for get/put and atomic totals.
The primary matrix uses fixed-value PUTs. A separate put-change supplement
changes the selected object's value on every PUT and independently replays
the trace to verify every final byte and checksum. Its newer harness also
checks per-object atomic counts. Version tracking is timed in both check
modes; do not interpret a difference between old fixed-value PUT and this
new harness as the isolated cost of changing data. Deliberately dropping
the timed PUTs must fail verification (drop_put_negative.c is test-only).

Splash GAPBS: BFS, PageRank, connected components, triangle counting and
unit-weight SSSP. CSR index/adjacency arrays are actually read from the
selected PGAS mapping; upstream's unused CXL copies/DRAM traversal are
replaced. Algorithm property vectors remain in DRAM. Capabilities validate
an adjacency borrow, not each subsequent edge load. Independent reference
results are checked outside timing. CC/SSSP use one worker because the
upstream parallel versions have unsafe updates; others use one/four.
Three graph sizes: 4,096 / 65,536 / 524,288 vertices, degree parameter 8,
undirected ring plus seeded random edges. This is not weighted SSSP or
a claim of complete GAP benchmark-suite compliance.

Splash memcached: the real mc_handle_request PGAS storage engine, using
GET/SET ratios 100/0, 95/5, 50/50 and 0/100. Values are 128 B, 4 KiB and
32 KiB. Original BPF hooks are stubs, so this is an in-process engine test,
not an end-to-end memcached TCP/BPF deployment. One worker is used because
the upstream hash table is not thread-safe. Timed ns sum each API call;
wall_ns additionally includes reference construction/checking. Per-call
clock overhead is included identically in both modes. All returned values
and final stored values are verified. SET replacement and listener cleanup
fixes apply identically to both modes.

Damer arVM: concurrent deterministic agent sharing traces using the actual
Store, DSec/SandboxStore and pinned upstream native SpinLock. It excludes
LLM generation and evaluates sharing API overhead. The comparison is the
full DSec access lifecycle (registry, pin/grant/effect checks, logging) vs
raw Store access with the same data and native lock, not just one predicate.
Both modes initialize/admit the same tasks before timing. Payload, live
control records and lock words reside on the selected mapping; regular
files contain offset descriptors. Workloads read/search/append/mixed use
one/two/four agents and capacities 4 KiB/64 KiB/1 MiB. Summed operation
latency is ns; concurrent_wall_ns includes process/barrier startup and
must not be interpreted as pure workload throughput. The ledger's expected
unique records/count and final zero-pin state are checked after timing.
For the DRAM control, payload arenas are in tmpfs and control arenas use
ordinary file-backed page-cache mappings. Both are CPU memory bound to node
0; this is not a comparison of two anonymous-memory allocations or a storage
durability test. Capacity labels describe each Store's allocation limit.

Tigon: actual single-process TwoPLPasha YCSB RMW transactions with a Kaustav
shared-memory allocator adapter, not the unavailable original Rust cxlalloc.
The complete source import is now committed under sw/workloads/tigon/;
see tigon/CAPCXL_README.md for a build independent of the private baseline
bundle and tigon/CAPCXL_PROVENANCE.json for source hashes and exclusions.
This adapter is local-host-only; link/unlink do not implement distributed
reference tracking. Pasha NoOP coherence and pre_migrate=All are fixed in
both modes. Checks occur on each migrated-row read/write acquisition, including hits
in Tigon's local payload cache, and on shared payload copies through
SCCNoOP/TwoPLPashaHelper. They validate the full footprint and use actual
Kaustav cap_deref. The local cache policy remains enabled in both modes.
Raw metadata/pointer operations are outside this check coverage. Read/write
counters include setup and post-run validation, not only timed transactions.
request_reads/request_writes separately count migrated-row authorizations;
the runner requires at least one actual request authorization. The SCC
counter names are historical and include both requests and payload copies.
YCSB tests 4,096/65,536 keys, one/four workers, and read ratios 100/95/50/0.
The benchmark's post-warmup commit rate is the metric; normalized ns is
1e9/commits-per-second, not transaction latency. Each run has seven nominal
one-second sampling bins, discards the first two, and uses upstream's commit
count divided by five seconds. The audit checks those seven bins, recomputes
the reported count/rate and records the actual log-timestamp span so scheduling
or logging drift can be assessed. Final row layout/content is checked; read-only
runs must preserve the initial checksum. Write runs have a schema check,
not a serializability oracle. TPC-C builds, but is not included in this
validated matrix. No physical multi-host result is claimed.

Sampling and interpretation
---------------------------
run_matrix.py creates 606 jobs and 2,660 measurements at seven repetitions.
The separate pgas-update supplement adds six jobs and 84 measurements,
for 612 jobs, 2,744 measurements and 98 distinct configurations in total.
Application on/off order alternates by repetition, and matched groups are
shuffled with seed 9917. The same graph/operation seeds are used in pairs;
concurrent scheduling and Tigon's timed transaction count still vary.
Each job checks hardware errors and output validity before accepting rows.
Smokes performed while compiling are excluded from formal measurements.
CPU frequency is not fixed (governor powersave). Treat these as controlled
laboratory measurements, not publication signoff. Preserve all repetitions
and show uncertainty; a negative measured overhead is not by itself proof
of a speedup. Different capability coverage across families means their
ratios must not be pooled into a single universal capability cost.

For each configuration, overhead = 100 * (T_on/T_off - 1).
For Tigon, that is 100 * (throughput_off/throughput_on - 1), not the
percentage throughput loss. DAX/DRAM comparisons retain the same check
mode and configuration and are a memory-tier comparison, not CEU overhead.
CPU caches and each application's existing payload caches remain active.
A DAX mapping does not imply that every logical access reaches the FPGA.
These application ratios and authorization counters are not CXL bus bandwidth
measurements. Native CEU context checks do not replace the software's object
checks, so this matrix cannot establish a hardware capability speedup.

Reproduction
------------
Source pins plus file-level SHA256s are in upstream-manifest.json. Local
upstream worktrees may contain the exact pinned file state independently
of HEAD; every selected file must match before prepare_suite.py copies it.
Damer's 33 agent_sharing files and one unused Splash header were untracked
in their original local repositories: the repository HEAD alone cannot
recreate those inputs. baseline-provenance.json identifies them. A local
original-source bundle is preserved under build/workload-suite-20261012/
with its SHA256 recorded there; it is not published to GitHub. Reproduction
requires that exact local input state or bundle as well as this repository.
The originals are never edited. Reviewed changes are in patches/; new
adapters and measurement harnesses are adjacent to this document.

  python3 sw/workloads/prepare_suite.py --splash /root/Splash \
    --damer /root/Damer --output build/NEW_SUITE

Transfer that prepared directory to the exclusively owned benchmark host.
Use an already validated allocator build from tools/build_capcxl_allocator.py
(see docs/CAPCXL_ALLOCATOR.txt) with upstream/include and bin/*.o:

  python3 NEW_SUITE/sources/damer/workloads/agent_sharing/build_cxl_lock.py
  python3 NEW_SUITE/harness/build_suite.py --root NEW_SUITE \
    --allocator /root/capcxl-apps-20261012
  python3 NEW_SUITE/run_matrix.py --root NEW_SUITE \
    --output NEW_EVIDENCE --reps 7

Build dependencies include GCC/G++, clang-15, lld-15, CMake, jemalloc,
glog/gflags, Python 3 and numactl. The CXL lock dependency is pinned to
55b707259c65d79b5f12a2f216b773c2a2a84124 and is copied if locally available,
otherwise its upstream build script obtains and verifies that commit.
The guard's accepted-image evidence path is specific to this lab host;
another host or boot needs its own reviewed acceptance evidence, not a bypass.
run_guarded.py and run_matrix.py accept --native-acceptance PATH to select
that record while retaining the boot/image/capacity checks. run_matrix.py
uses its adjacent run_guarded.py; preparation copies the shared kernel-log
audit helper alongside both runners. A rotated dmesg is accepted only when
the complete unique before-snapshot boundary is retained; missing evidence
still fails the job. The actual helper is included in runtime hashes.
See docs/CAPCXL_KERNEL7.txt for the separately accepted Ubuntu 7.0 port.

--families selects graph pgas memcached arvm tigon, or the optional
pgas-update supplement. To run the latter into separate evidence:

  python3 NEW_SUITE/run_matrix.py --root NEW_SUITE \
    --output NEW_UPDATE_EVIDENCE --families pgas-update --reps 7

--resume requires the
same manifest/binary hashes and reuses only fully accepted per-job rows.
An incomplete/failed directory must be investigated and archived before
retry; the runner does not hide it or silently remove it.

Current raw evidence is on 6787p under
/root/capcxl-workloads-20261012/evidence/application-matrix-v2/.
The interrupted v1 is diagnostic only: its Tigon checks covered shared
copy boundaries but not logical accesses served by the local payload cache.
Each job retains stdout/stderr, before.json, result.json, new-dmesg.log
and rows.json; measurements.jsonl is the accepted aggregate.

Audited statistical export after completion
------------------------------------------
  python3 sw/workloads/summarize_suite.py --input COPIED_EVIDENCE \
    --output NEW_SUMMARY
The exporter refuses incomplete matrices and verifies per-job guards, input
binaries, samples, pair completeness and checksums. It writes summary.json,
capability-overhead.csv, memory-tier.csv and hardware-audit.json. Intervals
are exploratory 95% percentile bootstrap intervals (10,000 draws); seven
repetitions and many configurations do not establish publication-grade
significance. No multiple-comparison correction is claimed.

Independently audit supplemental evidence with summarize_suite.py, then
join disjoint configurations with combine_summaries.py --summaries
PRIMARY_SUMMARY/summary.json UPDATE_SUMMARY/summary.json --measurements
PRIMARY_EVIDENCE/measurements.jsonl UPDATE_EVIDENCE/measurements.jsonl
--output NEW_COMBINED. The combiner verifies each raw file's digest against
its audited report and rejects overlapping configurations or changed boots,
images, repetitions and interval methods. Keep both original reports and
their hardware-audit.json files alongside the combined export.

  python3 sw/workloads/plot_suite.py --summary NEW_SUMMARY/summary.json \
    --output NEW_FIGURES
This exports every audited configuration to a multi-page PDF plus editable
SVGs and PNG previews. The same family uses shared axis limits across pages.
Figures retain the no-check reference, exploratory intervals and scope notes.

For this completed 2026-10-12 run, export_evidence.py --root
build/workload-suite-20261012 --output NEW_RELEASE packages both original
audits, raw guard logs, measurements, CSVs, PDF/SVG figures and source/build
provenance. audit_export.py --input NEW_RELEASE independently recomputes
all point estimates from raw samples using exact fractions. Visually review
the figures and write the human assessment before publishing the release.
