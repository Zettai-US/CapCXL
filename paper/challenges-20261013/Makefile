LATEXMK ?= latexmk
PYTHON ?= python3
CAPCXL_REPO ?= ../..
.DEFAULT_GOAL := all

.PHONY: all evidence audit clean dual-ceu-note context-grants-note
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

audit: all
	$(PYTHON) audit_paper.py

clean:
	$(LATEXMK) -c -outdir=build main.tex
