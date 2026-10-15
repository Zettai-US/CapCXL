#!/usr/bin/env python3
"""Vector figures for the separately audited October 15 hardware cohort."""
import csv
import hashlib
import json
import math
from pathlib import Path
import statistics

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.lines import Line2D
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT/'results/hardware-20261015'
OUT = ROOT/'papereval'
for f in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):
    font_manager.fontManager.addfont(str(f))
plt.rcParams.update({'font.family': 'serif', 'font.serif': ['Liberation Serif'],
    'font.size': 8.25, 'axes.labelsize': 8.25, 'axes.titlesize': 8.25,
    'xtick.labelsize': 8.25, 'ytick.labelsize': 8.25, 'legend.fontsize': 8.25,
    'pdf.fonttype': 42, 'svg.fonttype': 'none', 'svg.hashsalt': 'capcxl-hardware-20261015',
    'axes.spines.top': False, 'axes.spines.right': False, 'axes.linewidth': .6,
    'lines.linewidth': 1, 'lines.markersize': 4, 'axes.axisbelow': True})
BLUE, GOLD, GRAY = '#326A9D', '#AD701C', '#777777'
plt.rcParams.update({k: 'black' for k in ('text.color', 'axes.labelcolor', 'xtick.color', 'ytick.color')})


def read(path):
    return json.loads(path.read_text())


def table(name, rows):
    fields = list(dict.fromkeys(k for row in rows for k in row))
    with (OUT/'data'/name).open('w') as f:
        w = csv.DictWriter(f, fields, lineterminator='\n')
        w.writeheader()
        for row in rows:
            w.writerow({k: json.dumps(v, sort_keys=True) if isinstance(v, (list, dict)) else v
                        for k, v in row.items()})


def save(fig, name):
    for ext in ('pdf', 'svg'):
        metadata = {'Creator': 'CapCXL audited hardware export'}
        metadata.update({'CreationDate': None, 'ModDate': None} if ext == 'pdf' else {'Date': None})
        fig.savefig(OUT/'figures'/(name+'.'+ext), metadata=metadata)
    plt.close(fig)


