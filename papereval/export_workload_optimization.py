#!/usr/bin/env python3
"""Export all new optimization configurations, with descriptive five-pair ranges."""
import hashlib,json,shutil
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.ticker import FixedLocator,FuncFormatter,NullLocator
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'papereval/workload-optimization';PAPER=ROOT/'paper/challenges-20261013'
FAMILIES=[('libpgas','libpgas'),('memcached-pgas','Memcached'),('tigon','Tigon'),('arvm','arVM')]
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 report=json.loads((OUT/'report.json').read_text());assert report['passed'] and report['jobs']==840
 plt.rcdefaults();plt.rcParams.update({'font.family':'DejaVu Sans','font.size':8.5,'axes.labelsize':8.5,'axes.titlesize':9,'xtick.labelsize':8.5,'ytick.labelsize':8.5,'legend.fontsize':8.5,'pdf.fonttype':42,'svg.fonttype':'none','svg.hashsalt':'capcxl-workload-optimization-20261024','axes.spines.top':False,'axes.spines.right':False,'axes.linewidth':.65})
 rows=report['comparisons'];evidence=[]
 for mode in ['cxl-on','dram-on']:
  fig,axes=plt.subplots(1,4,figsize=(7.25,3.25));fig.subplots_adjust(left=.09,right=.985,top=.77,bottom=.23,wspace=.65)
  values=[v for r in rows if r['mode']==mode for v in r['speedup']['samples']]
  lower=min(.45,min(values)*.92);upper=max(2.2,max(values)*1.08)
  ticks=[v for v in [.125,.25,.5,1,2,4,8,16,32] if lower<=v<=upper]
  for ax,(family,title) in zip(axes,FAMILIES):
   selected=[r for r in rows if r['family']==family and r['mode']==mode];labels=list(dict.fromkeys(r['configuration'] for r in selected))
   for i,label in enumerate(labels):
    for v,color,marker,offset in [('copy64','#326A9D','^',-.13),('locality','#AD701C','o',.13)]:
     found=[r for r in selected if r['configuration']==label and r['variant']==v]
     if not found:continue
     assert len(found)==1;row=found[0];s=row['speedup'];median=s['median']
     ax.errorbar(median,i+offset,xerr=[[median-s['minimum']],[s['maximum']-median]],fmt=marker,color=color,mfc='white' if v=='copy64' else color,ms=4,lw=.8,capsize=1.7,zorder=3)
     evidence.append(row)
   def label_text(label):
    if family=='libpgas':return label.replace('4096','4K').replace('512','512').upper()
    if family=='arvm':return label.replace('65536','64K').replace('4096','4K').replace('append','A/').replace('search','S/').replace('mixed','M/').replace('read','R/')
    return label.replace('k','').replace('-r','/')
   ax.set_yticks(range(len(labels)),[label_text(l) for l in labels]);ax.set_ylim(7.5,-.6);ax.tick_params(axis='y',length=0,pad=3)
   ax.set_xscale('log');ax.set_xlim(lower,upper);ax.xaxis.set_major_locator(FixedLocator(ticks));ax.xaxis.set_major_formatter(FuncFormatter(lambda x,p:f'{x:g}'));ax.xaxis.set_minor_locator(NullLocator())
   ax.axvline(1,color='#333333',lw=.7,ls='--');ax.grid(axis='x',color='.9',lw=.5);ax.set_title(title,pad=7)
  handles=[Line2D([0],[0],marker='^',mfc='white',color='#326A9D',lw=.8,label='64-bit copy'),Line2D([0],[0],marker='o',color='#AD701C',lw=.8,label='Family-specific locality')]
  fig.legend(handles=handles,loc='upper center',bbox_to_anchor=(.53,.985),ncol=2,frameon=False)
  fig.text(.52,.13,'Speedup over matched baseline (×, log scale; higher is faster)',ha='center')
  fig.text(.52,.065,'LAM on; '+('UC CXL' if mode=='cxl-on' else 'cached DRAM')+'; medians and five-pair min–max, not confidence intervals.',ha='center',fontsize=8)
  name='workload-'+mode.split('-')[0]
  for ext in ['pdf','svg','png']:
   meta={'CreationDate':None,'ModDate':None} if ext=='pdf' else {'Date':None} if ext=='svg' else None
   fig.savefig(OUT/(name+'.'+ext),metadata=meta,dpi=180)
   if ext in ['pdf','svg']:shutil.copyfile(OUT/(name+'.'+ext),ROOT/'papereval/figures'/(name+'-optimization.'+ext))
  plt.close(fig)
 # Compact main-paper view retains every configuration median. Fully
 # labeled five-pair ranges stay in the companion figures above.
 fig,ax=plt.subplots(figsize=(3.5,2.35));fig.subplots_adjust(left=.30,right=.97,top=.81,bottom=.25)
 selected=[r for r in rows if r['mode']=='cxl-on']
 values=[r['speedup']['median'] for r in selected]
 for i,(family,title) in enumerate(FAMILIES):
  labels=list(dict.fromkeys(r['configuration'] for r in selected if r['family']==family))
  for j,label in enumerate(labels):
   center=i+(j/(len(labels)-1)-.5)*.52
   for variant,color,marker,offset in [('copy64','#326A9D','^',-.03),('locality','#AD701C','o',.03)]:
    found=[r for r in selected if r['family']==family and r['configuration']==label and r['variant']==variant]
    if found:ax.scatter(found[0]['speedup']['median'],center+offset,color=color,marker=marker,s=15,linewidths=.55,facecolors='none' if variant=='copy64' else color,zorder=3)
 ax.set_yticks(range(4),[title+(' (6)' if family=='libpgas' else ' (8)') for family,title in FAMILIES]);ax.set_ylim(3.55,-.55);ax.tick_params(axis='y',length=0)
 ax.set_xscale('log');ax.set_xlim(min(values)*.9,max(values)*1.12);ticks=[.5,1,2,4,8]
 ax.xaxis.set_major_locator(FixedLocator(ticks));ax.xaxis.set_major_formatter(FuncFormatter(lambda x,p:f'{x:g}'));ax.xaxis.set_minor_locator(NullLocator());ax.axvline(1,color='#333333',ls='--',lw=.7);ax.grid(axis='x',color='.9',lw=.5)
 ax.set_xlabel('Paired-median speedup (×, log scale)')
 fig.legend(handles=handles,labels=['64-bit copy','Locality'],loc='upper center',bbox_to_anchor=(.54,.99),ncol=2,frameon=False,columnspacing=.8,handletextpad=.4)
 for ext in ['pdf','svg','png']:
  meta={'CreationDate':None,'ModDate':None} if ext=='pdf' else {'Date':None} if ext=='svg' else None
  fig.savefig(OUT/('workload-overview.'+ext),metadata=meta,dpi=180)
  if ext in ['pdf','svg']:shutil.copyfile(OUT/('workload-overview.'+ext),ROOT/'papereval/figures'/('workload-optimization-overview.'+ext))
 plt.close(fig)
 shutil.copyfile(OUT/'workload-overview.pdf',PAPER/'figures/eval-workload-optimization.pdf')
 commands=['% Generated by papereval/export_workload_optimization.py; five-pair medians.']
 for family,prefix in [('libpgas','Pgas'),('memcached-pgas','Mc'),('tigon','Tigon'),('arvm','Arvm')]:
  for variant,suffix in [('copy64','Copy'),('locality','Local')]:
   if variant not in report['cxl_speedup_ranges'][family]:continue
   values=report['cxl_speedup_ranges'][family][variant]
   for field,s in [('minimum','Min'),('maximum','Max')]:
    precision=3 if family=='memcached-pgas' else 2
    commands.append(f'\\newcommand{{\\Work{prefix}{suffix}{s}}}{{{values[field]:.{precision}f}}}')
 for prefix,predicate in [
  ('LargeCopy',lambda r:r['family']=='libpgas' and r['config']['object_bytes']==4096 and r['variant']=='copy64'),
  ('SmallCopy',lambda r:r['family']=='libpgas' and r['config']['object_bytes']<4096 and r['variant']=='copy64'),
  ('Append',lambda r:r['family']=='arvm' and r['config']['kind']=='append' and r['variant']=='locality'),
  ('Search',lambda r:r['family']=='arvm' and r['config']['kind']=='search' and r['variant']=='locality')]:
  values=[r['speedup']['median'] for r in rows if r['mode']=='cxl-on' and predicate(r)]
  for value,s in [(min(values),'Min'),(max(values),'Max')]:commands.append(f'\\newcommand{{\\Work{prefix}{s}}}{{{value:.2f}}}')
 gap=json.loads((ROOT/'papereval/allocator-gapbs/report.json').read_text());assert gap['passed']
 for metric,prefix in [('compact_speedup','Record'),('cache_speedup','Graph')]:
  vs=[r[metric]['median'] for r in gap['configurations'] if r['mode']=='cxl-on']
  for value,s in [(min(vs),'Min'),(max(vs),'Max')]:commands.append(f'\\newcommand{{\\Work{prefix}{s}}}{{{value:.3f}}}')
 (PAPER/'workload-results.tex').write_text('\n'.join(commands)+'\n')
 (OUT/'figure-data.json').write_text(json.dumps(dict(points=evidence,report_sha256=sha(OUT/'report.json'),exporter_sha256=sha(Path(__file__)),source_gapbs_report_sha256=sha(ROOT/'papereval/allocator-gapbs/report.json'),figure_sha256={p.name:sha(p) for p in OUT.glob('workload-*.*') if p.suffix in ['.pdf','.svg','.png']}),indent=2)+'\n')
 (PAPER/'workload-evidence.json').write_text(json.dumps(dict(passed=True,jobs=840,native_cxl_jobs=420,configurations=30,repetitions=5,source_report='papereval/workload-optimization/report.json',source_report_sha256=sha(OUT/'report.json'),parent_gapbs_report_sha256=sha(ROOT/'papereval/allocator-gapbs/report.json'),evidence_sha256=report['evidence_sha256'],exporter_sha256=sha(Path(__file__)),figure_sha256=sha(PAPER/'figures/eval-workload-optimization.pdf'),macros_sha256=sha(PAPER/'workload-results.tex'),scope=report['scope'],statistics=report['statistics']),indent=2)+'\n')
 print('Exported all 30 configurations and their DRAM controls; 54 comparisons per backend.')
if __name__=='__main__':main()
