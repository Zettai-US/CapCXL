#!/usr/bin/env python3
"""Export the separately accepted native LAM workload cohort, offline."""
import json
from pathlib import Path
import subprocess
import sys
ROOT=Path(__file__).resolve().parents[1]
def main():
 evidence=ROOT/'results/lam-workloads-20261022'
 audit=json.loads((evidence/'audit.json').read_text())
 assert audit['passed'] and audit['accepted_jobs']==800 and audit['configurations']==40
 subprocess.run([sys.executable,str(ROOT/'sw/workloads/lam_shared/analyze.py'),
                 '--evidence',str(evidence/'matrix'),'--output',str(ROOT/'papereval/lam-workloads')],check=True)
 exported=json.loads((ROOT/'papereval/lam-workloads/report.json').read_text())
 assert exported==json.loads((evidence/'analysis/report.json').read_text())
 subprocess.run([sys.executable,str(ROOT/'papereval/export_lam_cxl_only.py')],check=True)
if __name__=='__main__':main()
