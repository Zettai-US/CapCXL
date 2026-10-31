CapCXL manuscript: sharing and access-path optimization revision, 2026-10-24
====================================================================

Read capcxl.pdf: 12 total pages, 11 body pages plus references, under the
unchanged official ISCA 2026 IEEE class and 10 pt body. The research standard
is OSDI/ISCA: a specific systems problem, explicit trust/ordering contracts,
matched controls, independent correctness oracles and traceable limitations.
This is a working draft, not a claim of acceptance or completed venue signoff.

Current title:
  CapCXL: Explicit Object Sharing and Transaction-Safe CXL Authorization

The main manuscript now integrates the newest work rather than leaving it
only in architecture notes:
- Context-bound object sharing: one logical key, explicit owner grant, import,
  ordinary loads/stores, referenced TGID identities and stale-VMA withdrawal.
- Native malloc ABI with actual CPU LAM + real CXL DDR. The tag is a local
  handle; full 128-bit keys travel through grant/import control operations.
  A kernel-managed physical window is the device-visible access selector.
- Fixed 64-byte records and two ingress-bound CEUs in a SEPARATE RTL prototype.
  Two context masks are bounded; empty slots/tombstones, transport and host
  state prevent interpreting 64 B as total metadata per live native object.
- Caches and authorization batches motivated by permission lifetime and host
  cache filtering, with prior Mondrian/DeACT mechanisms acknowledged.
- The October 22 800-job two-process matrix: 40 configurations x 4 modes x 5 repeats,
  including 400 CXL jobs and 200 CXL LAM-on/off pairs. All five library families
  have explicitly scoped paths, checks and DRAM placement. LAM medians range
  from -3.60% to +4.21%; this is not isolated CEU overhead. UC CXL tier costs
  remain visible. Negative estimates are not established speedups.

Three evidence boundaries remain explicit throughout: trusted-kernel native
sharing; separately tested two-context RTL; protected CPU/cache/transport
machinery that is still a requirement. The native S21 image's two DDR stripes
are not two physical hosts or the new two-context ingress design. New scoped
native tests do not establish that the earlier full-capacity random-ring
failure has been repaired. This revision retains the same accepted boot/image and adds matched
optimization runs without rebooting or programming the FPGA.

Nine main-paper vector figures cover native architecture, read ownership,
update ordering, latest LAM pairs, historical memory, application checks,
permission caching, new access-path optimization and RTL studies. The allocator and Qwen plots remain in
figures/ and papereval, with their key results in the main text. Full labeled
40-configuration CXL-only plots, every pair and absolute rates are retained in
../../papereval/lam-cxl-only. The current catalog has 64 entries; derived paper
views are not counted as additional experiments.

Reproduction from this directory (repository Python environment shown):
  ../../build/paper-venv/bin/python export_latest.py
  python3 ../../tools/audit_capcxl_workload_optimization.py
  python3 ../../papereval/export_workload_optimization.py
  ../../build/paper-venv/bin/python ../../papereval/system-figures/build.py
  latexmk -pdf -interaction=nonstopmode -halt-on-error -outdir=build main.tex
  ../../build/paper-venv/bin/python audit_paper.py
  ../../build/paper-venv/bin/python ../../papereval/audit_figures.py

export_latest.py checks the frozen manifest and 400 raw native CXL logs through
an independent exporter, recomputes 200 ratios, compares the published tables,
and creates latest-results.tex, latest-evidence.json and the compact plot.
It does not execute hardware jobs. latest-evidence.json records all input
hashes. paper-audit.json and papereval/figure-audit.json record mechanical
checks; revision-audit.txt records the internal scientific/visual review.

ISCA 2027's CFP and OSDI 2027's CFP were checked on October 22. Detailed final
ISCA 2027 formatting remains separately announced. OSDI uses a different
format and allows 12 body pages plus references: this IEEE PDF is not labeled
OSDI-formatted. Submission ID, author review/declarations, stronger novelty
and matched comparisons remain open. submission_ready=false is deliberate.

