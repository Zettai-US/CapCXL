#!/usr/bin/env python3
"""Compile native vector diagrams; no raster rendering or external services."""
from pathlib import Path
import shutil
import subprocess

here = Path(__file__).resolve().parent
root = here.parents[1]
out = root/'build/system-figures-20261013'
out.mkdir(parents=True, exist_ok=True)
for name in ('architecture', 'native-sharing', 'datapath', 'update-timing', 'permission-cache', 'shared-objects', 'dynamic-directory'):
    result = subprocess.run(['pdflatex','-interaction=nonstopmode','-halt-on-error',
        '-output-directory',str(out), name+'.tex'], cwd=here, capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stdout[-4000:])
    for directory in (root/'papereval/figures', root/'paper/challenges-20261013/figures'):
        shutil.copyfile(out/(name+'.pdf'), directory/('system-'+name+'.pdf'))
    print(name, 'compiled')
