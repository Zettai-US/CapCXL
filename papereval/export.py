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
from matplotlib import font_manager
# Register the explicit Times-compatible TTF family; do not silently fall back.
for font in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):
    font_manager.fontManager.addfont(str(font))
assert any(f.name == 'Liberation Serif' for f in font_manager.fontManager.ttflist)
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
    'font.family': 'serif', 'font.serif': ['Liberation Serif'], 'font.size': 8,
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
        writer = csv.DictWriter(stream, fieldnames=fields, lineterminator='\n')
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
    svg = FIG / (name + '.svg')
    svg.write_text('\n'.join(line.rstrip() for line in svg.read_text().splitlines())+'\n')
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
        axes[2].plot(range(len(med)),med,color=tier[1],linestyle='-' if b=='dax' else '--')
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


def draw_qwen(rows, cache_audit):
    fig,axes=plt.subplots(1,3,figsize=(7.25,2.25))
    fig.subplots_adjust(left=.075,right=.985,bottom=.29,top=.76,wspace=.49)
    cached=cache_audit['samples']
    for j,tier in enumerate(TIERS):
        for i,storage in enumerate(('FP32','BF16','Hybrid')):
            group=([r for r in rows if r['backend']==tier[0] and r['storage']==storage]
                   if i<2 else [r for r in cached if r['backend']==tier[0] and r['budget_mib']==832])
            dots(axes[0],i+(j-.5)*.22,[r['decode_tokens_s'] for r in group],tier,tier[3] if i==0 else None)
        med=[]
        for i,budget in enumerate((0,384,640,768,832)):
            group=[r for r in cached if r['backend']==tier[0] and r['budget_mib']==budget]
            dots(axes[2],i,[r['ttft_ms']/1000 for r in group],tier)
            med.append(st.median(r['ttft_ms']/1000 for r in group))
        axes[2].plot(range(len(med)),med,color=tier[1],linestyle='-' if j==0 else '--')
    axes[0].set_xticks([0,1,2],['FP32','BF16','BF16 +\n832 MiB'])
    axes[0].set_yscale('log');axes[0].set_ylim(.25,20)
    axes[0].set_yticks([.3,1,3,10],['0.3','1','3','10']);axes[0].yaxis.set_minor_locator(NullLocator())
    axes[0].set_ylabel('Decode tokens/s (log)')
    budgets=(0,384,640,768,832)
    rates=[]
    for budget in budgets:
        vals=[r['decode_tokens_s'] for r in cached if r['backend']=='dax' and r['budget_mib']==budget]
        axes[1].scatter([budget]*len(vals),vals,marker='|',color=INK,s=24,zorder=4)
        rates.append(st.median(vals))
    axes[1].plot(budgets,rates,color=BLUE,marker='o',markersize=4)
    target=cache_audit['target_tokens_s']
    axes[1].axhline(target,color=INK,linestyle='--',linewidth=.7)
    axes[1].text(20,target+.045,'4× FP32 target',fontsize=8,va='bottom')
    axes[1].set_ylim(0,max(2.2,max(rates)*1.12));axes[1].set_xlim(-35,875)
    axes[1].set_xticks([0,256,512,832]);axes[1].set_xlabel('DRAM cache budget (MiB)')
    axes[1].set_ylabel('Decode tokens/s')
    axes[2].set_xticks(range(5),[str(v) for v in budgets]);axes[2].set_ylim(0,3.2)
    axes[2].set_xlabel('DRAM cache budget (MiB)');axes[2].set_ylabel('First token (s)')
    for ax,title in zip(axes,['(a) Weight placement','(b) Cache budget: device arm','(c) Cold-cache first token']):
        ax.set_title(title,pad=8);tidy(ax)
    fig.legend(*axes[0].get_legend_handles_labels(),loc='upper center',ncols=2,frameon=False,bbox_to_anchor=(.5,1.0))
    finish(fig,'qwen',True)


