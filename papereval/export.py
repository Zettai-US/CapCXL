#!/usr/bin/env python3
"""Recompute the complete paper evaluation and export vector figures, offline."""
from collections import defaultdict, Counter
from fractions import Fraction
from pathlib import Path
import csv
import hashlib
import json
import math
import random
import re
import shutil
import statistics as st

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from matplotlib.ticker import ScalarFormatter, NullLocator
from matplotlib.text import Text
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'papereval'
PAPER = ROOT / 'paper/challenges-20261013'
FIG = OUT / 'figures'
DATA = OUT / 'data'
for directory in (FIG, DATA):
    directory.mkdir(exist_ok=True)
USED = {}
CHECKS = []
LAYOUT_CHECKS = []
BLUE, GOLD, INK = '#326A9D', '#AD701C', '#333333'
TIERS = [('dax', BLUE, 'o', 'CapCXL'), ('dram', GOLD, 's', 'DRAM')]
FAMILIES = ['libpgas', 'splash-gapbs', 'splash-memcached-pgas', 'damer-arvm', 'tigon-ycsb']
NAMES = dict(zip(FAMILIES, ['libpgas', 'Splash GAPBS', 'Splash memcached', 'Damer arVM', 'Tigon YCSB']))
DIMS = {
    'libpgas': ('operation', 'bytes', 'operations'),
    'splash-gapbs': ('algorithm', 'nodes', 'edges', 'threads'),
    'splash-memcached-pgas': ('keys', 'value_bytes', 'read_pct', 'operations'),
    'damer-arvm': ('workload', 'workers', 'capacity', 'operations'),
    'tigon-ycsb': ('keys', 'read_pct', 'workers'),
}
plt.rcParams.update({
    'font.family': 'serif', 'font.serif': ['DejaVu Serif'], 'font.size': 8,
    'axes.labelsize': 8, 'axes.titlesize': 8, 'xtick.labelsize': 8,
    'ytick.labelsize': 8, 'legend.fontsize': 8, 'pdf.fonttype': 42,
    'ps.fonttype': 42, 'svg.fonttype': 'none', 'svg.hashsalt': 'capcxl-papereval-v1',
    'axes.spines.top': False, 'axes.spines.right': False,
    'axes.linewidth': .6, 'lines.linewidth': 1, 'lines.markersize': 4,
    'text.color': INK, 'axes.labelcolor': INK, 'xtick.color': INK, 'ytick.color': INK,
    'savefig.facecolor': 'white', 'axes.axisbelow': True,
})


def read(path, kind='json'):
    path = Path(path)
    if not path.is_absolute():
        path = ROOT / path
    content = path.read_bytes()
    USED[str(path.relative_to(ROOT))] = hashlib.sha256(content).hexdigest()
    if kind == 'json':
        return json.loads(content)
    if kind == 'jsonl':
        return [json.loads(line) for line in content.splitlines() if line.strip()]
    return content.decode()


def same(a, b):
    assert math.isclose(float(a), float(b), rel_tol=1e-9, abs_tol=1e-8), (a, b)


def write_json(name, value):
    (OUT / name).write_text(json.dumps(value, indent=2) + '\n')


def write_csv(name, rows):
    assert rows
    fields = list(dict.fromkeys(k for row in rows for k in row))
    with (DATA / name).open('w') as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        for row in rows:
            writer.writerow({k: json.dumps(v, sort_keys=True) if isinstance(v, (dict, list)) else v
                             for k, v in row.items()})


def key(family, config):
    return family, tuple((k, config[k]) for k in DIMS[family])


