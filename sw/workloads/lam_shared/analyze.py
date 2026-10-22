#!/usr/bin/env python3
"""Audit raw workload measurements, paired ratios and standalone vector figures."""
import argparse,csv,gzip,hashlib,json,re,statistics as st
from collections import defaultdict
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from capcxl_kernel_log import kernel_log_delta
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();root=a.evidence.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
def read(n):return json.loads((root/n).read_text())
sha=lambda b:hashlib.sha256(b).hexdigest()
status=read('result.json');identity=read('identity.json');plan=read('plan.json');rows=read('results.json')
assert status['passed'] and not status['smoke'] and status['jobs']==len(rows)==len(plan)
assert identity['kernel']=='6.18.0-rc5-capcxl-lam-20261017' and identity['boot_id']==status['boot_id']
assert identity['ceu']==status['ceu'] and status['ceu']['state']=='ready' and status['ceu']['sat_live']==1
assert read('aer-before.json')==read('aer-after.json')
assert status['modes']==['dram-off','dram-on','cxl-off','cxl-on']
logs={}
def log(digest):
 if digest not in logs:
  data=gzip.decompress((root/'kernel-logs'/(digest+'.txt.gz')).read_bytes());assert sha(data)==digest;logs[digest]=data.decode()
 return logs[digest]
groups=defaultdict(dict);raw=[];previous=identity['initial_dmesg_sha256'];seen_pids=set()
for i,(row,job) in enumerate(zip(rows,plan)):
 assert row['index']==i and row['job']==job and row['aer_unchanged'] and row['window_refcnt_after']==0
 entries=[json.loads(x.removeprefix('LAM_WORKLOAD_RESULT ')) for x in (root/(row['label']+'.log')).read_text().splitlines() if x.startswith('LAM_WORKLOAD_RESULT ')]
 assert entries==[row['result']];r=entries[0];backend,tag=job['mode'].split('-')
 assert r['passed'] and r['family']==job['family'] and r['backend']==backend and r['lam_enabled']==(tag=='on')
 assert r['owner_pid']!=r['recipient_pid'] and r['different_va']
 assert r['owner_tagged']==r['recipient_tagged']==(tag=='on')
 assert r['pregrant_denied']==r['revoked_fault']==(backend=='cxl')
 assert r['key_transport']=='grant_import_control_path' and not r['per_load_tag_transport'] and not r['untrusted_os_enforcement']
 assert r['wall_ns']>=max(w['ns'] for w in r['workers'])>0
 assert r['operations']==sum(w['operations'] for w in r['workers']) and len(r['workers'])==2
 assert row['before_log_sha256']==previous
 delta=kernel_log_delta(log(previous),log(row['after_log_sha256']));assert delta==row['kernel_delta']
 assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I)
 previous=row['after_log_sha256'];key=(job['family'],job['label']);sample=(job['rep'],job['mode']);assert sample not in groups[key];groups[key][sample]=r
 raw.append(dict(family=job['family'],configuration=job['label'],rep=job['rep'],mode=job['mode'],wall_ns=r['wall_ns'],operations=r['operations'],ops_per_second=r['operations']*1e9/r['wall_ns'],create_ns=r['create_ns'],grant_ns=r['grant_ns'],import_ns=r['import_ns'],withdraw_ns=r['withdraw_ns'],arena_bytes=r['arena_bytes'],used_bytes=r['used_bytes'],control_bytes=r['control_bytes']))
 seen_pids.update([r['owner_pid'],r['recipient_pid']])
assert len(groups)==status['configurations']==40 and len(rows)==800 and status['repetitions']==5
summary=[];pairs=[]
for (family,label),g in sorted(groups.items()):
 assert set(g)=={(rep,mode) for rep in range(5) for mode in status['modes']}
 first=next(iter(g.values()));assert all(r['config']==first['config'] and r['operations']==first['operations'] and r['arena_bytes']==first['arena_bytes'] and r['used_bytes']==first['used_bytes'] for r in g.values())
 ratios={name:[] for name in ['lam_cxl_pct','lam_dram_pct','cxl_dram_lam_ratio']}
 for rep in range(5):
  x={m:g[rep,m]['wall_ns'] for m in status['modes']}
  sample=dict(family=family,configuration=label,rep=rep,lam_cxl_pct=100*(x['cxl-on']/x['cxl-off']-1),lam_dram_pct=100*(x['dram-on']/x['dram-off']-1),cxl_dram_lam_ratio=x['cxl-on']/x['dram-on'])
  pairs.append(sample)
  for k in ratios:ratios[k].append(sample[k])
 row=dict(family=family,configuration=label,config=first['config'],arena_bytes=first['arena_bytes'],used_bytes=first['used_bytes'],control_bytes=first['control_bytes'],samples=5)
 for k,values in ratios.items():row[k]=dict(median=st.median(values),min=min(values),max=max(values),samples=values)
 row['modes']={m:dict(wall_ms_median=st.median(g[i,m]['wall_ns']/1e6 for i in range(5)),ops_per_second_median=st.median(g[i,m]['operations']*1e9/g[i,m]['wall_ns'] for i in range(5)),create_us_median=st.median(g[i,m]['create_ns']/1e3 for i in range(5)),grant_us_median=st.median(g[i,m]['grant_ns']/1e3 for i in range(5)),import_us_median=st.median(g[i,m]['import_ns']/1e3 for i in range(5)),withdraw_us_median=st.median(g[i,m]['withdraw_ns']/1e3 for i in range(5))) for m in status['modes']}
 summary.append(row)