October 31 overhead clarification
---------------------------------
The abstract and Introduction now emphasize the measured incremental LAM
range (-3.60% to +4.21% across 40 configuration medians), with its protected
UC-CXL baseline alongside it. Total CapCXL protection overhead relative to
unprotected DAX is unmeasured: both arms retain SAT/CEU. Grant/import and
withdrawal are excluded from this LAM timing. This is not a bound on every run.
The historical DAX table now labels software checks explicitly. Cached Tigon
check costs of 3.40% (4K keys, one worker, 16K cache) and 18.46% (64K keys,
four workers, 64K cache) remain configuration-specific, from separate Linux 7
cohorts. Neither is a native LAM or hardware CEU ablation. No new hardware job
was run for this revision.

Historical revision notes follow; their counts and pending states are dated.
The combined-native-LAM pending state below was resolved by the October 22
native lifecycle and workload archives described above.
--------------------------------------------------------------------------

CapCXL manuscript: hardware follow-up revision, 2026-10-15
==========================================================

Later October 21 native update: context-grants-note.tex/pdf also records the
separate temporary PID baseline. Four real two-process CXL runs on kernel 7.0
pass explicit sharing/withdrawal over 64 KiB; seven Linux driver mutants are
detected using RAM/MMIO models. The native driver trusts the kernel and uses
the existing S21 windows, not the new protected-ingress RTL. This result is
not a native LAM key channel, hostile-OS enforcement, 64-byte total metadata
claim or performance sample. See docs/CAPCXL_PID_WINDOWS.txt and the matching
results/pid-windows-20261021 archive at the repository root.

The same supplement records the small-object malloc-ABI follow-up: three
native CXL runs at 16 requested sizes from 1 B to 8 KiB, plus a separate
6.18 KVM/RAM LAM run and three allocator mutants. Hardware allocation remains
4 KiB per independently shared object. Keys use the control path and LAM is
a local handle; combined bare-metal LAM+CXL is pending. See
docs/CAPCXL_SHARED_MALLOC.txt and results/shared-malloc-20261021.

Subsequent 2026-10-21 revision: context-grants-note.tex/pdf implements the
user's two-process/context-ID requirement as explicit owner-authorized grants.
Its two CEUs require key AND ingress-bound grant, sharing one 64-byte record.
Build with make context-grants-note. This changes the earlier pure-bearer
contract below; the original model and historical native measurements are not
evidence of the new profile. Native protected ingress/key transport is pending.

2026-10-21 architecture revision: dual-ceu-note.tex/pdf specifies fixed
64-byte allocation descriptors, two host-facing CEUs and explicit multi-host
ALLOC/SHARE/OFFER/IMPORT under an untrusted-OS threat model. Build it with
make dual-ceu-note. Its 36 model/TLS tests and 12 mutation controls are in
results/dual-ceu-20261021/accepted. Protected execution and hardware attestation
are premises, not measured implementations. This two-page note is separate
from the historical 12-page baseline below; it does not relabel that baseline's
trusted-host hardware results as untrusted-OS enforcement.

capcxl.pdf is the reviewed 12-page draft: 11 body pages and one references
page. main.tex builds the complete manuscript independently of Overleaf.
Challenges and Design Insights motivate permission reuse and bounded weight
reuse. Evaluation addresses six research questions using six vector evaluation
figures; three new architecture/data-path/update-order diagrams replace the
earlier drawings. Editable vector sources are in papereval/system-figures/.

Evaluation now covers dense hardware memory validation; scalar, dependent
and concurrent read kernels; all 98 Linux 6.18 application configurations;
Linux 7.0 memory/allocator/PUT reruns; allocator phase borrowing; Qwen
storage and bounded DRAM weight reuse; 266 application permission-cache jobs;
native RTL correctness, cache integration and negative controls;
predecessor admission/fairness/proofs; the read-window candidate; physical
integration and remaining comparisons. The abstract, introduction, related
work and conclusion agree with these evidence boundaries. Repeated design
explanations were shortened without altering fonts, margins or the class.

Complete experiment entry point: ../../papereval/README.txt.
All 43 experiment families/status entries: ../../papereval/catalog.json.
All application configurations: ../../papereval/figures/all-configurations.pdf.
Other cohorts and all predecessor profiles: ../../papereval/figures/other-experiments.pdf.
Raw and recomputed values, input digests, source snapshots, script and audits
are in ../../papereval/ and ../../results/. Companion plots are artifact
material, not extra body pages claimed exempt from submission limits.

