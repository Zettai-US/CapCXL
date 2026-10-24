#!/usr/bin/env python3
"""Plot every matched GAPBS configuration; five paired samples, no CI claim."""
import csv
import hashlib
import json
import shutil
import statistics as st
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'papereval/allocator-gapbs'

def main():
    report=json.loads((OUT/'report.json').read_text());assert report['passed'] and report['jobs']==800
    rows=list(csv.DictReader((OUT/'paired.csv').open()));assert len(rows)==200
    algorithms=['bfs','pr','cc','sssp','tc'];variants=['compact32','snapshot32','index-cache32']
    colors=['#777777','#326A9D','#AD701C'];markers=['s','^','o']
    # The catalog exporter calls multiple figure modules in one interpreter.
    # Keep this companion identical when run alone or after those modules.
    plt.rcdefaults()
    plt.rcParams.update({'font.family':'DejaVu Sans','font.size':8.5,'pdf.fonttype':42,
        'axes.labelsize':8.5,'axes.titlesize':8.5,'xtick.labelsize':8.5,'ytick.labelsize':8.5,'legend.fontsize':8.5,
        'svg.fonttype':'none','svg.hashsalt':'capcxl-allocator-gapbs-20261024',
        'axes.spines.top':False,'axes.spines.right':False,'axes.linewidth':.65})
    evidence=[]
    for backend in ['cxl','dram']:
        fig,axes=plt.subplots(2,2,figsize=(7.25,5.0),sharey=True)
        fig.subplots_adjust(left=.10,right=.985,top=.85,bottom=.18,wspace=.15,hspace=.37)
        limits=[]
        for i,n in enumerate([4096,16384]):
            for j,lam in enumerate(['off','on']):
                ax=axes[i,j];mode=backend+'-'+lam
                for k,(variant,color,marker) in enumerate(zip(variants,colors,markers)):
                    for x,alg in enumerate(algorithms):
                        selected=[r for r in rows if int(r['nodes'])==n and r['algorithm']==alg and r['mode']==mode]
                        assert len(selected)==5 and {int(r['rep']) for r in selected}==set(range(5))
                        values=[float(r['baseline104_ms'])/float(r[variant+'_ms']) for r in selected]
                        median=st.median(values);center=x+(k-1)*.22;limits.extend(values)
                        ax.scatter(center+np.linspace(-.035,.035,5),values,color=color,s=7,alpha=.4,linewidths=0,zorder=2)
                        ax.errorbar(center,median,yerr=[[median-min(values)],[max(values)-median]],
                            fmt=marker,color=color,ms=4,capsize=2,lw=.8,zorder=3)
                        evidence.append(dict(backend=backend,lam=lam,nodes=n,algorithm=alg,variant=variant,
                            paired_speedups=values,median=median,minimum=min(values),maximum=max(values)))
                ax.axhline(1,color='#333333',lw=.7,ls='--',zorder=1)
                ax.set_xticks(range(5),[x.upper() for x in algorithms]);ax.set_xlim(-.5,4.5)
                ax.set_title(f'{n:,} vertices / LAM {lam}',pad=6)
                ax.grid(axis='y',color='.9',lw=.5)
        fig.text(.024,.515,'Speedup over 104 B baseline (×)',rotation=90,va='center',ha='center',fontsize=8.5)
        lower=min(.95,min(limits));upper=max(1.05,max(limits));pad=(upper-lower)*.08
        axes[0,0].set_ylim(lower-pad,upper+pad)
        handles=[Line2D([0],[0],marker=m,color=c,lw=0,label=l,ms=5) for m,c,l in zip(markers,colors,
            ['32 B record only','+ Single-read offsets','+ Private index cache'])]
        fig.legend(handles=handles,loc='upper center',bbox_to_anchor=(.55,.98),ncol=3,frameon=False,columnspacing=1.6)
        title='CXL UC' if backend=='cxl' else 'Cached DRAM control'
        fig.text(.5,.085,title+'; two processes, one thread each; immutable shared graph.',ha='center',fontsize=8)
        fig.text(.5,.05,'Traversal includes cache fill. Marks: paired medians; whiskers: five-run min–max (not CIs).',ha='center',fontsize=8)
        for ext in ['pdf','svg','png']:
            meta={'CreationDate':None,'ModDate':None} if ext=='pdf' else {'Date':None} if ext=='svg' else None
            fig.savefig(OUT/('gapbs-'+backend+'.'+ext),metadata=meta,dpi=180)
            if ext in ['pdf','svg']:
                shutil.copyfile(OUT/('gapbs-'+backend+'.'+ext),ROOT/'papereval/figures'/('gapbs-optimization-'+backend+'.'+ext))
        plt.close(fig)
    def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
    (OUT/'figure-data.json').write_text(json.dumps(dict(points=evidence,report_sha256=sha(OUT/'report.json'),
        paired_csv_sha256=sha(OUT/'paired.csv'),exporter_sha256=sha(Path(__file__)),
        figure_sha256={p.name:sha(p) for p in OUT.glob('gapbs-*.*') if p.suffix in ['.pdf','.svg','.png']}),indent=2)+'\n')
    print('Exported all 40 graph/memory/LAM configurations with five paired samples per variant.')

if __name__=='__main__':main()
