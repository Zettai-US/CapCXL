#!/usr/bin/env python3
"""Export only audited local storage/trace counts and deterministic RTL cycles."""
import csv,hashlib,json,shutil
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'papereval';DATA=ROOT/'results/shared-20261014'
for f in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):font_manager.fontManager.addfont(str(f))
plt.rcParams.update({'font.family':'serif','font.serif':['Liberation Serif'],'font.size':8.25,'axes.labelsize':8.25,'axes.titlesize':8.25,'xtick.labelsize':8.25,'ytick.labelsize':8.25,'legend.fontsize':8.25,'pdf.fonttype':42,'svg.fonttype':'none','svg.hashsalt':'capcxl-shared-20261014','axes.spines.top':False,'axes.spines.right':False,'axes.linewidth':.6,'lines.linewidth':1,'lines.markersize':4,'axes.axisbelow':True})
BLUE,GOLD,GRAY='#326A9D','#AD701C','#777777'
# The standalone and aggregate exporters must not inherit different text colors.
plt.rcParams.update({k:'black' for k in ('text.color','axes.labelcolor','xtick.color','ytick.color')})
def read(p):return json.loads(p.read_text())
def table(name,rows):
 with (OUT/'data'/name).open('w') as f:
  keys=list(dict.fromkeys(k for r in rows for k in r));w=csv.DictWriter(f,keys,lineterminator='\n');w.writeheader()
  for r in rows:w.writerow({k:json.dumps(v,sort_keys=True) if isinstance(v,(dict,list)) else v for k,v in r.items()})
def save(fig,name):
 for suffix in ['pdf','svg']:
  metadata={'Creator':'CapCXL audited local/simulation export'}
  metadata.update({'CreationDate':None,'ModDate':None} if suffix=='pdf' else {'Date':None})
  fig.savefig(OUT/'figures'/(name+'.'+suffix),metadata=metadata)
 plt.close(fig)