Evidence boundaries
-------------------
Hardware SAT/context CEU stays enabled in application on/off comparisons.
Measured software-check overhead differs by workload policy and baseline;
no pooled capability cost or measured hardware CEU speedup is claimed.
Qwen reaches 4.546x original-FP32 decode with an 832 MiB DRAM weight-cache
budget (830.75 MiB resident), still 6.584x slower than its DRAM control. This
is hybrid payload placement, not a permission-cache or hardware-CEU speedup.
Tigon permission caching reduces 4K-key DAX check overhead from 28.88% to
3.40%; a separate 64K-key/64K-entry run changes 39.52% to 18.46%. Too-small
caches and the first linear implementation regress and remain in the artifact.
Performance uses frozen pre-fork-prepare sources; timed jobs never fork.
The 2026-10-13 lifecycle snapshot passes ten allocator cases/four mutants.
Three inference repeats, seven Tigon pairs and shared-host variation limit
generalization. Current RTL cache tests agree across VCS/Verilator. Matched
450 MHz SAT-shell fits pass (+0.189 ns with cache, +0.173 ns without), but
full-board timing/CDC and deployment remain open for cache/read-window RTL.

export_optimization.py checks and regenerates challenge/inference macros.
../../papereval/export.py reconstructs 404 application overhead/tier estimates
from 2,828 samples, validates other figure inputs, and emits PDF/SVG, source
CSV and evaluation-ranges.tex. Historical results.tex and cycle-table.tex
remain tied to historical-evidence.json; their original reports are now
preserved under ../../papereval/evidence/. The old admission.pdf is retained
as a legacy artifact and is no longer used by main.tex.

Build and audit
---------------
With latexmk, pdfLaTeX and IEEEtran.bst:
  make

With Python, NumPy and Matplotlib, from this directory in the repository:
  make evidence

With PyMuPDF and pdffonts, check the built paper:
  make audit PYTHON=/path/to/python-with-pymupdf

Figure coverage, embedded fonts, vector content and 8 pt labels:
  /path/to/python-with-pymupdf ../../papereval/audit_figures.py

paper-audit.json records 20 passing mechanical checks. Scientific/figure
review is recorded in revision-audit.txt. SHA256SUMS covers this package
except itself, build outputs and Python caches.

Venue and synchronization
-------------------------
The IEEEtran class remains the unmodified official ISCA 2026 class.
ISCA 2027's official CFP was checked on 2026-10-13; it announces strict
figure/readability checks and says detailed submission instructions will
be published separately: https://iscaconf.org/isca2027/submit/callforpapers.php
Current 12-page layout and readable grayscale figures are not certification
of final ISCA 2027 compliance. submission_ready=false remains intentional.

Complete sources, PDF, plots and provenance are published in CapCXL GitHub.
The local Overleaf checkout receives matching editable manuscript sources;
Overleaf Git authentication was unavailable, so no remote service update
is claimed. Import the .tex/.bib files, IEEEtran.cls and figures/ using
main.tex as the main document. Application and inference measurements used the already accepted device.
During that October 13 revision, the host was not rebooted and the image was
not changed. October 15 recovery and new measurements are documented below.

2026-10-14 source/simulation update
---------------------------------
The main draft remains 12 pages, including references. Challenges and Evaluation
now describe object packing, authorization batching and bounded shared placement,
retaining prior hardware measurements as the historical baseline. The companion
shared-optimization.pdf (four pages; source shared-note.tex) contains complete
mechanisms, negative results, local/simulation figures and the planned hardware
experiment. It is not a conference page-limit exemption.

Six allocator cases, three allocator mutants, eight local YCSB controls,
144 private-cache/shared-tier cases and a stale-version mutant pass. VCS and
Verilator agree at batch depths 1/2/4 and detect three RTL mutants each. These
are not new hardware results: the card is assigned elsewhere. No 1.2x slowdown,
physical 50% DRAM saving, board integration or timing/CDC acceptance is claimed.
See ../../docs/CAPCXL_SHARED_OPTIMIZATION.txt and the source audit in
../../results/shared-20261014/audit.json. New paper-note citations to local
results are supported by those snapshots; no new external-paper claim is added.