def csvwrite(name,data):
 with (out/name).open('w') as f:w=csv.DictWriter(f,fieldnames=list(data[0]));w.writeheader();w.writerows(data)
csvwrite('measurements.csv',raw);csvwrite('paired-ratios.csv',pairs)
families={}
for family in sorted({r['family'] for r in summary}):
 entries=[r for r in summary if r['family']==family]
 families[family]=dict(configurations=len(entries),jobs=20*len(entries),lam_cxl_median_range_pct=[min(r['lam_cxl_pct']['median'] for r in entries),max(r['lam_cxl_pct']['median'] for r in entries)],cxl_dram_lam_median_range=[min(r['cxl_dram_lam_ratio']['median'] for r in entries),max(r['cxl_dram_lam_ratio']['median'] for r in entries)])
report=dict(passed=True,jobs=len(rows),configurations=len(summary),repetitions=5,boot_id=identity['boot_id'],families=families,configurations_detail=summary,interval='Observed min/max of five paired ratios, not a confidence interval.',timing='Two-process timed-span makespan. Setup, grant/import/withdraw and final validation excluded. Fresh recipient mappings may incur initial page faults. PGAS/Memcached/Tigon inline checks and arVM logging remain timed.',scope='CXL UC PID windows versus cached DRAM; arena-level grants, harness synchronization in DRAM. Application metadata placement is family-specific. LAM local handles; no per-load key transport, hardware-CEU ablation, full distributed Tigon, memcached network service or arVM LLM inference.',source_evidence_sha256={n:sha((root/n).read_bytes()) for n in ['result.json','results.json','plan.json','identity.json','source-sha256.json','binary-sha256.json']})
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
lines=['Native LAM/CXL two-process workload measurements','================================================',f'800 accepted jobs; 40 configurations; four modes; five paired repetitions.','',report['timing'],report['scope'],'','Family                 Configs   CXL LAM overhead: range of config medians   CXL-LAM/DRAM-LAM slowdown']
for f,v in families.items():lines.append(f'{f:22s} {v["configurations"]:7d}   {v["lam_cxl_median_range_pct"][0]:+.2f}% .. {v["lam_cxl_median_range_pct"][1]:+.2f}%                 {v["cxl_dram_lam_median_range"][0]:.2f}x .. {v["cxl_dram_lam_median_range"][1]:.2f}x')
lines+=['','Ranges above span configuration medians; they are not confidence bounds.','See paired-ratios.csv for every pair and measurements.csv for every run.','Shared host and unfixed CPU frequency limit small-overhead conclusions.','A negative measured overhead does not establish a LAM speedup.']
(out/'summary.txt').write_text('\n'.join(lines)+'\n')
# Standalone research artifacts retain all configurations and all samples.
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from matplotlib import font_manager
from matplotlib.ticker import FuncFormatter,NullFormatter,LogLocator,LogFormatterSciNotation
for path in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):font_manager.fontManager.addfont(str(path))
assert any(f.name=='Liberation Serif' for f in font_manager.fontManager.ttflist)
plt.rcParams.update({'font.family':'Liberation Serif','font.size':9,'pdf.fonttype':42,'svg.fonttype':'none','svg.hashsalt':'capcxl-lam-20261022','axes.spines.top':False,'axes.spines.right':False})
order=['libpgas','gapbs','memcached-pgas','arvm','tigon'];titles={'libpgas':'libpgas GET/PUT','gapbs':'Splash GAPBS','memcached-pgas':'Memcached PGAS GET/INCR','arvm':'Damer Store/DSec','tigon':'Tigon shared index + TwoPL'}
blue='#34699a';gold='#b47727';charcoal='#333333'
def plot_entries(family):
 entries=[r for r in summary if r['family']==family]
 def key(r):
  c=r['config']
  if family=='libpgas':return c['object_bytes'],c['operation']
  if family=='gapbs':return c['algorithm'],c['nodes']
  if family=='arvm':return c['kind'],c['capacity']
  return c['keys'],-c['read_pct']
 return sorted(entries,key=key)
def plot_label(r):
 c=r['config'];f=r['family']
 size=lambda n: f'{n//1024} KiB' if n>=1024 else f'{n} B'
 if f=='libpgas':return c['operation'].upper()+' / '+size(c['object_bytes'])
 if f=='gapbs':return c['algorithm'].upper()+f' / {c["nodes"]//1024}K vertices'
 if f=='arvm':return c['kind']+' / '+size(c['capacity'])
 return f'{c["keys"]} keys / {c["read_pct"]}% '+('GET' if f=='memcached-pgas' else 'read')