def draw_permission_cache(audit):
    rows=audit['summaries']
    COLORS={t[0]:t[1] for t in TIERS};MARKERS={t[0]:t[2] for t in TIERS};LABELS={t[0]:t[3] for t in TIERS}
    def select(cohort,tier,keys,mode):
        found=[r for r in rows if r['cohort']==cohort and r['backend']==tier and r['keys']==keys and r['mode']==mode]
        assert len(found)==1
        return found[0]
    fig,axes=plt.subplots(1,3,figsize=(7.25,2.25),gridspec_kw={'width_ratios':[1,1,1.08]})
    for ax,keys,title in zip(axes[:2],(4096,65536),('(a) 4K keys, 1 worker','(b) 64K keys, 4 workers')):
        observed=[]
        for tier,offset in (('dax',-.11),('dram',.11)):
            for j,mode in enumerate(('uncached','cache64','cache16384')):
                r=select('set8',tier,keys,mode);v=r['paired_overhead_pct'];lo,hi=empirical_median_interval(v)
                observed.extend(v)
                x=j+offset
                ax.scatter([x]*7,v,s=8,color=COLORS[tier],alpha=.35,zorder=2)
                ax.errorbar([x],[r['overhead_pct']],yerr=[[r['overhead_pct']-lo],[hi-r['overhead_pct']]],
                    fmt=MARKERS[tier],color=COLORS[tier],mfc=COLORS[tier] if tier=='dax' else 'white',
                    ms=4,capsize=2,lw=.8,label=LABELS[tier] if j==0 else None,zorder=3)
        ax.axhline(0,color='#555555',lw=.7,ls='--');ax.set_xticks(range(3),['None','64','16K'])
        ax.set_ylim(min(0,10*math.floor(min(observed)/10)),10*math.ceil(max(observed)/10))
        ax.set_xlabel('Permission-cache entries');ax.set_title(title,loc='left');tidy(ax)
    axes[0].set_ylabel('Check overhead vs. off (%)');axes[0].legend(frameon=False,fontsize=8,loc='upper right')
    for tier,offset in (('dax',-.1),('dram',.1)):
        for j,(keys,mode) in enumerate(((4096,'cache64'),(4096,'cache16384'),(65536,'cache64'),(65536,'cache16384'))):
            r=select('set8',tier,keys,mode);values=[100*v for v in r['hit_rates']]
            axes[2].scatter([j+offset]*7,values,s=8,color=COLORS[tier],alpha=.3)
            axes[2].plot(j+offset,100*r['hit_rate'],MARKERS[tier],color=COLORS[tier],
                mfc=COLORS[tier] if tier=='dax' else 'white',ms=4)
    axes[2].set_title('(c) Permission reuse',loc='left');axes[2].set_ylabel('Hit rate (%)')
    axes[2].set_xticks(range(4),['64','16K','64','16K']);axes[2].set_xlabel('4K keys            64K keys')
    axes[2].set_ylim(-3,105);axes[2].set_yticks([0,25,50,75,100]);tidy(axes[2]);fig.subplots_adjust(left=.085,right=.99,bottom=.24,top=.87,wspace=.43)
    finish(fig,'permission-cache',paper=True)
    # Preserve the unsuccessful first design with all paired observations.
    fig,axes=plt.subplots(1,2,figsize=(7.25,2.25))
    for ax,keys,title in zip(axes,(4096,65536),('(a) 4K keys, 1 worker','(b) 64K keys, 4 workers')):
        observed=[]
        for tier,offset in (('dax',-.10),('dram',.10)):
            for j,mode in enumerate(('uncached','cache4','cache64')):
                r=select('linear',tier,keys,mode);v=r['paired_overhead_pct'];lo,hi=empirical_median_interval(v);x=j+offset
                observed.extend(v)
                ax.scatter([x]*7,v,s=9,color=COLORS[tier],alpha=.35)
                ax.errorbar([x],[r['overhead_pct']],yerr=[[r['overhead_pct']-lo],[hi-r['overhead_pct']]],fmt=MARKERS[tier],
                    color=COLORS[tier],mfc=COLORS[tier] if tier=='dax' else 'white',ms=4,capsize=2,lw=.8,
                    label=LABELS[tier] if j==0 else None)
        ax.set_xticks(range(3),['None','4','64']);ax.set_xlabel('Linear-search permission-cache entries')
        ax.set_ylim(min(0,10*math.floor(min(observed)/10)),10*math.ceil(max(observed)/10))
        ax.set_title(title,loc='left');ax.axhline(0,color='#555555',ls='--',lw=.7);tidy(ax)
    axes[0].set_ylabel('Check overhead vs. off (%)');axes[0].legend(frameon=False,fontsize=8)
    fig.subplots_adjust(left=.09,right=.98,bottom=.25,top=.88,wspace=.25)
    finish(fig,'permission-cache-linear')
    fig,ax=plt.subplots(figsize=(3.5,2.25));observed=[]
    for tier,offset in (('dax',-.10),('dram',.10)):
        for j,mode in enumerate(('uncached','cache65536')):
            r=select('set8-large',tier,65536,mode);v=r['paired_overhead_pct'];lo,hi=empirical_median_interval(v);x=j+offset
            observed.extend(v);ax.scatter([x]*7,v,s=9,color=COLORS[tier],alpha=.35)
            ax.errorbar([x],[r['overhead_pct']],yerr=[[r['overhead_pct']-lo],[hi-r['overhead_pct']]],fmt=MARKERS[tier],
                color=COLORS[tier],mfc=COLORS[tier] if tier=='dax' else 'white',ms=4,capsize=2,lw=.8,
                label=LABELS[tier] if j==0 else None)
    ax.set_xticks(range(2),['None','64K']);ax.set_xlim(-.45,1.5)
    ax.set_ylim(min(0,10*math.floor(min(observed)/10)),10*math.ceil(max(observed)/10))
    ax.set_xlabel('Permission-cache entries');ax.set_ylabel('Check overhead vs. off (%)')
    ax.set_title('64K keys, 4 workers: larger-cache follow-up',loc='left')
    ax.axhline(0,color='#555555',ls='--',lw=.7);tidy(ax);ax.legend(frameon=False,fontsize=8,loc='upper right')
    fig.subplots_adjust(left=.17,right=.98,bottom=.24,top=.86)
    finish(fig,'permission-cache-large')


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
    # Architectural-model results are source-pinned separately from all native
    # hardware and RTL cohorts. They contribute no performance samples.
    transport = read('results/keyed-transport-20261017/report.json')
    assert transport['passed'] and transport['tests'] == len(transport['cases']) == 37
    assert not transport['native_hardware_measured'] and not transport['rtl_simulated']
    assert transport['transport_authentication_assumed']
    assert len(transport['negative_controls']) == 8
    assert all(control['detected'] for control in transport['negative_controls'])
    for name, expected in transport['source_sha256'].items():
        read(name, 'text')
        assert USED[name] == expected
    for name, expected in transport['artifacts_sha256'].items():
        path = 'results/keyed-transport-20261017/' + name
        read(path, 'text')
        assert USED[path] == expected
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
    cache_audit=read('results/optimization-20261013/independent-audit.json')
    assert cache_audit['passed']
    for path,sha in cache_audit['source_sha256'].items():
        read(path);assert USED[path]==sha
    write_csv('qwen-cache.csv',cache_audit['samples'])
    write_csv('qwen.csv',qwen);draw_qwen(qwen,cache_audit)
    selected=cache_audit['configurations'][-1]
    macros={'QwenCachedRate':selected['medians']['dax']['decode_tokens_s'],
        'QwenCachedSpeedup':selected['speedup_over_original_fp32'],
        'QwenCachedTTFT':selected['medians']['dax']['ttft_ms']/1000,
        'QwenCachedLoop':selected['medians']['dax']['total_seconds'],
        'QwenCacheResident':selected['selected_mib'],
        'QwenCachedLoopSpeedup':selected['loop_speedup_over_original_fp32']}
    (PAPER/'cache-results.tex').write_text('% Generated from audited cache measurements.\n'+''.join(
        '\\newcommand{\\'+k+'}{'+f'{v:.2f}'+'}\n' for k,v in macros.items()))
    permissions=read('results/permission-cache-20261013/independent-audit.json')
    assert permissions['passed'] and permissions['positive_allocator_tests']==16 and permissions['detected_software_mutations']==3
    assert permissions['current_allocator_tests']==10 and permissions['current_detected_mutations']==4
    for path,sha in permissions['source_sha256'].items():
        read(path,'json' if path.endswith('.json') else 'text');assert USED[path]==sha
    write_csv('permission-cache-summary.csv',permissions['summaries'])
    write_csv('permission-cache.csv',[dict(r,cohort=c) for c in ('linear','set8','set8-large')
        for r in read(f'results/permission-cache-20261013/{c}/matrix/measurements.json')])
    draw_permission_cache(permissions)
    pr={(r['keys'],r['mode']):r for r in permissions['summaries'] if r['cohort']=='set8' and r['backend']=='dax'}
    macros={'PermSmallUncached':pr[4096,'uncached']['overhead_pct'],
        'PermSmallCached':pr[4096,'cache16384']['overhead_pct'],
        'PermSmallSpeedup':pr[4096,'cache16384']['speedup_vs_uncached'],
        'PermSmallHit':100*pr[4096,'cache16384']['hit_rate'],
        'PermLargeUncached':pr[65536,'uncached']['overhead_pct'],
        'PermLargeCached':pr[65536,'cache16384']['overhead_pct'],
        'PermLargeHit':100*pr[65536,'cache16384']['hit_rate']}
    followup={r['mode']:r for r in permissions['summaries'] if r['cohort']=='set8-large' and r['backend']=='dax'}
    macros.update(PermFollowupUncached=followup['uncached']['overhead_pct'],
        PermFollowupCached=followup['cache65536']['overhead_pct'],
        PermFollowupSpeedup=followup['cache65536']['speedup_vs_uncached'],
        PermFollowupHit=100*followup['cache65536']['hit_rate'])
    rtl_cache=read('results/permission-cache-20261013/rtl/independent-audit.json')
    assert rtl_cache['passed'] and rtl_cache['current_rtl_matches_reports']
    for path,sha in rtl_cache['source_sha256'].items():
        read(path);assert USED[path]==sha
    timing=read('results/permission-cache-20261013/rtl/timing/characterization.json')
    assert timing['evidence_validated'] and timing['final_pair_timing_met']
    fits={r['name']:r for r in timing['runs']}
    timing_macros={'PermCacheSetup':fits['cache4-v2']['worst_slack_ns']['setup'],
        'PermNoCacheSetup':fits['cache0-v2']['worst_slack_ns']['setup'],
        'PermFirstCacheSetup':fits['cache4']['worst_slack_ns']['setup']}
    (PAPER/'permission-results.tex').write_text('% Generated from matched permission-cache runs.\n'+''.join(
        '\\newcommand{\\'+k+'}{'+f'{v:.2f}'+'}\n' for k,v in macros.items())+''.join(
        '\\newcommand{\\'+k+'}{'+f'{v:.3f}'+'}\n' for k,v in timing_macros.items()))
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
        cold_read_samples=24,qwen_samples=12,qwen_cache_samples=30,permission_cache_samples=266,predecessor_profiles=336,
        permission_cache_rtl_current_sources=True,permission_cache_450mhz_shell_timing=True,
        interval_method='Exact empirical bootstrap percentiles for median of seven paired ratios; independently reproduced seeded 10000-draw tier median-ratio intervals.',
        source_sha256=USED,layout_checks=LAYOUT_CHECKS,remaining=['Variable CPU frequency and shared host','Exploratory intervals, no multiplicity correction','Three Qwen repetitions, noninterleaved storage configurations','No hardware CEU on/off or deployed read-window result','No whole-system hostile-process security or physical multi-host claim','All plot PDFs require visual QA in the final paper'],
        submission_ready=False))
    # New local/simulation candidates remain a separately audited evidence layer.
    from export_shared import main as export_shared
    export_shared()
    # Later native hardware uses its own boot, binaries and paired controls.
    # It does not change the denominators of the historical cohorts above.
    from export_shared_hardware import main as export_shared_hardware
    export_shared_hardware()
    from export_capacity import main as export_capacity
    export_capacity()
    # Same-boot LAM + CXL sharing is a separate UC-window performance cohort.
    from export_lam_workloads import main as export_lam_workloads
    export_lam_workloads()
    hardware = read('results/hardware-20261015/workload-audit.json')
    assert hardware['passed'] and hardware['hardware_measured']
    summary = json.loads((OUT/'audit.json').read_text())
    # Preserve dated catalog audits as history, rather than silently dropping
    # them whenever this generated aggregate is rebuilt.
    summary.update(read('papereval/catalog-history.json'))
    summary['source_sha256'] = USED
    summary['shared_hardware_20261015'] = dict(tigon_jobs=hardware['tigon']['cases'],
        hybrid_jobs=hardware['hybrid']['cases'], allocator_samples=hardware['allocator']['performance_samples'],
        application_contract_cases=hardware['contracts']['cases'],
        audit='results/hardware-20261015/workload-audit.json',
        scope='Separate hardware cohort; SAT/CEU on in all modes; authorization-batch RTL is not deployed.')
    summary['capacity_hardware_20261016'] = dict(
        audit='results/capacity-20261015/hardware/audit.json',capacity_bytes=2**35,
        hybrid_cases=5,tigon_capacity_contracts=1,memory_kernel_samples=30,
        scope='Separate capacity/correctness cohort; no new workload slowdown or per-object hardware policy claim.')
    summary['keyed_transport_model_20261017'] = dict(
        tests=transport['tests'], negative_controls=len(transport['negative_controls']),
        report='results/keyed-transport-20261017/report.json', native_hardware_measured=False,
        scope=transport['scope'])
    lam = read('results/lam-workloads-20261022/audit.json')
    assert lam['passed'] and lam['accepted_jobs'] == 800
    summary['lam_workloads_20261022'] = dict(
        jobs=lam['accepted_jobs'], configurations=lam['configurations'],
        repetitions=lam['repetitions'], cxl_jobs=lam['cxl_jobs'],
        audit='results/lam-workloads-20261022/audit.json',
        report='papereval/lam-workloads/report.json',
        cxl_only_report='papereval/lam-cxl-only/report.json', scope=lam['scope'])
    # Compact runtime and immutable CSR cache use new, matched controls.
    # Their 800 jobs do not replace or pool with the October 22 samples.
    compact = read('papereval/allocator-gapbs/report.json')
    assert compact['passed'] and compact['jobs'] == 800 and compact['native_cxl_jobs'] == 400
    from export_allocator_gapbs import main as export_allocator_gapbs
    export_allocator_gapbs()
    summary['allocator_gapbs_20261024'] = dict(
        jobs=compact['jobs'], cxl_jobs=compact['native_cxl_jobs'],
        graph_configurations=compact['graph_configurations'], repetitions=compact['repetitions'],
        variants=compact['variants'], native_allocator_runs=compact['native_allocator_runs'],
        report='papereval/allocator-gapbs/report.json', scope=compact['scope'])
    workload = read('papereval/workload-optimization/report.json')
    assert workload['passed'] and workload['jobs'] == 840 and workload['native_cxl_jobs'] == 420
    from export_workload_optimization import main as export_workload_optimization
    export_workload_optimization()
    summary['workload_optimization_20261024'] = dict(
        jobs=workload['jobs'], cxl_jobs=workload['native_cxl_jobs'],
        configurations=workload['configurations'], repetitions=workload['repetitions'],
        controls=workload['controls'], semantic_mutations=workload['semantic_mutations'],
        extra_mutations=workload['extra_mutations'], report='papereval/workload-optimization/report.json',
        scope=workload['scope'])
    summary['source_sha256'] = USED
    write_json('audit.json', summary)
    print(f'Recomputed {len(records)+len(k7)} cohort/configurations; wrote {len(list(FIG.glob("*.pdf")))} PDFs. No hardware accessed.')


if __name__=='__main__':
    main()
