#!/usr/bin/env python3
"""Mechanical and evidence-link audit for the four-page companion note."""
import hashlib,json,re,subprocess
from pathlib import Path
import pymupdf
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'paper/challenges-20261013'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 doc=pymupdf.open(P/'build/shared-note.pdf');text=' '.join(' '.join(p.get_text().split()) for p in doc)
 log=(P/'build/shared-note.log').read_text();source=(P/'shared-note.tex').read_text()
 fonts=subprocess.check_output(['pdffonts',str(P/'build/shared-note.pdf')],text=True).splitlines()[2:]
 outside=[];plots=[]
 for i,p in enumerate(doc):
  for b in p.get_text('dict')['blocks']:
   for line in b.get('lines',[]):
    for s in line['spans']:
     if not s['text'].strip():continue
     x0,y0,x1,y1=s['bbox']
     if x0<43 or x1>569 or y0<0 or y1>792:outside.append(dict(page=i+1,text=s['text'],bbox=s['bbox']))
     if 'LiberationSerif' in s['font']:plots.append(s['size'])
 evidence=json.loads((ROOT/'results/shared-20261014/audit.json').read_text())
 local=json.loads((ROOT/'results/shared-20261014/validated-v2/hybrid/measurements.json').read_text())
 counter_claims=[]
 for mode,procs in [('cache',4),('cache',8),('tier',4),('tier',8)]:
  row=next(r for r in local if r['placement']==mode and r['processes']==procs and r['read_percent']==95 and r['hot_percent']==90 and r['dram_percent']==50)
  count=row['cache_hits'] if mode=='cache' else row['tier_operations']
  counter_claims.append(f'{100*count/(row["reads"]+row["writes"]):.2f}' in source)
 checks=dict(counter_claims_match=all(counter_claims),four_pages=len(doc)==4,letter_pages=all(abs(p.rect.width-612)<.1 and abs(p.rect.height-792)<.1 for p in doc),
  embedded_fonts=bool(fonts) and all(r.split()[-5]=='yes' for r in fonts),no_type3=not any('Type 3' in r for r in fonts),
  no_overfull_or_errors=not re.search(r'Overfull|! LaTeX Error|Fatal error|undefined',log),no_text_outside_page_margins=not outside,
  plot_labels_at_least_8_tex_pt=bool(plots) and min(plots)>=7.95,
  hardware_pending_visible='hardware performance pending' in text and 'hardware target is unverified' in text,
  source_evidence_passed=evidence['passed'] and not evidence['hardware_measured'],
  reported_storage_matches=evidence['storage'][1]['heap_bytes_saved']==3145776 and '3,145,776' in source,
  all_local_configurations_accounted=evidence['hybrid_cases']==144 and '144' in source,
  negative_results_visible='188 versus 150' in source and '29 versus 21' in source,
  local_budget_caveat_visible='physically DRAM-backed' in source and 'Baseline runtime/OS RSS' in source)
 report=dict(passed=all(checks.values()),checks=checks,outside=outside,pdf_sha256=sha(P/'build/shared-note.pdf'),
   source_sha256={'shared-note.tex':sha(P/'shared-note.tex'),'results/shared-20261014/audit.json':sha(ROOT/'results/shared-20261014/audit.json')},
   minimum_placed_plot_font_pt=min(plots),submission_ready=False,scope='Companion artifact; not additional pages exempt from a submission body limit. Mechanical/evidence-link review, not external peer review.')
 (P/'shared-note-audit.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));return int(not report['passed'])
if __name__=='__main__':raise SystemExit(main())
