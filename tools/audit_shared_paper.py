#!/usr/bin/env python3
"""Mechanical and evidence-link audit for the source/hardware companion note."""
import hashlib,json,re,subprocess
from pathlib import Path
import pymupdf
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'paper/challenges-20261013'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 doc=pymupdf.open(P/'build/shared-note.pdf')
 # Join only line-end discretionary hyphens, preserving semantic hyphens.
 text=' '.join(re.sub(r'(?<=\w)-\s*\n\s*(?=\w)','','\n'.join(p.get_text() for p in doc)).split())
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
 hardware=json.loads((ROOT/'results/hardware-20261015/workload-audit.json').read_text())
 capacity=json.loads((ROOT/'results/capacity-20261015/hardware/audit.json').read_text())
 dynamic=json.loads((ROOT/'papereval/dynamic-audit.json').read_text())
 dynamic_table=(ROOT/'papereval/data/dynamic-full-payload.tex').read_text()
 capacity_source=(P/'capacity-note.tex').read_text()
 capacity_rows=json.loads((ROOT/'results/capacity-20261015/hardware/capacity-workloads/result.json').read_text())['cases']
 capacity_table=(ROOT/'papereval/data/capacity-table.tex').read_text()
 macros=(P/'shared-hardware-results.tex').read_text()
 local=json.loads((ROOT/'results/shared-20261014/validated-v2/hybrid/measurements.json').read_text())
 counter_claims=[]
 for mode,procs in [('cache',4),('cache',8),('tier',4),('tier',8)]:
  row=next(r for r in local if r['placement']==mode and r['processes']==procs and r['read_percent']==95 and r['hot_percent']==90 and r['dram_percent']==50)
  count=row['cache_hits'] if mode=='cache' else row['tier_operations']
  counter_claims.append(f'{100*count/(row["reads"]+row["writes"]):.2f}' in source)
 numeric=[]
 for hot,name in [(0,'Uniform'),(90,'Skew')]:
  for placement,policy in [('tier','Tier'),('cache','Private')]:
   rows=[r for r in hardware['hybrid']['summary'] if r['hot_percent']==hot and r['placement']==placement and r['dram_percent']==50]
   prefix='Shared'+policy+name
   values={'Min':f'{min(r["median"] for r in rows):.2f}','Max':f'{max(r["median"] for r in rows):.2f}',
    'MedianPass':str(sum(r['median_below_1_2'] for r in rows)),'AllPass':str(sum(r['every_observation_below_1_2'] for r in rows))}
   numeric.extend('\\newcommand{\\'+prefix+k+'}{'+v+'}' in macros for k,v in values.items())
 checks=dict(counter_claims_match=all(counter_claims),hardware_macros_match=all(numeric),
  no_blank_pages=all(len(p.get_text().split())>40 for p in doc),letter_pages=all(abs(p.rect.width-612)<.1 and abs(p.rect.height-792)<.1 for p in doc),
  embedded_fonts=bool(fonts) and all(r.split()[-5]=='yes' for r in fonts),no_type3=not any('Type 3' in r for r in fonts),
  no_overfull_or_errors=not re.search(r'Overfull|! LaTeX Error|Fatal error|undefined',log),no_text_outside_page_margins=not outside,
  plot_labels_at_least_8_tex_pt=bool(plots) and min(plots)>=7.95,
  hardware_cohort_visible='112 jobs' in text and '756 jobs' in text and 'native CXL' in text,
  batching_not_deployed_visible='has not been integrated into the deployed image' in text,
  hardware_evidence_passed=hardware['passed'] and hardware['hardware_measured'],
  source_evidence_passed=evidence['passed'] and not evidence['hardware_measured'],
  reported_storage_matches=evidence['storage'][1]['heap_bytes_saved']==3145776 and '3,145,776' in source,
  all_local_configurations_accounted=evidence['hybrid_cases']==144 and '144' in source,
  negative_results_visible='188 versus 150' in source and '29 versus 21' in source,
  local_budget_caveat_visible='physically DRAM-backed' in ' '.join(source.split()) and 'Baseline runtime/OS RSS' in source,
  capacity_hardware_passed=capacity['passed'] and capacity['physical_capacity_bytes']==2**35,
  capacity_values_match=all(f"{r['objects']:,}" in capacity_table and f"{r['logical_payload_bytes']/2**30:.3f}" in capacity_table and f"{100*r['capacity_overhead_fraction']:.3f}" in capacity_table for r in capacity_rows[2:]),
  capacity_scope_visible='not a repeated slowdown study' in text and 'external CEU storage is not implemented' in text,
  policy_coverage_limit_visible='32-byte record' in text and '96' in capacity_source and '192' in capacity_source,
  dynamic_evidence_audited=dynamic['evidence_audit_passed'] and not dynamic['baseline_benchmark_passed'] and dynamic['dram_control_passed'],
  dynamic_scope_visible='hardware acceptance remain pending' in text and 'failed randomized pointer-ring readback' in text and 'not a process identity' in text,
  dynamic_values_match=all(f"{r['median']:.3f}" in dynamic_table for r in dynamic['old_image_partial_phases'].values()) and
      f"{dynamic['dram']['cold_dependent_loads_with_bounds_check']['median_across_runs']:.1f}" in dynamic_table)
 report=dict(passed=all(checks.values()),checks=checks,outside=outside,pdf_pages=len(doc),pdf_sha256=sha(P/'build/shared-note.pdf'),
   source_sha256={name:sha(P/name) for name in ('shared-note.tex','shared-hardware-results.tex','capacity-note.tex','dynamic-note.tex')},
   evidence_sha256={name:sha(ROOT/name) for name in ('results/shared-20261014/audit.json','results/hardware-20261015/workload-audit.json','results/capacity-20261015/hardware/audit.json','results/capacity-20261015/object-metadata-model.json','papereval/data/capacity-table.tex','papereval/dynamic-audit.json','papereval/data/dynamic-full-payload.tex')},
   minimum_placed_plot_font_pt=min(plots),submission_ready=False,scope='Companion artifact; not additional pages exempt from a submission body limit. Mechanical/evidence-link review, not external peer review.')
 (P/'shared-note-audit.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));return int(not report['passed'])
if __name__=='__main__':raise SystemExit(main())