fig,axes=plt.subplots(5,2,figsize=(7.2,10.3),gridspec_kw={'height_ratios':[6,10,8,8,8]})
for row,family in enumerate(order):
 entries=plot_entries(family)
 for col,metric in enumerate(['lam_cxl_pct','cxl_dram_lam_ratio']):
  ax=axes[row,col]
  for i,r in enumerate(entries):
   v=r[metric];color=blue if col==0 else gold
   ax.plot([v['min'],v['max']],[i,i],color=color,lw=.8)
   ax.scatter(v['samples'],[i-.11,-.055+i,i,.055+i,.11+i],s=7,color=color,alpha=.55)
   ax.scatter([v['median']],[i],s=18,facecolors='white',edgecolors=charcoal,zorder=3)
  ax.set_yticks(range(len(entries)),[plot_label(r) for r in entries] if col==0 else ['']*len(entries));ax.invert_yaxis();ax.tick_params(labelsize=7.7)
  ax.grid(axis='x',color='#dddddd',lw=.4);ax.set_axisbelow(True)
  if col==0:ax.axvline(0,color=charcoal,lw=.6,ls='--');ax.set_title(titles[family],loc='left',fontsize=10)
  else:
   ax.set_xscale('log');ax.axvline(1,color=charcoal,lw=.6,ls='--')
   lo,hi=ax.get_xlim()
   ticks=[1,2,4,6,8] if hi<10 else [1,2,5,10,20,50] if hi<100 else [1,10,100,1000,10000]
   ax.set_xticks([v for v in ticks if lo<=v<=hi])
   ax.xaxis.set_major_formatter(FuncFormatter(lambda value,_:f'{value:g}'))
   ax.xaxis.set_minor_formatter(NullFormatter())
axes[-1,0].set_xlabel('CXL LAM on/off overhead (%)');axes[-1,1].set_xlabel('CXL-LAM / DRAM-LAM time (log scale)')
fig.suptitle('LAM and memory-tier comparisons: two real processes',fontsize=12,y=.993)
fig.text(.02,.015,'Open marks: paired median; dots/ranges: all five pairs and observed min–max. Independent x scales.\nUC CXL versus cached DRAM; arena grants; DRAM control. Error bars are not confidence intervals.',fontsize=8)
fig.tight_layout(rect=(0,.05,1,.98),h_pad=1.1,w_pad=1.0)
for suffix in ['pdf','svg','png']:
 metadata={'CreationDate':None,'ModDate':None} if suffix=='pdf' else {'Date':None} if suffix=='svg' else {'Software':'CapCXL LAM workload report'}
 fig.savefig(out/('comparisons.'+suffix),dpi=160,metadata=metadata)
plt.close(fig)
with PdfPages(out/'absolute-throughput.pdf',metadata={'CreationDate':None,'ModDate':None}) as pdf:
 for family in order:
  entries=plot_entries(family);fig,ax=plt.subplots(figsize=(7.2,4.5))
  colors={'dram-off':'#777777','dram-on':'#222222','cxl-off':gold,'cxl-on':blue};markers=['o','s','^','D']
  for j,mode in enumerate(status['modes']):
   for i,r in enumerate(entries):
    v=[x['ops_per_second'] for x in raw if x['family']==family and x['configuration']==r['configuration'] and x['mode']==mode]
    x=i+(j-1.5)*.16;ax.plot([x,x],[min(v),max(v)],color=colors[mode],lw=.8);ax.scatter(x,st.median(v),color=colors[mode],marker=markers[j],s=20,label=mode if i==0 else None)
  ax.set_yscale('log');ax.set_xticks(range(len(entries)),[plot_label(r) for r in entries],rotation=45,ha='right')
  lo,hi=ax.get_ylim()
  if hi/lo<100:
   ax.yaxis.set_major_locator(LogLocator(base=10,subs=(1,2,5),numticks=12))
   ax.yaxis.set_major_formatter(LogFormatterSciNotation(base=10,minor_thresholds=(100,100)))
  ax.set_ylabel('Combined operations/s (log scale)' if family!='gapbs' else 'Combined graph runs/s (log scale)');ax.set_title(titles[family]);ax.legend(ncol=4,fontsize=8);ax.grid(axis='y',color='#dddddd',lw=.4)
  fig.text(.02,.015,'Points: median; bars: observed min–max of five runs. UC CXL versus cached DRAM.',fontsize=8)
  fig.tight_layout(rect=(0,.05,1,1));pdf.savefig(fig);plt.close(fig)
(out/'audit.json').write_text(json.dumps(dict(passed=True,jobs=800,configurations=40,repetitions=5,kernel_log_snapshots=len(logs),all_raw_rows_reconciled=True,all_pairs_complete=True,per_job_grant_revoke_checked=True,aer_unchanged=True,scope=report['scope']),indent=2)+'\n')
print('\n'.join(lines))
