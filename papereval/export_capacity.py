#!/usr/bin/env python3
"""Export the separately audited physical-capacity cohort and metadata model."""
import csv
import hashlib
import json
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib import font_manager

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT/'results/capacity-20261015'
OUT = ROOT/'papereval'


def read(path):
    return json.loads(path.read_text())


def table(name, rows):
    fields = list(dict.fromkeys(k for r in rows for k in r))
    with (OUT/'data'/name).open('w') as f:
        w = csv.DictWriter(f,fields,lineterminator='\n')
        w.writeheader()
        for r in rows:
            w.writerow({k:json.dumps(v,sort_keys=True) if isinstance(v,(list,dict)) else v for k,v in r.items()})


def main():
    audit = read(DATA/'hardware/audit.json')
    assert audit['passed'] and audit['hardware_measured'] and not audit['performance_target_measured']
    for name, digest in audit['data_sha256'].items():
        assert hashlib.sha256((DATA/'hardware'/name).read_bytes()).hexdigest() == digest, name
    rows = read(DATA/'hardware/capacity-workloads/result.json')['cases']
    model = read(DATA/'object-metadata-model.json')
    assert not model['measured'] and not model['implemented']
    for r in model['rows']:
        assert r['metadata_for_32gib_payload'] == 2**35//r['payload_per_object']*r['assumed_metadata_per_object']
    table('capacity-hardware.csv',rows)
    (OUT/'data/capacity-table.tex').write_text(
        '% Generated from audited native hardware capacity observations.\n'
        + r'\begin{tabular}{rrrrr}'+'\n'+r'\toprule'+'\n'
        + r'Object & Object count & Payload & DRAM & Overhead\\'+'\n'
        + r'(KiB) & & (GiB) & (GiB) & (\%)\\'+'\n'+r'\midrule'+'\n'+''.join(
            f"{r['payload_bytes_per_object']//1024} & {r['objects']:,} & "
            f"{r['logical_payload_bytes']/2**30:.3f} & {r['aggregate_dram_bytes']/2**30:.3f} & "
            f"{100*r['capacity_overhead_fraction']:.3f}" + r" \\" + '\n' for r in rows[2:])
        + r'\bottomrule'+'\n'+r'\end{tabular}'+'\n')
    table('capacity-metadata.csv',[dict(r,measured=False,implemented=False,payload_budget_bytes=2**35) for r in model['rows']])
    accepted = read(DATA/'hardware/full-acceptance/result.json')
    memory = []
    for backend, summary in accepted['measurements'].items():
        observations = [json.loads(s) for s in (DATA/f'hardware/full-acceptance/{backend}.stdout').read_text().splitlines()]
        memory.extend(dict(r,backend=backend,physical_capacity_bytes=2**35,
            boot_id=accepted['boot_id'],cpu=2,threads=1,
            scope='Software kernel; five repeats; no old-image comparison') for r in observations[1:])
    table('capacity-memory.csv',memory)
    table('capacity-correctness.csv',[dict(r,capacity_bytes=int(r['name'].split('-')[1]),
        passes=4,hardware=True,boot_id=accepted['boot_id']) for r in accepted['stages'] if r['name'].startswith('correctness-')])
    for f in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):
        font_manager.fontManager.addfont(str(f))
    plt.rcParams.update({'font.family':'serif','font.serif':['Liberation Serif'],
        'font.size':8.25,'axes.labelsize':8.25,'axes.titlesize':8.25,
        'xtick.labelsize':8.25,'ytick.labelsize':8.25,'pdf.fonttype':42,
        'svg.fonttype':'none','svg.hashsalt':'capcxl-capacity-20261016',
        'axes.spines.top':False,'axes.spines.right':False,'axes.linewidth':.6,
        'axes.axisbelow':True,'text.color':'black','axes.labelcolor':'black',
        'xtick.color':'black','ytick.color':'black'})
    blue, gray = '#326A9D','#777777'
    fig, axes = plt.subplots(1,3,figsize=(7.25,3.2))
    fig.subplots_adjust(left=.075,right=.98,bottom=.27,top=.72,wspace=.50)
    ax=axes[0]
    values=[r['canonical_mapped_bytes']/2**30 for r in rows[:2]]
    ax.bar([0,1],values,.55,color=[gray,'white'],edgecolor=[gray,blue],hatch=['','//'],lw=.9)
    ax.set_xticks([0,1],['Reserved','Compact'])
    ax.set_ylabel('CXL reservation (GiB)');ax.set_ylim(0,38)
    ax.set_title('(a) Matched 1 KiB objects',pad=14)
    for x,y in enumerate(values):ax.text(x,y+.8,f'{y:.2f}',ha='center')
    ax=axes[1]
    values=[100*r['capacity_overhead_fraction'] for r in rows[2:]]
    ax.bar(range(3),values,.55,color=blue,edgecolor='black',lw=.5)
    ax.set_xticks(range(3),['1 KiB','4 KiB','16 KiB']);ax.set_ylim(0,7.6)
    ax.set_ylabel('Allocation overhead (%)')
    ax.set_title('(b) Full compact layouts',pad=14)
    for x,y in enumerate(values):ax.text(x,y+.16,f'{y:.3f}',ha='center')
    ax=axes[2]
    values=[r['metadata_for_32gib_payload']/2**20 for r in model['rows']]
    ax.plot(range(4),values,linestyle='none',marker='o',markersize=5,mfc='white',mec=blue,mew=1.2)
    ax.set_xticks(range(4),['64 B','1 KiB','4 KiB','64 KiB']);ax.set_xlim(-.4,3.4)
    ax.set_yscale('log',base=2);ax.set_ylim(8,65536)
    ax.set_yticks([16,256,1024,16384],['16','256','1,024','16,384'])
    ax.set_ylabel('Hypothetical metadata (MiB)')
    ax.set_title('(c) CEU design budget',pad=14)
    for x,y in enumerate(values):ax.annotate(f'{y:,.0f}',(x,y),xytext=(0,8),textcoords='offset points',ha='center')
    for ax in axes:
        ax.grid(axis='y',color='#dddddd',lw=.5)
        ax.tick_params(length=3,width=.6)
    fig.suptitle('Capacity accounting: measured allocation and prospective CEU metadata',y=.98,fontsize=9)
    fig.text(.075,.86,'(a,b) 32 GiB CXL; four processes; explicit DRAM budget ≤50% of payload. One correctness run/case.',fontsize=8.25)
    fig.text(.075,.12,'(b) Record metadata, rounding and control/scratch; runtime/OS RAM excluded. Object sizes define different policies.',fontsize=8.25)
    fig.text(.075,.055,'(c) Model: 32 B/object, 32 GiB payload; index/ACL costs excluded. Historical image has no external CEU table.',fontsize=8.25)
    for ext in ('pdf','svg'):
        metadata={'Creator':'CapCXL capacity evidence export'}
        metadata.update({'CreationDate':None,'ModDate':None} if ext=='pdf' else {'Date':None})
        path = OUT/'figures'/('capacity-accounting.'+ext)
        fig.savefig(path,metadata=metadata)
        if ext == 'svg':
            path.write_text('\n'.join(line.rstrip() for line in path.read_text().splitlines())+'\n')
    plt.close(fig)
    report=dict(passed=True,hardware_audit_sha256=hashlib.sha256((DATA/'hardware/audit.json').read_bytes()).hexdigest(),
        model_sha256=hashlib.sha256((DATA/'object-metadata-model.json').read_bytes()).hexdigest(),
        physical_capacity_bytes=2**35,hybrid_cases=5,performance_target_measured=False,
        implemented_external_ceu_table=False,scope='Separate capacity cohort; raw capacity and object-policy coverage differ.')
    (OUT/'capacity-audit.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))


if __name__=='__main__':
    main()