2026-10-15 native hardware follow-up
----------------------------------
The accepted CapCXL image is restored with authorized cold boot, and an early
DAX/kmem automatic-binding race is fixed before authorization. Full 4 GiB
acceptance, allocator/contract tests, 112 Tigon jobs and 756 placement jobs pass.
All observations, source/binary hashes and startup failure evidence are in
../../results/hardware-20261015/. The original cohorts remain separate.

The main draft remains 12 pages (11 body + references). Evaluation now reports
measured packing and placement, including regressions and missed targets.
The updated shared-optimization.pdf adds hardware methods, per-scenario target
counts, two vector hardware figures and deployment boundaries. Original local
metadata/counter figures remain in papereval; the note avoids duplicating them.
This companion is a research artifact, not a submission-page-limit exemption.

At 50% DRAM, shared hot placement has medians below 1.2 in 6/9 skewed scenarios,
with all seven observations below 1.2 in 5/9. Uniform medians are 3.16–9.83;
private caches do not reach the target. CPU frequency and background service
activity are not controlled. Authorization batching remains simulation-only;
SAT/CEU are on throughout and no isolated hardware CEU benefit is claimed.

Reproduce data audit with tools/audit_shared_hardware.py and figures with
papereval/export.py from the repository root, then make in this directory.
The mechanical paper audit and shared-note-audit.json verify the outputs;
submission_ready=false retains the stated missing comparisons and venue review.

October 16 capacity revision
----------------------------
The main paper remains 12 pages (11 body + references); the companion is now
six pages. It adds full native 32 GiB acceptance, five shared-capacity cases,
Tigon's 31 GiB aggregate allocation contract and capacity-accounting.pdf.
The older 4 GiB performance cohorts and their denominators are unchanged.
Physical capacity, application record overhead and hypothetical external CEU
metadata are distinct; independent per-object hardware policy is not supplied
by this revision. See capacity-note.tex and docs/CAPCXL_CAPACITY.txt.
Replay with tools/audit_capacity_hardware.py, export.py, make, audit_paper.py
and tools/audit_shared_paper.py. Vendor signoff and submission readiness
remain false for the documented open comparisons.

October 17 bearer design review
-------------------------------
The revised target keeps transparent CPU loads/stores and uses transferable
bearer authority. Valid copied or stolen pointers therefore confer the same
rights. Sparse records scale with live grants, not physical 1 KiB slots.
The paper distinguishes this proposal from the measured trusted-context path
and dense ABI-3 directory. LAM strips tags before paging; key transport and
CPU-cache enforcement remain unresolved. SADRA is cited as a preprint with
different process-bound authority and request transport.

The main PDF remains 12 pages, and the companion now has seven. Both pass
mechanical checks. The main abstract and evaluation also disclose the later
randomized full-payload failure; earlier dense-pattern passes are historical
evidence, not a blanket reliability claim. See the design review under docs/
and results/keyed-pointer-20261017/ for the CPU-only probe's EINVAL result.

October 24 optimization evidence
--------------------------------
RQ5 now separates local allocation-record packing from hot-path reuse. The
prior 800-job allocator/GAPBS cohort remains distinct from the new 840-job
four-family cohort (420 native CXL, 30 configurations, five repeats, LAM on).
The new baseline retains the 32 B allocator and shares a Memcached denied-
transfer correctness fix with every arm. No historical binary is relabeled.

libpgas bounded copies, Tigon immutable directory caching, arVM locked
operation snapshots and Memcached response-buffer reuse retain checks and
locking. All configurations, regressions, paired samples, temporary-space
bounds and DRAM controls remain in papereval/workload-optimization. Challenge
and Discussion distinguish observed behavior from recommended future work.
In particular, 64-bit copies and full snapshots are not universal defaults.

21 software control executions and 13 detected semantic/boundary mutants
support the candidate. Negative permissions/corruption are tested on DRAM;
native jobs test trusted-kernel grants and revoked mappings. This does not
add hostile-OS enforcement, a hardware CEU ablation, physical multi-host
results, total-memory-cap compliance or wire-transaction coalescing.