def draw_packing(tigon):
    # Packing: isolate fixed directory and resized directory effects.
    index = {((r['keys'], r['workers']), r['rep'], r['backend'], r['fused'], r['compact_directory']): r
             for r in tigon}
    fig, axes = plt.subplots(1, 3, figsize=(7.25, 3.25))
    fig.subplots_adjust(left=.08, right=.985, bottom=.36, top=.83, wspace=.45)
    selected = [index[(65536, 4), 0, 'dax', fused, compact] for compact, fused in ((0, 0), (0, 1), (1, 0), (1, 1))]
    directory = np.array([r['storage']['reserved_header_directory_bytes']/2**20 for r in selected])
    heap = np.array([(r['storage']['heap_used_bytes']-r['storage']['requested_live_bytes']
                      +8*r['storage']['pairs'])/2**20 for r in selected])
    axes[0].bar(range(4), directory, .62, color=GRAY, label='Directory')
    axes[0].bar(range(4), heap, .62, bottom=directory, color=BLUE, hatch='//', edgecolor='white', lw=.3, label='Block overhead')
    axes[0].set_xticks(range(4), ['Sep.\nfixed', 'Pair\nfixed', 'Sep.\nresized', 'Pair\nresized'])
    axes[0].set_ylabel('Allocator metadata (MiB)')
    axes[0].set_title('(a) 64K keys, CXL')
    axes[0].set_ylim(0, max(directory+heap)*1.12)
    keys = [(4096, 1), (65536, 4)]
    n = len({r['rep'] for r in tigon})
    for compact, color, hatch, label in ((0, GRAY, '', 'Fixed directory'), (1, BLUE, '//', 'Resized directory')):
        med, lo, hi = [], [], []
        for kw in keys:
            values = [index[kw, rep, 'dax', 1, compact]['throughput']/index[kw, rep, 'dax', 0, compact]['throughput']
                      for rep in range(n)]
            center = statistics.median(values)
            med.append(center); lo.append(center-min(values)); hi.append(max(values)-center)
        axes[1].bar(np.arange(2)+(compact-.5)*.30, med, .29, yerr=[lo, hi],
                    color=color, hatch=hatch, edgecolor='white', lw=.3, capsize=2, label=label)
    axes[1].axhline(1, color='black', lw=.7)
    axes[1].set_xticks(range(2), ['4K / 1 worker', '64K / 4 workers'])
    axes[1].set_ylabel('Paired / separate throughput')
    axes[1].set_title('(b) Packing speedup, CXL')
    for i, (fused, compact, color, hatch) in enumerate(((0, 0, GRAY, ''), (1, 0, BLUE, ''), (0, 1, GRAY, '//'), (1, 1, BLUE, '//'))):
        med, lo, hi = [], [], []
        for kw in keys:
            values = [index[kw, rep, 'dax', fused, compact]['slowdown_vs_matched_dram'] for rep in range(n)]
            center = statistics.median(values)
            med.append(center); lo.append(center-min(values)); hi.append(max(values)-center)
        axes[2].bar(np.arange(2)+(i-1.5)*.19, med, .18, yerr=[lo, hi],
                    color=color, hatch=hatch, edgecolor='white', lw=.3, capsize=1.5,
                    label=('Paired' if fused else 'Separate')+(' / resized' if compact else ' / fixed'))
    axes[2].axhline(1, color='black', lw=.7)
    axes[2].set_xticks(range(2), ['4K / 1 worker', '64K / 4 workers'])
    axes[2].set_ylabel('Matched DRAM / CXL throughput')
    axes[2].set_title('(c) Memory slowdown')
    for ax in axes:
        ax.grid(axis='y', alpha=.2)
        ax.legend(loc='upper center', bbox_to_anchor=(.5, -.28), frameon=False,
                  ncol=1, fontsize=8.25, handlelength=1.5, labelspacing=.2, borderaxespad=0)
    fig.suptitle('Hardware Tigon: packing and directory capacity are separate ablations', y=.985, fontsize=9)
    fig.text(.08, .015, '95% reads; checks on; median and min–max of 7 pairs. Metadata excludes payload, application metadata and host map.', fontsize=8.25)
    save(fig, 'shared-hardware-packing')

