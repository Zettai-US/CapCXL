LATEXMK ?= latexmk
PYTHON ?= python3
CAPCXL_REPO ?= ../..
.DEFAULT_GOAL := all

.PHONY: all evidence audit clean dual-ceu-note context-grants-note latest-evidence workload-evidence
workload-evidence:
	$(PYTHON) $(CAPCXL_REPO)/tools/audit_capcxl_workload_optimization.py
	$(PYTHON) $(CAPCXL_REPO)/papereval/export_workload_optimization.py

latest-evidence:
	$(PYTHON) export_latest.py

context-grants-note:
	$(LATEXMK) -pdf -interaction=nonstopmode -halt-on-error -outdir=build context-grants-note.tex

dual-ceu-note:
	$(LATEXMK) -pdf -interaction=nonstopmode -halt-on-error -outdir=build dual-ceu-note.tex

all:
	$(LATEXMK) -pdf -interaction=nonstopmode -halt-on-error -outdir=build main.tex
	$(LATEXMK) -pdf -interaction=nonstopmode -halt-on-error -outdir=build shared-note.tex

evidence:
	$(PYTHON) export_optimization.py --repo $(CAPCXL_REPO)
	$(PYTHON) $(CAPCXL_REPO)/papereval/system-figures/build.py
	$(PYTHON) $(CAPCXL_REPO)/papereval/export.py
	$(PYTHON) export_latest.py

audit: all
	$(PYTHON) audit_paper.py

clean:
	$(LATEXMK) -c -outdir=build main.tex