def main():
 audit=read(DATA/'audit.json');assert audit['passed'] and not audit['hardware_measured']
 for path,digest in audit['source_sha256'].items():assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest()==digest,path
 tigon=read(DATA/'validated-v2/tigon/measurements.json');hybrid=read(DATA/'validated-v2/hybrid/measurements.json');rtl=[r for r in audit['rtl'] if r['simulator']=='verilator']
 table('shared-tigon.csv',[dict({k:v for k,v in r.items() if k not in ['storage','stats']},**r['storage'],permission_cache_bytes_per_thread=r['stats']['permission_cache_bytes_per_thread']) for r in tigon])
 table('shared-hybrid.csv',hybrid);table('shared-rtl.csv',rtl)
 rows=[next(r for r in tigon if r['keys']==65536 and r['compact_directory']==c and r['fused']==f) for c,f in [(0,0),(0,1),(1,0),(1,1)]]
 directory=[r['storage']['reserved_header_directory_bytes']/2**20 for r in rows]
 overhead=[(r['storage']['heap_used_bytes']-r['storage']['requested_live_bytes']+8*r['storage']['pairs'])/2**20 for r in rows]
 fig,ax=plt.subplots(figsize=(3.5,2.65));fig.subplots_adjust(left=.15,right=.98,bottom=.24,top=.76)
 x=np.arange(4);ax.bar(x,directory,.62,color=GRAY,label='Reserved directory + header')
 ax.bar(x,overhead,.62,bottom=directory,color=BLUE,hatch='//',edgecolor='white',linewidth=.3,label='Block headers, padding, pair state')
 ax.set_xticks(x,['Separate\n1M slots','Paired\n1M slots','Separate\n135,168','Paired\n69,632']);ax.set_ylim(0,123);ax.set_ylabel('Allocator metadata (MiB)');ax.grid(axis='y',alpha=.2)
 for i,(a,b) in enumerate(zip(directory,overhead)):ax.text(i,a+b+2,f'{a+b:.2f}',ha='center')
 fig.suptitle('Tigon metadata: 65,536 keys, local DRAM',y=.99,fontsize=9)
 fig.legend(loc='upper center',bbox_to_anchor=(.5,.93),frameon=False)
 fig.text(.15,.015,'Excludes unchanged application metadata and host map.',fontsize=8.25);save(fig,'shared-metadata')
 profiles=['adjacent','nonadjacent','grant_boundary_fallback'];labels=['Adjacent\n64 requests','Nonadjacent\n16 requests','Grant boundary\n2 requests'];count=[64,16,2]
 fig,axes=plt.subplots(1,2,figsize=(7.25,2.55));fig.subplots_adjust(left=.075,right=.99,bottom=.26,top=.72,wspace=.27)
 for ax,field,title in zip(axes,['queries','cycles'],['(a) Authorization queries','(b) Completion cycles per request']):
  for j,(d,color,hatch) in enumerate([(1,GRAY,''),(2,GOLD,'//'),(4,BLUE,'xx')]):
   vals=[next(r[field] for r in rtl if r['name']==n and r['depth']==d)/(count[i] if field=='cycles' else 1) for i,n in enumerate(profiles)]
   ax.bar(np.arange(3)+(j-1)*.23,vals,.22,color=color,hatch=hatch,edgecolor='white',linewidth=.3,label=f'Depth {d}')
  ax.set_xticks(np.arange(3),labels);ax.set_title(title);ax.set_ylim(bottom=0);ax.grid(axis='y',alpha=.2)
 axes[0].set_ylabel('Queries');axes[1].set_ylabel('Cycles / request');fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',bbox_to_anchor=(.5,.94),ncol=3,frameon=False)
 fig.suptitle('Authorization batching: matched Verilator / VCS simulation',y=.995,fontsize=9)
 fig.text(.075,.025,'Includes collection, checker latency and replay stalls; no memory backend or CXL packet merging.',fontsize=8.25);save(fig,'shared-authorization')
 fig,axes=plt.subplots(1,3,figsize=(7.25,2.75),sharey=True);fig.subplots_adjust(left=.08,right=.99,bottom=.22,top=.66,wspace=.2)
 for ax,readpct in zip(axes,[100,95,50]):
  for mode,color,mark in [('cache',BLUE,'o'),('tier',GOLD,'s')]:
   for hot,style in [(0,'--'),(90,'-')]:
    selected=[next(r for r in hybrid if r['placement']==mode and r['processes']==p and r['read_percent']==readpct and r['hot_percent']==hot and r['dram_percent']==50) for p in [1,2,4,8]]
    y=[100*(r['cache_hits'] if mode=='cache' else r['tier_operations'])/(r['reads']+r['writes']) for r in selected]
    ax.plot(range(4),y,marker=mark,color=color,ls=style,mfc='white' if hot==0 else color,label=('Private cache' if mode=='cache' else 'Shared hot tier')+(', uniform' if hot==0 else ', skewed'))
  ax.set_xticks(range(4),['1','2','4','8']);ax.set_xlabel('Processes');ax.set_title(f'{readpct}% reads');ax.set_ylim(0,100);ax.grid(axis='y',alpha=.2)
 axes[0].set_ylabel('Canonical payload avoided (%)')
 fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',bbox_to_anchor=(.53,.94),ncol=2,frameon=False,columnspacing=1.5)
 fig.suptitle('Local trace accounting at 50% aggregate data-structure budget',y=.995,fontsize=9)
 fig.text(.08,.025,'4K objects; 20K operations/process; skew: 90% to 1/16 of keys. No measured CXL slowdown.',fontsize=8.25);save(fig,'shared-placement')
 (OUT/'shared-audit.json').write_text(json.dumps(dict(passed=True,source_audit_sha256=hashlib.sha256((DATA/'audit.json').read_bytes()).hexdigest(),tables=['shared-tigon.csv','shared-hybrid.csv','shared-rtl.csv'],figures=['shared-metadata','shared-authorization','shared-placement'],hardware_performance_claim=False,uncertainty='Exact storage/cycle accounting and one local trace per configuration, not confidence intervals.'),indent=2)+'\n')
 print('SHARED_FIGURES_EXPORTED')
if __name__=='__main__':main()
