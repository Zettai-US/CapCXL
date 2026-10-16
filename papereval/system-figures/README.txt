Editable CapCXL system diagrams
================================

architecture.tex shows host/endpoint boundaries and both DDR stripes.
datapath.tex shows request ownership and response retirement.
update-timing.tex shows a stalled write delaying policy replacement.
permission-cache.tex separates application descriptor reuse from the RTL
SAT cache; CEU/HDM remain active. This fourth diagram is a companion artifact.
dynamic-directory.tex shows the ABI-3 demand-filled DDR directory, per-stripe
metadata cache and cooperative update protocol. Each 1 KiB slot has two 16 B
replicas. The drawing describes implemented RTL, not measured hardware timing
or speedup. Full lookup and cache fills share the actual memory backend.

From the repository root, with pdfLaTeX, TikZ and the standard mathptmx fonts:

  python3 papereval/system-figures/build.py

The builder emits native vector PDFs to papereval/figures/ and the manuscript's
figures/. Shared fonts, colors and line styles are in style.tex. Manuscript
widths are 184.15 mm (two columns) and 88.9 mm (one column). Labels are 8.5 pt.
Diagrams encode roles through labels, shapes and line styles as well as color.
No device access or image-generation service is needed to rebuild them.
