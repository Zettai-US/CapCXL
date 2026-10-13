CapCXL manuscript: complete evaluation revision, 2026-10-13
==========================================================

capcxl.pdf is the reviewed 12-page draft: 11 body pages and one references
page. main.tex builds the complete manuscript independently of Overleaf.
Section III retains Challenges and Design Insights. Section IX is rewritten
around six research questions and five new vector evaluation figures.

Evaluation now covers dense hardware memory validation; scalar, dependent
and concurrent read kernels; all 98 Linux 6.18 application configurations;
Linux 7.0 memory/allocator/PUT reruns; allocator phase borrowing; Qwen
storage optimization; native RTL correctness and negative controls;
predecessor admission/fairness/proofs; the read-window candidate; physical
integration and remaining comparisons. The abstract, introduction, related
work and conclusion agree with these evidence boundaries. Repeated design
explanations were shortened without altering fonts, margins or the class.

Complete experiment entry point: ../../papereval/README.txt.
All 30 experiment families/status entries: ../../papereval/catalog.json.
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
The original-BF16 Qwen result is 1.87x faster decode on the deployed image,
with FP32 computation and timed conversion, but still 15.89x slower than
its DRAM control. Three repetitions and consecutive storage configurations
are diagnostic. The read-window candidate is simulation-only. Earlier
physical reports, even modeled timing passes, do not certify that candidate.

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
main.tex as the main document. No hardware was accessed for this revision.
