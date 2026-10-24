CapCXL complete paper evaluation
===============================

Entry points
------------
Main manuscript: ../paper/challenges-20261013/capcxl.pdf (12 pages).
Evaluation source: ../paper/challenges-20261013/eval.tex.
All application configurations: figures/all-configurations.pdf (8 pages).
Other accepted cohorts/RTL profiles: figures/other-experiments.pdf (4 pages).
Experiment coverage/status/source mapping: catalog.json.
Local build and diagnostic report inventory: diagnostic-index.json.
Recomputed values: data/*.csv and data/configurations.json.
Analysis audit: audit.json. Figure QA: figure-audit.json.

The catalog covers 64 experiment/status entries. The October 22 manuscript
revision makes explicit object grants, native LAM+CXL sharing and the separate
two-context RTL design its main narrative. Five evaluation figures show the
latest 40-configuration CXL-only LAM comparison and historical memory,
application-check, permission-cache and RTL measurements. Three system diagrams
show native sharing, read ownership and policy-update ordering. The full
allocator and Qwen plots remain companion artifacts, with their findings in
the text. All configurations, raw pairs and failed controls remain available.
The companions are research artifacts, not extra body pages claimed exempt
from a conference submission limit.

The paper's latest-evidence.json and revision-audit.txt map claims to sources,
trust boundaries and remaining submission-quality gaps. Its 12-page IEEE
working layout is not certified ISCA 2027 or OSDI formatting. Reproduce the
compact latest main-paper plot and macros without hardware access with:
  python3 ../paper/challenges-20261013/export_latest.py
See figures/eval-lam-sharing.pdf and system-figures/native-sharing.tex.
The new view reuses existing measurements; it does not add a catalog entry.

The October 21 temporary PID baseline adds four native two-process runs over
64 KiB of shared CXL DDR, with explicit grants, selective withdrawal and stale
mapping tests. Seven semantic driver mutations are detected separately using
RAM/MMIO models. This is trusted-kernel lifecycle acceptance on the existing
S21 image, not protected-ingress RTL deployment, native LAM key transport or
new performance samples. See ../docs/CAPCXL_PID_WINDOWS.txt and
../results/pid-windows-20261021/audit.json. Historical performance denominators
and figures are unchanged.

The subsequent malloc-ABI cohort validates requested sizes from 1 B to 8 KiB
with independent 4 KiB backing pages: three native CXL runs without LAM and
one separate 6.18 KVM/RAM LAM run, plus three semantic allocator mutants.
It adds lifecycle coverage, not performance samples, hardware byte bounds
or combined bare-metal LAM+CXL evidence. See ../docs/CAPCXL_SHARED_MALLOC.txt.

The October 22 reboot and matching-driver activation add a separate combined
bare-metal LAM+CXL cohort: three two-process malloc runs under 6.18-rc5,
each with 16 sizes, 32 grants, 16 withdrawals and 1024 cross-tag aliases.
The source and S21 image are unchanged; current-boot attestation, module hashes,
AER/log checks and zero remaining window references are archived in
../results/shared-lam-native-20261022. LAM remains a local handle and keys use
grant/import control operations. This adds no performance samples, per-load
key transport, hostile-OS isolation or hardware byte bounds.

The separate October 22 workload cohort adds 800 accepted two-process jobs:
40 configurations, four DRAM/CXL x LAM-off/on modes, five paired repetitions.
It covers libpgas, Splash GAPBS, the Memcached PGAS GET/INCR engine, Damer
Store/DSec and the Tigon CCHashTable/TwoPL path. All 400 native CXL jobs check
same-key import denial before grant and stale-mapping faults after withdrawal.
Five DRAM-only semantic mutations confirm the workload correctness oracles.
See lam-workloads/summary.txt, lam-workloads/comparisons.pdf and the five-page
lam-workloads/absolute-throughput.pdf. Every pair is retained in CSV. Observed
min/max bars are not confidence intervals. UC CXL versus cached DRAM explains
the comparison scope; memory-tier slowdown is not isolated LAM/CEU overhead.
This is not full distributed Tigon, a Memcached network service or arVM LLM
inference. Reproduce this cohort alone, without hardware access, with:
  python3 ../tools/audit_capcxl_lam_workloads.py
  python3 export_lam_workloads.py
The complete methodology is ../docs/CAPCXL_LAM_WORKLOADS.txt. Historical
performance denominators and historical plot files remain unchanged. The
latest manuscript integrates a separate compact LAM view.

For a direct CXL+LAM/CXL comparison, see lam-cxl-only/README.txt and
lam-cxl-only/comparison.pdf. This view selects the same 400 native jobs,
normalizes LAM-on to LAM-off within each configuration/repetition, and excludes
DRAM from the denominator. All 40 configurations, absolute times/throughputs,
and 200 pairs are in configurations.csv and pairs.csv in that directory.
It adds no new measurements. Reproduce from this directory with:
  python3 export_lam_cxl_only.py

The October 17 keyed-pointer diagnostic records an unavailable LAM kernel API
(EINVAL) despite the CPU feature flag. It performs no CXL/DAX access and makes
no transport or performance claim. The bearer/transparent-load design review
is in ../docs/CAPCXL_KEYED_POINTER_DESIGN_REVIEW.txt; sparse grant accounting is
a proposal, distinct from the dense directory baseline.

The October 19 VCS regression passes 96 positive cases and detects nine
deliberately broken controls across 21 suites. A behavioral LAM/page mapping
drives actual SAT/context CEU/mc_top: 8,192 cross-tag data checks and 896
denied accesses pass, while invented physical tag reattachment is caught.
These are functional RTL/model boundary results, not native CPU key
transport, physical DDR/timing acceptance or additional performance samples.
See ../docs/CAPCXL_VCS_VALIDATION.txt and ../results/vcs-20261019/audit.json.

A distinct uncached keyed-transport RTL prototype now connects a keyed LSU
boundary through a full-key endpoint and AXI bridge to SAT/context CEU/mc_top.
VCS and Verilator pass the integrated path; six unsafe mutations are detected.
Standalone Quartus synthesis passes with unresolved reset-release DRCs. CPU/MMU,
RAM and FIFO behavior remains modeled; this is not a native x86/CXL deployment
or a cached-CPU security result. See ../docs/CAPCXL_KEYED_TRANSPORT_RTL.txt and
../results/keyed-rtl-20261019/report.json. The older model below covers a broader
cached-host architectural contract and remains separately labeled.

The follow-up RTL stress cohort fixes timeout VALID withdrawal and propagates
host/adapter faults to shared-domain admission. Thirty-two VCS seeds cover
262,656 CPU-port operations and 132,544 AXI-adapter operations; eight seeds are
cross-checked with Verilator. Fourteen semantic mutations are detected, including
fault-line disconnection. Independent data/permission oracles, split AW/W,
reset, revoke, late replies and sparse 32 GiB keyed integration are included.
These counts are functional coverage, not workload throughput. Hardware gates
remain false; see ../docs/CAPCXL_KEYED_STRESS_VALIDATION.txt and
../results/keyed-stress-20261019/report.json.

The separate keyed-transport host-extension model has 37 passing functional
tests and eight detected security mutations. It carries a 128-bit key beside
the translated address, gates warm cache hits, preserves canonical physical
coherence and drains all hosts before revocation commit. The logical reference
costs 24 bytes. See ../docs/CAPCXL_KEY_TRANSPORT_CONTRACT.txt and
../results/keyed-transport-20261017/report.json. These are architectural-model
results with assumed authenticated transport, not native CPU/CXL, RTL or
performance evidence. Replay and verify the archived source/log hashes with:
  python3 tools/check_capcxl_transport.py --output build/keyed-transport-replay --verify-archive results/keyed-transport-20261017

The shared-object companion now includes the dynamic-directory RTL
and a separate 31.0293 GiB cohort. The old context-CEU CXL run FAILED random
pointer-ring readback after its sequential phases passed. The same-size DRAM
control passed. See dynamic-audit.json, data/dynamic-full-payload.csv/.tex and
../results/dynamic-20261016 for all 15 observed samples and the failure evidence.
No dependent-load latency exists for the failed CXL run. The new directory RTL
passed both simulators and synthesis. Routed S14 still fails setup at -0.290 ns
(33,770 enumerated violating pairs); deployment and hardware acceptance remain
pending. Recompute this distinct cohort with export_dynamic.py.
The editable system-dynamic-directory figure shows the metadata miss/fill path
and cooperative update sequence; it does not imply measured hardware speedup.
The old image also passes three complete candidate-record pattern sweeps of
the proposed metadata backing region. This is a storage check, not evidence
that the new object CEU has run on hardware.

Coverage and denominators
-------------------------
* Linux 6.18 application matrix: 98 configurations, 612 jobs, 2,744 samples.
  Families: libpgas (10), Splash GAPBS (24), Splash memcached engine (12),
  Damer arVM (36), Tigon YCSB (16). Seven paired on/off repeats per tier.
* Linux 7.0 changing-PUT: 3 cohort/configurations, 6 jobs, 84 samples.
  These are independent reruns, not three new workload definitions and not
  a repeat of the full 98-configuration matrix.
* Allocator: 84 samples each on Linux 6.18 and 7.0; 12 API tests per cohort.
* Memory: 90 kernel observations across three distinct acceptance cohorts
  (6.18 stream, 6.18 flash, 7.0 flash), plus full exposed-capacity tests.
* Cold AVX2 read scaling: 24 observations; Qwen: 12 timed observations across
  two storage formats and two tiers, with three repeats in each cell.
* Qwen bounded weight cache: 30 timed observations, five capacities, three
  repetitions per tier/capacity; separate 768 MiB pilot retained.
* Application permission cache: 266 Tigon jobs/samples in three independent
  cohorts (112 linear + 112 eight-way + 42 larger-capacity follow-up). All use
  their own contemporaneous off/uncached controls and seven paired repeats.
* Current cache RTL: cross-simulator unit/native tests, three mutation controls,
  window integration, and matched 450 MHz SAT-shell fits. Cache-on/off worst
  setup is +0.189/+0.173 ns; the initial -0.372 ns cache fit remains published.
  These isolated physical reports do not establish full-board timing or CDC.
* Earlier native RTL/control tests, negative controls, 336 matched predecessor
  profiles, fairness, proofs, synthesis retention and physical reports.
* Read-window depths 1/2/16/32 remain functional simulation only.

All hardware arms retain SAT/context CEU. Application on/off measurements
change trusted software checks, not hardware authorization. No hardware CEU
speedup is measured. Check policies, workload granularity, caches and instrumented
baselines differ; do not average costs across workload families.

Overhead is 100*(median of paired time_on/time_off ratios - 1).
Tier ratio is median(DAX time)/median(DRAM time), within one check mode.
Tigon uses inverse commit rate, arVM sums worker API times, GAPBS times an
algorithm, and other APIs use their stated operation counts. None of these
metrics can be silently renamed transaction latency or link bandwidth.

Whiskers in complete configuration figures are exploratory, unadjusted 95%
empirical bootstrap intervals. The paired-median bootstrap distribution is
computed exactly for seven observations; tier ratios independently reproduce
10,000 seeded bootstrap draws. They are not family-wide confidence bounds.
The main distribution overview has estimates only; it does not hide intervals
behind a claim of statistical significance. Other measured figures show every
observed sample and medians. Deterministic RTL plots have no statistical CIs.

Reproduce without hardware
--------------------------
From the repository root, with Python 3, NumPy and Matplotlib:

  python3 tools/audit_qwen_cache.py
  python3 tools/audit_permission_cache.py
  python3 tools/audit_permission_cache_rtl.py
  python3 papereval/system-figures/build.py
  python3 papereval/export.py
  python3 paper/challenges-20261013/export_optimization.py --repo .
  make -C paper/challenges-20261013

With PyMuPDF and pdffonts also installed:

  python3 papereval/audit_figures.py
  python3 paper/challenges-20261013/audit_paper.py

The exporters validate inputs and overwrite generated CSV/JSON/vector figures
and numerical TeX fragments. They do not access a device, SSH, reboot, reprogram
an FPGA, or run a benchmark. Raw published results remain under ../results/;
source-snapshots.json identifies exact copies of previously local-only older
reports now preserved in evidence/. Published result-package checksums were
verified during this revision. snapshot hashes are checked during every export.

The plotting contract is chart-contracts.json. PDF and editable SVG use the
same data, fixed semantic colors, filled/open symbols and line styles; fonts
are embedded in PDF without Type 3. Figure sizing is fixed at 3.5 or 7.25 inches
for the current IEEE template. No rasterized bar charts or synthetic error bars.

Limits and exclusions
---------------------
Variable CPU frequency, shared-host effects, short runs, seven repeats and
many comparisons limit significance claims. Three inference repeats and
noninterleaved storage configurations are diagnostic. Application cache performance uses frozen sources predating fork-prepare
hardening; timed workloads never fork. The current source separately passes
ten real-allocator cases and four mutation controls. A shared lock remains on
every hit; high update-rate cost, arVM caching and endpoint-cache locality are
unmeasured. Negative overheads
remain in all plots and do not establish a hardware protection benefit.
Incomplete preflights/activation attempts and interrupted workload matrices
are indexed in catalog.json, excluded from accepted performance denominators.
Older and newer source snapshots cannot establish each other's timing or
correctness. The 210 local report entries are engineering provenance, not 210
independent experiments. Some original workload source inputs remain available
only in the local baseline bundle; see ../sw/workloads/baseline-provenance.json.
Public raw measurements suffice for regenerating all published figures.

Venue and delivery
------------------
The manuscript retains 11 body pages plus one references page, unmodified
IEEEtran class, 10 pt body text and native template margins. Current figure
labels are at least 8 pt at final placement and must be rechecked against the
final target venue rules. The official ISCA 2026 guidelines require readable
figures that remain distinguishable in grayscale:
https://iscaconf.org/isca2026/submit/guidelines.php
The ISCA 2027 CFP, checked 2026-10-13, announces strict Phase 0 figure/readability
checks and says detailed submission/format instructions will follow:
https://iscaconf.org/isca2027/submit/callforpapers.php
This is an audited working draft, not certification of submission readiness.
The sources/PDF are pushed with the repository. Overleaf Git authentication
was unavailable in the prior writing task; local manuscript synchronization
does not imply an update to that remote service.

Source-only shared-object revision (2026-10-14)
---------------------------------------------
The three new catalog entries retain deployed measurements as historical
baselines. results/shared-20261014/audit.json reconciles eight packing controls,
144 local cache/shared-tier cases and both simulators' authorization batches.
No new CXL performance measurement is implied. That source-only cohort does not establish the below-1.2x DRAM target; the
separate October 15 hardware follow-up below now tests it.
Local canonical payload is POSIX DRAM: its modeled budget is not physical
DRAM savings. Nonadjacent/fallback cycle regressions remain visible.

New tables: data/shared-{tigon,hybrid,rtl}.csv.
New vector figures: figures/shared-{metadata,authorization,placement}.pdf/svg
and figures/system-shared-objects.pdf (editable TikZ source).
Source and hardware companion: ../paper/challenges-20261013/shared-optimization.pdf.
Its source is shared-note.tex. The main manuscript remains 12 pages; the note
is an artifact, not an exemption from a submission page limit.

Reproduce new checks/plots with tools/audit_shared_optimization.py followed by
papereval/export_shared.py. The full export.py also regenerates these plots.
shared-audit.json binds them to their independent source audit.

Native hardware follow-up (2026-10-15)
-----------------------------------
results/hardware-20261015/ is a new boot/source cohort. It restores the accepted
image, fixes early DAX/kmem automatic binding before authorization, and passes
full 4 GiB correctness, 12 allocator API cases, 84 allocator observations, six
DAX application contract cases, 112 Tigon jobs and 756 placement jobs. These
counts do not change historical sample denominators. Native SAT/CEU stays on.

At 64K keys, paired allocations save 3.00 MiB and improve median CXL throughput
by 11.0% with a fixed directory, versus 2.6% with resized capacity. Small-key
medians are slightly below one. Packing and capacity are separate ablations.

At 50% DRAM, shared hot placement reaches medians below 1.2 in 6/9 skewed
scenarios; 5/9 have all seven ratios below 1.2. Uniform medians are 3.16–9.83.
Private caches miss the target. Budget counts explicit metadata and scratch
but excludes runtime/OS RSS. Processes emulate cooperating clients on one host.
Host CPU caches remain enabled and the hot set fits LLC. Frequency was not
locked; background NVIDIA initialization diagnostics are retained. All 879
raw AER snapshots match the 195-counter native baseline. The final DAX device
is idle and ready; BMC image and flash-content checks also pass.

New data: data/shared-hardware-{tigon,hybrid,hybrid-summary}.csv.
New vector figures: figures/shared-hardware-{packing,placement}.{pdf,svg}.
Audit: shared-hardware-audit.json and ../results/hardware-20261015/workload-audit.json.
Run tools/audit_shared_hardware.py and tools/test_shared_hardware_audit.py first;
export.py invokes export_shared_hardware.py after exporting earlier cohorts.
The new whiskers are observed min/max of seven paired ratios, not confidence
intervals. Historical source/simulation figures remain available separately.
Authorization-batching RTL is not deployed; no CXL packet coalescing, hardware
CEU on/off cost, or physical multihost result is inferred from this cohort.

Native 32 GiB capacity cohort (2026-10-16)
----------------------------------------
The catalog now indexes 48 families, with new source, host-DRAM, native
capacity, shared-capacity and hypothetical CEU-metadata layers separate.
Full physical 32 GiB passes four dense patterns and 17 partial-write windows;
SAT/context CEU stays enabled. Five guarded four-process allocation cases and
Tigon's 31 x 1 GiB contract pass. Same-count compact placement removes 15.06
GiB of duplicate CXL reservation. Full 1/4/16 KiB objects use 56.888/62.060/
63.503 GiB combined CXL+DRAM payload with 6.251/1.563/0.391% explicit allocation
overhead. These are capacity/correctness observations, not new slowdown data.

The measured 32 GiB capacity does not implement hardware per-object coverage.
The 32 B/object CEU backing-table chart is hypothetical; legacy 96 KiB
state and native range checks must not be relabeled as such a table.
The global 128 MiB memmap counter delta is separate from CEU metadata and
does not measure total OS overhead. Full vendor signoff remains open.

Run tools/audit_capacity_hardware.py, then export_capacity.py (also invoked by
export.py). Audit links: results/capacity-20261015/hardware/audit.json and
capacity-audit.json. New vector figure: figures/capacity-accounting.pdf/svg.
Raw chart tables: data/capacity-{hardware,memory,correctness,metadata}.csv.
The same-boot 30 memory-kernel samples remain separate from earlier cohorts.

The October 24 allocator/GAPBS companion adds a separate 800-job matched
experiment (400 native CXL), six native allocator lifecycle runs, three KVM
allocator mutants and nine warmed graph permission controls. Native records
shrink from 104 to 32 bytes; the graph modes isolate single-read offsets and
a timed private CSR-index cache. See allocator-gapbs/report.json, paired.csv,
tier-pairs.csv and figures/gapbs-optimization-{cxl,dram}.pdf. The 16-window
limit, dense FPGA metadata and trusted-kernel scope remain unchanged.
Recompute with tools/audit_capcxl_allocator_gapbs.py from the repository root,
then papereval/export_allocator_gapbs.py. RQ5 now summarizes these findings;
the full paired companion remains separate from the new four-family cohort.

Four-family workload optimization (October 24)
----------------------------------------------
workload-optimization/report.json and paired.csv retain the new 840-job
cohort, including 420 native CXL jobs. LAM stays on; baseline/copy64/locality
are matched within each configuration and repetition. Figures show all 30
configurations and five-pair min/max, not confidence intervals. Small-copy
and append regressions remain visible. The common Memcached denied-transfer
fix applies to every arm. No hardware, kernel, allocator or check-off change
is attributed to these access-path variants.

Replay tools/audit_capcxl_workload_optimization.py, then
papereval/export_workload_optimization.py. The latter writes the main-paper
figure and workload-results.tex; export.py includes the same export without
changing historical denominators. Sources, binaries, controls, excluded
preflights and final native state are in results/workload-opt-20261024.
See docs/CAPCXL_WORKLOAD_OPTIMIZATION.txt for scope and reproduction.