def main():
    audit = read(DATA/'workload-audit.json')
    assert audit['passed'] and audit['hardware_measured']
    for name, digest in audit['data_sha256'].items():
        assert hashlib.sha256((DATA/name).read_bytes()).hexdigest() == digest, name
    tigon = read(DATA/'workloads/tigon/measurements.json')
    hybrid = read(DATA/'workloads/hybrid/measurements.json')
    assert len(tigon) == audit['tigon']['cases'] and len(hybrid) == audit['hybrid']['cases']
    table('shared-hardware-tigon.csv', tigon)
    table('shared-hardware-hybrid.csv', hybrid)
    table('shared-hardware-hybrid-summary.csv', audit['hybrid']['summary'])
    # Keep the manuscript's hardware claims bound to the audited observations.
    groups = {}
    for hot, name in ((0, 'Uniform'), (90, 'Skew')):
        for placement, policy in (('tier', 'Tier'), ('cache', 'Private')):
            selected = [r for r in audit['hybrid']['summary'] if r['hot_percent'] == hot
                        and r['placement'] == placement and r['dram_percent'] == 50]
            assert len(selected) == 9
            prefix = 'Shared'+policy+name
            groups[prefix+'Min'] = f'{min(r["median"] for r in selected):.2f}'
            groups[prefix+'Max'] = f'{max(r["median"] for r in selected):.2f}'
            groups[prefix+'MedianPass'] = str(sum(r['median_below_1_2'] for r in selected))
            groups[prefix+'AllPass'] = str(sum(r['every_observation_below_1_2'] for r in selected))
    (ROOT/'paper/challenges-20261013/shared-hardware-results.tex').write_text(
        '% Generated from results/hardware-20261015/workload-audit.json.\n'+''.join(
            '\\newcommand{\\'+k+'}{'+v+'}\n' for k, v in groups.items()))

    # Placement: paired medians, with every sample retained in CSV and min/max bars.
    modes = [('cache', 0, GRAY, 'x', '-', 'Full CXL'),
             ('cache', 25, BLUE, 'o', '--', 'Private cache 25%'),
             ('cache', 50, BLUE, 'o', '-', 'Private cache 50%'),
             ('tier', 25, GOLD, 's', '--', 'Shared hot tier 25%'),
             ('tier', 50, GOLD, 's', '-', 'Shared hot tier 50%')]
    index = {(r['processes'], r['read_percent'], r['hot_percent'], r['placement'], r['dram_percent']): r
             for r in audit['hybrid']['summary']}
    maximum = max(r['maximum'] for r in index.values())
    minimum = min(r['minimum'] for r in index.values())
    logarithmic = maximum > 3
    fig, axes = plt.subplots(2, 3, figsize=(7.25, 4.85), sharex=True, sharey=True)
    fig.subplots_adjust(left=.085, right=.985, bottom=.105, top=.79, wspace=.19, hspace=.34)
    for row, hot in enumerate((0, 90)):
        for col, readpct in enumerate((100, 95, 50)):
            ax = axes[row, col]
            for placement, percent, color, marker, style, label in modes:
                selected = [index[p, readpct, hot, placement, percent] for p in (2, 4, 8)]
                y = np.array([r['median'] for r in selected])
                err = np.array([[r['median']-r['minimum'] for r in selected],
                                [r['maximum']-r['median'] for r in selected]])
                ax.errorbar(range(3), y, yerr=err, color=color, marker=marker, ls=style,
                            mfc='white' if percent == 25 else color, capsize=2, elinewidth=.7)
            ax.axhline(1, color='#b0b0b0', lw=.6)
            ax.axhline(1.2, color='#333333', lw=.8, ls=':')
            ax.set_title(f'({chr(97+row*3+col)}) {readpct}% reads, '+('uniform' if hot == 0 else 'skewed'))
            ax.set_xticks(range(3), ['2', '4', '8'])
            ax.set_xlim(-.16, 2.16)
            ax.grid(axis='y', alpha=.2)
            if logarithmic:
                ax.set_yscale('log', base=2)
                high = 2**math.ceil(math.log2(maximum*1.12))
                low = min(.75, minimum*.9)
                ax.set_ylim(low, high)
                ticks = [2**i for i in range(math.floor(math.log2(low)), math.ceil(math.log2(high))+1)
                         if low <= 2**i <= high]
                ax.set_yticks(ticks, [f'{x:g}' for x in ticks])
            else:
                ax.set_ylim(max(0, min(.75, minimum*.9)), max(1.35, maximum*1.12))
            if row == 1:
                ax.set_xlabel('Processes')
            if col == 0:
                ax.set_ylabel('Time / matched pure DRAM')
    handles = [Line2D([], [], color=c, marker=mark, ls=style,
                     mfc='white' if pct == 25 else c, label=label)
               for _, pct, c, mark, style, label in modes]
    handles.append(Line2D([], [], color='#333333', lw=.8, ls=':', label='1.2× target'))
    fig.legend(handles=handles, loc='upper center', bbox_to_anchor=(.53, .95), ncol=3,
               frameon=False, columnspacing=1.5, handlelength=2.6)
    fig.suptitle('Hardware: shared-object placement with a bounded DRAM budget', y=.985, fontsize=9)
    fig.text(.085, .015, '256 MiB payload; 200K operations/process; median and min–max of 7 paired runs.', fontsize=8.25)
    save(fig, 'shared-hardware-placement')

    draw_packing(tigon)
    (OUT/'shared-hardware-audit.json').write_text(json.dumps(dict(passed=True,
        evidence_root='results/hardware-20261015',
        evidence_audit_sha256=hashlib.sha256((DATA/'workload-audit.json').read_bytes()).hexdigest(),
        source_sha256=audit['data_sha256'], tigon_cases=len(tigon), hybrid_cases=len(hybrid),
        scope='October 15 hardware cohort; figures retain all measured configurations and min/max of paired ratios.'), indent=2)+'\n')
    print('SHARED_HARDWARE_FIGURES_EXPORTED')


if __name__ == '__main__':
    main()