def empirical_median_interval(values):
    """Exact percentiles of the empirical bootstrap median distribution, odd n."""
    values = sorted(values)
    n = len(values)
    assert n % 2 == 1
    quantiles = []
    for q in (.025, .975):
        for rank, value in enumerate(values, 1):
            p = Fraction(rank, n)
            cdf = sum(math.comb(n, k) * p**k * (1-p)**(n-k)
                      for k in range(n//2 + 1, n + 1))
            if cdf >= q:
                quantiles.append(float(value))
                break
    return quantiles


def tier_interval(dax, dram, seed_key):
    rng = random.Random(int(hashlib.sha256(repr(seed_key).encode()).hexdigest()[:16], 16))
    draws = sorted(st.median(rng.choices(dax, k=7)) / st.median(rng.choices(dram, k=7))
                   for _ in range(10000))
    return draws[250], draws[9750]


def application_data(prefix, cohort):
    report = read(prefix + '/summary.json')
    rows = read(prefix + '/measurements.jsonl', 'jsonl')
    assert report['complete'] and len(rows) == report['samples']
    assert report['repetitions'] == 7
    assert USED[prefix + '/measurements.jsonl'] == report['source_sha256']
    groups = defaultdict(dict)
    for row in rows:
        assert row['verified'] and row['ns'] > 0 and math.isfinite(row['ns'])
        k = (*key(row['family'], row), row['backend'])
        pair = row['rep'], row['app_check']
        assert pair not in groups[k]
        groups[k][pair] = row
        if row['family'] == 'tigon-ycsb':
            same(row['ns'] * row['throughput'], 1e9)
    overhead = {}
    for item in report['overhead']:
        k = (*key(item['family'], item['config']), item['backend'])
        group = groups[k]
        assert set(group) == {(r, m) for r in range(7) for m in (0, 1)}
        off, on = [[Fraction(str(group[r, m]['ns'])) for r in range(7)] for m in (0, 1)]
        ratios = [b/a for a, b in zip(off, on)]
        if item['family'] != 'tigon-ycsb':
            assert all(group[r, 0]['checksum'] == group[r, 1]['checksum'] for r in range(7))
        estimate = 100 * (st.median(ratios) - 1)
        same(estimate, item['overhead_pct'])
        for mode, values in [('off', off), ('on', on)]:
            same(st.median(values)/item['config'].get('operations', 1), item[mode+'_ns_median'])
        lo, hi = empirical_median_interval(ratios)
        overhead[k] = dict(item, overhead_pct=float(estimate), ci95_low_pct=100*(lo-1),
                           ci95_high_pct=100*(hi-1), cohort=cohort,
                           paired_ratio=[float(v) for v in ratios])
    assert len(overhead) == len(groups)
    tiers = {}
    for item in report['memory_tier']:
        family, dims = key(item['family'], item['config'])
        samples = {b: [float(groups[family, dims, b][r, item['app_check']]['ns'])
                       for r in range(7)] for b in ('dax', 'dram')}
        estimate = st.median(samples['dax']) / st.median(samples['dram'])
        same(estimate, item['dax_over_dram'])
        lo, hi = tier_interval(samples['dax'], samples['dram'], (family, dims, item['app_check']))
        same(lo, item['ci95_low']); same(hi, item['ci95_high'])
        tiers[family, dims, item['app_check']] = dict(item, cohort=cohort)
    configs = sorted({(f, d) for f, d, b in groups}, key=lambda k: (FAMILIES.index(k[0]), k[1]))
    assert len(configs) == report['configurations']
    records = []
    for i, (family, dims) in enumerate(configs, 1):
        records.append(dict(id=f'{cohort}-{i:03d}', family=family, config=dict(dims),
            overhead={b: overhead[family, dims, b] for b in ('dax', 'dram')},
            tier={m: tiers[family, dims, m] for m in (0, 1)}))
    CHECKS.append(dict(experiment=cohort, passed=True, samples=len(rows),
                       point_estimates=len(overhead)+len(tiers), paired_repetitions=7,
                       tier_intervals_recomputed=len(tiers)))
    return records


def finish(fig, name, paper=False, book=None):
    fig.canvas.draw()
    renderer = fig.canvas.get_renderer()
    width, height = fig.bbox.width, fig.bbox.height
    outside = []
    for artist in fig.findobj(match=Text):
        if not artist.get_visible() or not artist.get_text().strip():
            continue
        # Tick labels beyond explicit axis limits are not drawn by Matplotlib.
        if artist.axes and artist in artist.axes.get_xticklabels()+artist.axes.get_yticklabels():
            continue
        box = artist.get_window_extent(renderer)
        if box.x0 < -1 or box.y0 < -1 or box.x1 > width+1 or box.y1 > height+1:
            outside.append(dict(text=artist.get_text(), bbox=list(box.bounds)))
    LAYOUT_CHECKS.append(dict(figure=name, canvas_text_within_bounds=not outside, outside=outside))
    assert not outside, (name, outside)
    fig.savefig(FIG / (name + '.pdf'), metadata={'CreationDate': None, 'ModDate': None})
    fig.savefig(FIG / (name + '.svg'), metadata={'Date': None})
    if paper:
        shutil.copyfile(FIG / (name + '.pdf'), PAPER / 'figures' / ('eval-' + name + '.pdf'))
    if book is not None:
        book.savefig(fig)
    plt.close(fig)


def tidy(ax, axis='y'):
    ax.grid(axis=axis, color='#dddddd', linewidth=.4)
    ax.tick_params(width=.5, length=2.5, pad=2)


def dots(ax, x, values, tier, label=None):
    _, color, marker, _ = tier
    # Symmetric deterministic horizontal offsets do not encode an extra metric.
    offsets = np.linspace(-.045, .045, len(values))
    ax.scatter(x+offsets, values, s=8, c=color, marker='.', alpha=.55, zorder=3)
    ax.plot([x], [st.median(values)], marker=marker, color=color,
            markerfacecolor=color if marker == 'o' else 'white', markersize=4.5,
            linestyle='none', label=label, zorder=4)


def compact_config(row):
    c, f = row['config'], row['family']
    if f == 'libpgas':
        return f"{c['operation']} / {c['bytes']} B / n={c['operations']}"
    if f == 'splash-gapbs':
        return f"{c['algorithm'].upper()} / V={c['nodes']} / t={c['threads']}"
    if f == 'splash-memcached-pgas':
        return f"{c['value_bytes']} B / K={c['keys']} / GET={c['read_pct']}%"
    if f == 'damer-arvm':
        return f"{c['workload']} / {c['capacity']//1024} KiB / w={c['workers']} / n={c['operations']}"
    return f"K={c['keys']} / read={c['read_pct']}% / w={c['workers']}"


def draw_apps(records, k7):
    fig, axes = plt.subplots(1, 3, figsize=(7.25, 2.5), sharey=True)
    fig.subplots_adjust(left=.195, right=.985, bottom=.22, top=.83, wspace=.23)
    for y, family in enumerate(FAMILIES):
        rows = [r for r in records if r['family'] == family]
        ys = y + np.linspace(-.28, .28, len(rows))
        for ax, b, color, marker in zip(axes[:2], ('dax','dram'), (BLUE,GOLD), ('o','s')):
            ax.scatter([r['overhead'][b]['overhead_pct'] for r in rows], ys,
                       s=12, marker=marker, edgecolor=color,
                       facecolor=color if b=='dax' else 'white', linewidth=.6)
        axes[2].scatter([r['tier'][1]['dax_over_dram'] for r in rows], ys,
                        s=12, color=BLUE, marker='o')
    axes[0].set_yticks(range(5), [f"{NAMES[f]} ({sum(r['family']==f for r in records)})" for f in FAMILIES])
    axes[0].invert_yaxis()
    for ax, title in zip(axes, ['(a) CapCXL checks', '(b) DRAM checks', '(c) Memory tier, checks on']):
        ax.set_title(title, pad=10)
        tidy(ax, 'x')
        ax.spines['left'].set_visible(False)
        ax.tick_params(axis='y', length=0)
    for ax in axes[:2]:
        ax.axvline(0, color=INK, linewidth=.7)
        ax.set_xlim(-15, 140);ax.set_xticks([0, 50, 100])
        ax.set_xlabel('Time overhead (%)')
    axes[2].set_xscale('log', base=2)
    axes[2].set_xlim(.7, 8);axes[2].set_xticks([1,2,4,8], ['1','2','4','8'])
    axes[2].xaxis.set_minor_locator(NullLocator())
    axes[2].axvline(1, color=INK, linewidth=.7)
    axes[2].set_xlabel('CapCXL / DRAM time (log)')
    finish(fig, 'applications', True)

    with PdfPages(FIG/'all-configurations.pdf', metadata={'CreationDate':None,'ModDate':None}) as book:
        for cohort, cohort_rows in [('k618', records), ('k7', k7)]:
            for family in FAMILIES:
                family_rows = [r for r in cohort_rows if r['family']==family]
                if not family_rows: continue
                # Shared limits across every page of this family/cohort, including all raw ratios.
                vals = [100*(v-1) for r in family_rows for b in ('dax','dram')
                        for v in r['overhead'][b]['paired_ratio']]
                left = min(-5, min(vals)-3);right = max(10,max(vals)+3)
                tier_values = [r['tier'][m][k] for r in family_rows for m in (0,1)
                               for k in ('ci95_low','ci95_high')]
                tier_left, tier_right = min(.8,min(tier_values)*.9),max(1.2,max(tier_values)*1.1)
                for page, start in enumerate(range(0,len(family_rows),18),1):
                    batch = family_rows[start:start+18]
                    fig, axes = plt.subplots(1,4,figsize=(11.7,8.3),sharey=True)
                    fig.subplots_adjust(left=.33,right=.98,top=.83,bottom=.17,wspace=.3)
                    for y,r in enumerate(batch):
                        for ax,b,color,marker in zip(axes[:2],('dax','dram'),(BLUE,GOLD),('o','s')):
                            a=r['overhead'][b];lo=a['ci95_low_pct'];hi=a['ci95_high_pct'];v=a['overhead_pct']
                            ax.scatter([100*(v-1) for v in a['paired_ratio']], [y]*7,
                                       marker='|',color='#aaaaaa',s=27,linewidth=.5)
                            ax.errorbar(v,y,xerr=[[v-lo],[hi-v]],fmt=marker,color=color,
                                        markerfacecolor=color if b=='dax' else 'white',capsize=2)
                        for ax,m in zip(axes[2:],(0,1)):
                            a=r['tier'][m];v=a['dax_over_dram']
                            ax.errorbar(v,y,xerr=[[v-a['ci95_low']],[a['ci95_high']-v]],
                                        fmt='o',color=BLUE,capsize=2)
                    axes[0].set_yticks(range(len(batch)),[r['id']+'  '+compact_config(r) for r in batch])
                    axes[0].set_ylim(len(batch)-.4,-.6)
                    for ax in axes[:2]:
                        ax.set_xlim(left,right);ax.axvline(0,color=INK,linewidth=.7)
                        ax.set_xlabel('Time overhead (%)')
                    for ax in axes[2:]:
                        ax.set_xscale('log',base=2);ax.set_xlim(tier_left,tier_right)
                        ticks=[v for v in (.25,.5,1,2,4,8,16) if tier_left<=v<=tier_right]
                        if len(ticks)<2:
                            ticks=[v for v in (.6,.8,1,1.2,1.4,1.6,1.8) if tier_left<=v<=tier_right]
                        ax.set_xticks(ticks,[str(v) for v in ticks]);ax.xaxis.set_minor_locator(NullLocator())
                        ax.axvline(1,color=INK,linewidth=.7);ax.set_xlabel('CapCXL / DRAM time (log)')
                    for ax,title in zip(axes,['CapCXL checks','DRAM checks','Tier: checks off','Tier: checks on']):
                        ax.set_title(title,pad=12);tidy(ax,'x');ax.tick_params(axis='y',length=0)
                    fig.suptitle(f"{NAMES[family]} | Linux {'6.18' if cohort=='k618' else '7.0'} | configurations {start+1}–{start+len(batch)} / {len(family_rows)}",fontsize=12,y=.94)
                    fig.text(.33,.885,'7 paired repeats per backend; hardware SAT/context CEU enabled in every arm.',fontsize=9)
                    fig.text(.03,.075,'Dots: median estimates. Grey ticks: all seven paired overhead samples. Whiskers: exploratory, unadjusted 95% bootstrap intervals.\nOverhead: median(on/off) − 1; tier: median(CapCXL)/median(DRAM). Checks-off retains allocation and common instrumentation.\nPolicies and timing metrics differ across families; no pooled capability-cost estimate. Full dimensions and raw samples are in data/.',fontsize=9,linespacing=1.5)
                    finish(fig,f'config-{cohort}-{family}-{page}',book=book)


def memory_records(path, cohort):
    d=read(path);assert d['passed'] and d['correctness_capacity_bytes']==2**32
    records=[]
    for backend in ('capcxl','ordinary-dram'):
        r=d['measurements'][backend];assert r['passed']
        assert r['configuration']['bytes']==2**30 and r['configuration']['repeats']==5
        for metric,item in r['measurements'].items():
            vals=item['per_run'];assert len(vals)==5
            same(st.median(vals),item['median_across_runs'])
            records.extend(dict(cohort=cohort,tier='dax' if backend=='capcxl' else 'dram',
                                metric=metric,unit=item['metric'],rep=i,value=v,source=path)
                           for i,v in enumerate(vals))
    CHECKS.append(dict(experiment=cohort,passed=True,samples=len(records)))
    return records


def draw_memory(mem, scaling):
    fig,axes=plt.subplots(1,3,figsize=(7.25,2.25))
    fig.subplots_adjust(left=.072,right=.985,bottom=.27,top=.76,wspace=.49)
    metrics=['cold_scalar_read','cached_store_and_writeback']
    for j,tier in enumerate(TIERS):
        b=tier[0]
        for i,metric in enumerate(metrics):
            vals=[r['value'] for r in mem if r['tier']==b and r['metric']==metric]
            dots(axes[0],i+(j-.5)*.25,vals,tier,tier[3] if i==0 else None)
        vals=[r['value'] for r in mem if r['tier']==b and r['metric'].startswith('cold_dependent')]
        dots(axes[1],j,vals,tier)
        med=[]
        for i,t in enumerate((1,2,4,8)):
            vals=[r['GB_s'] for r in scaling if r['tier']==b and r['threads']==t]
            dots(axes[2],i,vals,tier)
            med.append(st.median(vals))
        axes[2].plot(range(4),med,color=tier[1],linestyle='-' if b=='dax' else '--')
    axes[0].set_xticks([0,1],['Cold read','Store + WB']);axes[0].set_ylabel('Useful GB/s');axes[0].set_ylim(0,8.4)
    axes[1].set_xticks([0,1],['CapCXL','DRAM']);axes[1].set_ylabel('Mean ns / load');axes[1].set_ylim(0,600)
    axes[2].set_xticks(range(4),['1','2','4','8']);axes[2].set_xlabel('CPU threads');axes[2].set_ylabel('Useful GB/s');axes[2].set_ylim(0,34)
    for ax,title in zip(axes,['(a) 1 GiB scalar kernels','(b) Dependent loads + bounds','(c) 512 MiB AVX2 reads']):
        ax.set_title(title,pad=8);tidy(ax)
    fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',ncols=2,frameon=False,bbox_to_anchor=(.5,1.0))
    finish(fig,'memory',True)


def allocator_records(path,cohort):
    d=read(path);assert d['passed'] and not d['new_hardware_errors']
    assert d['aer_files_unchanged']==195 and not d['capability_hardware_offload_speedup_measured']
    rows=d['measurements'];assert len(rows)==84
    for item in d['summary']:
        group=[r for r in rows if all(r[k]==item[k] for k in ('workload','backend','mode'))]
        assert sorted(r['rep'] for r in group)==list(range(7))
        assert len({r['checksum'] for r in group})==1 and all(r['borrow_setup_included'] for r in group)
        same(st.median(r['ns'] for r in group),item['median_ns'])
    return [dict(r,cohort=cohort,source=path) for r in rows]


def draw_allocator(rows,name='allocator',paper=True,book=None,size=(3.5,2.15)):
    fig,axes=plt.subplots(1,2,figsize=size)
    fig.subplots_adjust(left=.15,right=.96,bottom=.27,top=.74,wspace=.58)
    modes=['offset_check_each','cap_check_each','cap_borrow_phase']
    for ax,workload in zip(axes,('hot','scan')):
        for j,tier in enumerate(TIERS):
            b='posix' if tier[0]=='dram' else 'dax'
            for i,mode in enumerate(modes):
                vals=[r['ns']/1e6 for r in rows if r['backend']==b and r['workload']==workload and r['mode']==mode]
                dots(ax,i+(j-.5)*.25,vals,tier,tier[3] if i==0 else None)
        ax.set_xticks(range(3),['Offset','Cap.','Borrow']);ax.set_ylabel('Runtime (ms)');tidy(ax)
        ax.set_xlim(-.5,2.55)
        ax.set_ylim(bottom=0)
    axes[0].set_title('(a) Hot: 1 MiB');axes[1].set_title('(b) Scan: 256 MiB')
    fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',ncols=2,frameon=False,bbox_to_anchor=(.5,1.0))
    if not paper:
        fig.text(.15,.12,'Linux 6.18 allocator; seven observations and medians per arm.\nBorrow setup included; CPU caches and hardware SAT/CEU remain enabled.',fontsize=8)
    finish(fig,name,paper,book)


def draw_qwen(rows):
    fig,axes=plt.subplots(1,2,figsize=(3.5,2.15))
    fig.subplots_adjust(left=.14,right=.985,bottom=.24,top=.74,wspace=.58)
    for j,tier in enumerate(TIERS):
        for i,storage in enumerate(('FP32','BF16')):
            group=[r for r in rows if r['backend']==tier[0] and r['storage']==storage]
            for ax,metric,scale in zip(axes,('decode_tokens_s','ttft_ms'),(1,.001)):
                dots(ax,i+(j-.5)*.22,[r[metric]*scale for r in group],tier,tier[3] if i==0 else None)
    for ax in axes:ax.set_xticks([0,1],['FP32','BF16']);tidy(ax)
    axes[0].set_yscale('log');axes[0].set_ylim(.25,20);axes[0].set_yticks([.3,1,3,10],['0.3','1','3','10']);axes[0].yaxis.set_minor_locator(NullLocator())
    axes[0].set_ylabel('Decode tokens/s (log)');axes[0].set_title('(a) Decode')
    axes[1].set_ylim(0,3.7);axes[1].set_ylabel('First token (s)');axes[1].set_title('(b) First token')
    fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',ncols=2,frameon=False,bbox_to_anchor=(.5,1.0))
    finish(fig,'qwen',True)


def draw_rtl(comparison,fairness,windows):
    rows=[r for r in comparison['measurements'] if r['variant']=='board_frontend' and r['direction']=='mixed'
          and r['count_per_direction']==512 and r['offered_qd']==4 and r['backpressure']==0]
    rows.sort(key=lambda r:r['backend_delay_cycles']);assert len(rows)==4
    fig,axes=plt.subplots(1,3,figsize=(7.25,2.25))
    fig.subplots_adjust(left=.075,right=.985,bottom=.28,top=.79,wspace=.49)
    for j,(k,label,color,hatch) in enumerate([('before_gb_s','Serial',GOLD,'//'),('after_gb_s','Overlap',BLUE,'')]):
        axes[0].bar(np.arange(4)+(j-.5)*.32,[r[k] for r in rows],width=.3,label=label,
                    facecolor='white' if hatch else color,edgecolor=color,hatch=hatch,linewidth=.7)
    axes[0].set_xticks(range(4),[str(r['backend_delay_cycles']) for r in rows]);axes[0].set_ylim(0,3.4)
    axes[0].set_ylabel('Modeled GB/s');axes[0].set_xlabel('Extra responder cycles');axes[0].legend(frameon=False,fontsize=8,loc='upper right')
    f=fairness['before_after']['board_mixed_512_qd64'][0]
    for i,(direction,marker,color) in enumerate([('read','o',BLUE),('write','s',GOLD)]):
        vals=[f[direction+'_wait_'+k+'_ns'] for k in ('before','after')]
        axes[1].plot([0,1],vals,marker=marker,color=color,linestyle='-' if i==0 else '--',label=direction.capitalize(),markerfacecolor=color if i==0 else 'white')
    axes[1].set_yscale('log');axes[1].set_ylim(10,50000);axes[1].set_yticks([10,100,1000,10000],['10','100','1k','10k']);axes[1].yaxis.set_minor_locator(NullLocator())
    axes[1].set_xticks([0,1],['Write first','Round robin']);axes[1].set_ylabel('Max. admission wait (ns, log)');axes[1].legend(frameon=False,fontsize=8)
    for c,marker,color in [(0,'o',BLUE),(1,'s',GOLD)]:
        vals=[next(r['cycles'] for r in windows if r['depth']==d and r['channel']==c and r['count']==512 and r['stress']==0)/1000 for d in (1,2,16,32)]
        axes[2].plot(range(4),vals,color=color,marker=marker,linestyle='-' if c==0 else '--',markerfacecolor=color if c==0 else 'white',label=f'Stripe {c}')
    axes[2].set_xticks(range(4),['1','2','16','32']);axes[2].set_ylim(0,53);axes[2].set_ylabel('Interface cycles (thousands)');axes[2].set_xlabel('Read-window depth');axes[2].legend(frameon=False,fontsize=8)
    for ax,title in zip(axes,['(a) Predecessor overlap','(b) Predecessor arbitration','(c) Native read-window RTL']):
        ax.set_title(title,pad=10);tidy(ax)
    finish(fig,'rtl',True)


def supplemental(history_mem,old_alloc,comparison,qwen,windows):
    with PdfPages(FIG/'other-experiments.pdf',metadata={'CreationDate':None,'ModDate':None}) as book:
        fig,axes=plt.subplots(1,3,figsize=(11.7,5))
        fig.subplots_adjust(left=.08,right=.98,bottom=.2,top=.77,wspace=.32)
        cohorts=list(dict.fromkeys(r['cohort'] for r in history_mem))
        for ax,metric in zip(axes,['cold_scalar_read','cached_store_and_writeback','cold_dependent_loads_with_bounds_check']):
            for j,tier in enumerate(TIERS):
                for i,c in enumerate(cohorts):
                    vals=[r['value'] for r in history_mem if r['tier']==tier[0] and r['cohort']==c and r['metric']==metric]
                    dots(ax,i+(j-.5)*.2,vals,tier,tier[3] if i==0 else None)
            ax.set_xticks(range(3),['6.18 stream','6.18 flash','7.0 flash']);ax.set_ylim(bottom=0);tidy(ax)
            ax.set_ylabel('Mean ns / load' if metric.startswith('cold_dependent') else 'Useful GB/s')
        for ax,title in zip(axes,['Cold scalar read','Cached store + writeback','Dependent loads + bounds']):ax.set_title(title)
        axes[0].legend(frameon=False);fig.suptitle('Native memory: three separate acceptance cohorts',fontsize=12)
        fig.text(.08,.05,'Five observed runs and medians per kernel/tier; 1 GiB, one CPU thread. Separate boot/image-load modes; no pooled kernel-version effect.',fontsize=9)
        finish(fig,'history-memory',book=book)
        draw_allocator(old_alloc,'history-allocator',False,book,size=(7.25,3.7))
        fig,axes=plt.subplots(1,2,figsize=(11.7,5))
        fig.subplots_adjust(left=.1,right=.97,bottom=.2,top=.8,wspace=.32)
        rows=comparison['measurements'];assert len(rows)==336
        for variant,color,style in [('board_frontend',BLUE,'-'),('sram_baseline',GOLD,'--'),('full_sat',INK,':'),('no_bank_register',INK,'-.')]:
            subset=[r for r in rows if r['variant']==variant]
            if not subset:continue
            vals=sorted(r['improvement_pct'] for r in subset)
            axes[0].step(vals,np.arange(1,len(vals)+1)/len(vals),where='post',label=f'{variant} (n={len(vals)})',color=color,linestyle=style)
        # Plot every variant even if future names differ; current variants verified below.
        assert set(r['variant'] for r in rows)== {'board_frontend','sram_baseline','full_sat','no_bank_register'}
        delta=[max(r['latency_delta_ns'][k] for k in ('read_latency_p99_ns','write_latency_p99_ns')) for r in rows]
        counts=Counter(delta);axes[1].bar(list(counts),list(counts.values()),width=.6,color=BLUE)
        axes[0].set_xlabel('Modeled throughput improvement (%)');axes[0].set_ylabel('Fraction of profiles');axes[0].legend(frameon=False)
        axes[1].set_xlabel('Maximum read/write p99 increase (ns)');axes[1].set_ylabel('Number of profiles');axes[1].set_ylim(bottom=0)
        for ax in axes:tidy(ax)
        fig.suptitle('Predecessor admission: all 336 deterministic matched profiles',fontsize=12)
        fig.text(.1,.06,'Simulated profiles, not independent hardware samples. Preserve latency regressions; model clocks and backpressure differ across configurations.',fontsize=9)
        finish(fig,'history-admission',book=book)
        fig,axes=plt.subplots(1,2,figsize=(11.7,5))
        fig.subplots_adjust(left=.08,right=.98,bottom=.2,top=.78,wspace=.3)
        for j,tier in enumerate(TIERS):
            for i,s in enumerate(('FP32','BF16')):
                group=[r for r in qwen if r['backend']==tier[0] and r['storage']==s]
                dots(axes[0],i+(j-.5)*.2,[r['total_seconds'] for r in group],tier,tier[3] if i==0 else None)
        axes[0].set_xticks([0,1],['FP32 storage','BF16 storage']);axes[0].set_ylabel('32-token loop (s)');axes[0].set_ylim(bottom=0);axes[0].legend(frameon=False)
        for d in (1,2,16,32):
            vals=[r['cycles'] for r in windows if r['depth']==d and r['stress']==1]
            assert len(vals)==2
            x=(1,2,16,32).index(d);axes[1].scatter([x-.04,x+.04],vals,color=BLUE,marker='o')
        axes[1].set_xticks(range(4),['1','2','16','32']);axes[1].set_xlabel('Read-window depth');axes[1].set_ylabel('Stress phase interface cycles');axes[1].set_ylim(bottom=0)
        axes[0].set_title('Deployed Qwen: all three runs per arm');axes[1].set_title('Simulation: 128 reads, 10 denials, each stripe')
        for ax in axes:tidy(ax)
        fig.text(.08,.06,'Panels use different evidence layers. Qwen includes conversion; RTL deterministic stress cycles are not a physical latency distribution.',fontsize=9)
        finish(fig,'additional-qwen-window',book=book)


def main():
    read('papereval/chart-contracts.json')
    catalog = read('papereval/catalog.json')
    for experiment in catalog['experiments']:
        for source in experiment['sources']:
            assert (ROOT/source).is_file(), source
    snapshots=read('papereval/source-snapshots.json')
    for s in snapshots:
        read(s['snapshot'], 'json' if s['snapshot'].endswith('.json') else 'text')
        assert USED[s['snapshot']]==s['sha256']
    # Guards qualify source results, while raw arithmetic below is independently reconstructed.
    for prefix in ['results/workloads-20261012/audits/application-matrix-v2',
                   'results/workloads-20261012/audits/pgas-updates-v1',
                   'results/kernel7-20261012/pgas-update']:
        guards=read(prefix+'/hardware-audit.json')
        assert all(r['passed'] and r['aer_files']==195 for r in guards)
    records=application_data('results/workloads-20261012','k618')
    k7=application_data('results/kernel7-20261012/pgas-update','k7')
    config_rows=[]
    for r in records+k7:
        for b in ('dax','dram'):
            config_rows.append(dict(id=r['id'],label=compact_config(r),**r['overhead'][b]))
    write_csv('application-overhead.csv',config_rows)
    write_csv('application-tiers.csv',[dict(id=r['id'],label=compact_config(r),**r['tier'][m]) for r in records+k7 for m in (0,1)])
    write_json('data/configurations.json',records+k7)
    draw_apps(records,k7)
    memory=[]
    for p,c in [
        ('papereval/evidence/native-ddr-20261011/hardware-spd-s10/spd-s10-accept/result.json','k618-stream'),
        ('papereval/evidence/native-ddr-20261011/hardware-spd-s10/spd-s10-cold-ceu-accept/result.json','k618-flash'),
        ('results/kernel7-20261012/memory.json','k7-flash')]:
        memory.extend(memory_records(p,c))
    scaling=read('results/optimization-20261012/read-scaling/stdout','jsonl')
    assert len(scaling)==24
    for r in scaling:
        same(r['GB_s'],r['bytes']/r['ns']);assert r['checksum']==r['bytes']//8
    write_csv('memory-kernels.csv',memory);write_csv('read-scaling.csv',scaling)
    draw_memory([r for r in memory if r['cohort']=='k7-flash'],scaling)
    alloc=allocator_records('results/kernel7-20261012/allocator.json','k7')
    old_alloc=allocator_records('papereval/evidence/capcxl-apps-20261012/evidence/result.json','k618')
    write_csv('allocator.csv',old_alloc+alloc);draw_allocator(alloc)
    qwen=[]
    for storage,prefix in [('FP32','results/qwen-20261012'),('BF16','results/optimization-20261012/qwen-bf16-stream')]:
        result=read(prefix+'/result.json');assert result['passed'] and result['weights_unchanged']
        rows=read(prefix+'/inference/measurements.json');assert len(rows)==6
        for r in rows:
            same(r['decode_tokens_s'],31/sum(r['step_seconds'][1:]));same(r['ttft_ms'],r['step_seconds'][0]*1000)
            qwen.append(dict(r,storage=storage,source=prefix))
    write_csv('qwen.csv',qwen);draw_qwen(qwen)
    comparison=read('papereval/evidence/retire-admit-20260930/comparison.json')
    assert comparison['matched_profiles']==336 and comparison['throughput_regressions']==0
    fairness=read('papereval/evidence/fairness-validation.json')
    windows=[];source_maps=[]
    for depth in (1,2,16,32):
        d=read(f'results/optimization-20261012/rtl/depth{depth}/backend.json')
        assert d['passed'] and d['read_depth']==depth and not d['ceu_ablation']
        source_maps.append({k.split('/rtl/',1)[1]:v for k,v in d['source_sha256'].items() if '/rtl/' in k})
        windows.extend({k:int(v) for k,v in re.findall(r'(\w+)=(\d+)',line)}
                       for line in d['evidence'] if line.startswith('MC_READ_WINDOW_RESULT:'))
    assert all(s==source_maps[0] for s in source_maps)
    write_csv('read-window.csv',windows);write_csv('predecessor-profiles.csv',comparison['measurements'])
    draw_rtl(comparison,fairness,windows)
    supplemental(memory,old_alloc,comparison,qwen,windows)
    # Generated tables keep the paper linked to the same validated records as the figures.
    lines=['% Generated by papereval/export.py; ranges across configuration estimates, not CIs.',
           r'\begin{tabular}{lrrr}',r'\toprule',r'Family & Configs & DAX overhead (\%) & DAX/DRAM \\',r'\midrule']
    for f in FAMILIES:
        rows=[r for r in records if r['family']==f]
        h=[r['overhead']['dax']['overhead_pct'] for r in rows];t=[r['tier'][1]['dax_over_dram'] for r in rows]
        label={'splash-memcached-pgas':'Memcached','splash-gapbs':'GAPBS','damer-arvm':'arVM','tigon-ycsb':'Tigon'}.get(f,f)
        lines.append(f'{label} & {len(rows)} & {min(h):+.2f} to {max(h):+.2f} & {min(t):.2f}--{max(t):.2f}'+r'\\')
    lines += [r'\bottomrule',r'\end{tabular}']
    (PAPER/'evaluation-ranges.tex').write_text('\n'.join(lines)+'\n')
    illustrative=read('results/workloads-20261012/provenance/report-plan.json')['configurations']
    selected=[]
    for spec in illustrative:
        match=[r for r in records if r['family']==spec['family'] and all(r['config'].get(k)==v for k,v in spec.items() if k!='family')]
        assert len(match)==1;selected.append(match[0])
    write_json('data/illustrative-configurations.json',selected)
    write_json('audit.json',dict(passed=True,assessment='Share with caveats',checks=CHECKS,
        all_application_samples=2828,application_configurations_by_cohort={'Linux6.18':98,'Linux7.0':3},
        application_estimates_recomputed=404,allocator_samples=168,memory_kernel_samples=90,
        cold_read_samples=24,qwen_samples=12,predecessor_profiles=336,
        interval_method='Exact empirical bootstrap percentiles for median of seven paired ratios; independently reproduced seeded 10000-draw tier median-ratio intervals.',
        source_sha256=USED,layout_checks=LAYOUT_CHECKS,remaining=['Variable CPU frequency and shared host','Exploratory intervals, no multiplicity correction','Three Qwen repetitions, noninterleaved storage configurations','No hardware CEU on/off or deployed read-window result','No whole-system hostile-process security or physical multi-host claim','All plot PDFs require visual QA in the final paper'],
        submission_ready=False))
    print(f'Recomputed {len(records)+len(k7)} cohort/configurations; wrote {len(list(FIG.glob("*.pdf")))} PDFs. No hardware accessed.')


if __name__=='__main__':
    main()
