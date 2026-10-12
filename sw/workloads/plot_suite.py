#!/usr/bin/env python3
"""Export every audited configuration as publication-editable PDF/SVG figures.

Chart contract: compare application-check cost and memory-tier cost per exact
configuration, without pooling different enforcement models. Faceted dot and
interval charts use every backend/configuration row (7 pairs each), with
95% exploratory bootstrap intervals. Static Matplotlib is the renderer for
the user's paper artifacts. Blue filled circles vs gold open squares retain
distinction in grayscale. CSV/JSON remain the source for exact lookup. No
brand mark is added to this third-party project's figures.
"""
import argparse
import json
import math
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from matplotlib.ticker import FixedLocator, FuncFormatter, NullLocator

NAMES = {
    'libpgas': 'libpgas get / put / atomic',
    'splash-gapbs': 'Splash GAPBS: CSR borrow checks',
    'splash-memcached-pgas': 'Splash memcached: in-process PGAS engine',
    'damer-arvm': 'Damer arVM: sharing API, full DSec lifecycle',
    'tigon-ycsb': 'Tigon YCSB: object checks including cache hits',
}
BLUE, GOLD, INK = '#2563eb', '#b8860b', '#292929'


def label(family, c):
    if family == 'libpgas':
        operation = {'put': 'put (fixed value)', 'put-change': 'put (new value)'}.get(c['operation'], c['operation'])
        return f"{operation} · {c['bytes']:,} B"
    if family == 'splash-gapbs': return f"{c['algorithm'].upper()} · n={c['nodes']:,} · {c['threads']} worker(s)"
    if family == 'splash-memcached-pgas': return f"{c['value_bytes']:,} B · {c['keys']:,} keys · GET {c['read_pct']}%"
    if family == 'damer-arvm': return f"{c['workload']} · {c['capacity']//1024:,} KiB · {c['workers']} agent(s)"
    return f"{c['keys']:,} keys · read {c['read_pct']}% · {c['workers']} worker(s)"


def plot(report, output):
    assert report['complete'] and report['repetitions'] >= 5
    output.mkdir(parents=True, exist_ok=False)
    plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 10,
                         'axes.labelcolor': INK, 'text.color': INK,
                         'axes.edgecolor': '#999999', 'pdf.fonttype': 42,
                         'svg.fonttype': 'none'})
    with PdfPages(output/'all-configurations.pdf') as pdf:
        for family in NAMES:
            subset = [r for r in report['overhead'] if r['family'] == family]
            if not subset: continue
            configs = list({json.dumps(r['config'], sort_keys=True): r['config'] for r in subset}.values())
            configs.sort(key=lambda c: tuple(c.values()))
            xmin = min(0, min(r['ci95_low_pct'] for r in subset))
            xmax = max(0, max(r['ci95_high_pct'] for r in subset))
            pad = max(1, (xmax-xmin)*.06)
            tier_rows = [r for r in report['memory_tier'] if r['family']==family]
            ratio_min = min(1, min(r['ci95_low'] for r in tier_rows))
            ratio_max = max(1, max(r['ci95_high'] for r in tier_rows))
            assert ratio_min > 0
            # Limit row density while retaining every configuration and interval.
            pages = math.ceil(len(configs)/18)
            for page in range(pages):
                chunk = configs[page*18:(page+1)*18]
                fig, axes = plt.subplots(1, 2, figsize=(14.4, max(4.8, len(chunk)*.39+2.2)),
                                         gridspec_kw={'width_ratios': [1, 1]})
                fig.subplots_adjust(left=.30, right=.975, top=.83, bottom=.25, wspace=.26)
                fig.suptitle(NAMES[family]+(f' ({page+1}/{pages})' if pages>1 else ''),
                             x=.30, y=.975, ha='left', fontsize=14, fontweight='bold')
                fig.text(.30, .917, f"{report['utc_start'][:10]} · {report['repetitions']} paired repetitions per configuration · native hardware CEU enabled throughout",
                         ha='left', fontsize=9)
                axes[0].set_title('Application capability overhead', loc='left', fontsize=11)
                axes[1].set_title('DAX / DRAM inverse-throughput ratio' if family == 'tigon-ycsb'
                                  else 'DAX / DRAM elapsed-time ratio', loc='left', fontsize=11)
                for i, config in enumerate(chunk):
                    for backend, delta, color, marker, fill in [
                            ('dax', -.13, BLUE, 'o', BLUE), ('dram', .13, GOLD, 's', 'white')]:
                        r = next(r for r in subset if r['config']==config and r['backend']==backend)
                        x, lo, hi = r['overhead_pct'], r['ci95_low_pct'], r['ci95_high_pct']
                        assert lo <= x <= hi
                        axes[0].errorbar(x, i+delta, xerr=[[x-lo], [hi-x]], fmt=marker,
                            markersize=4, markerfacecolor=fill, color=color, elinewidth=1.1,
                            capsize=2, label=backend.upper() if i==0 else None)
                    for mode, delta, color, marker, fill in [
                            (0, -.13, GOLD, 's', 'white'), (1, .13, BLUE, 'o', BLUE)]:
                        r = next(r for r in report['memory_tier'] if r['family']==family and r['config']==config and r['app_check']==mode)
                        x, lo, hi = r['dax_over_dram'], r['ci95_low'], r['ci95_high']
                        # Draw intervals directly: percentile intervals can
                        # occasionally exclude the point estimator.
                        axes[1].hlines(i+delta, lo, hi, color=color, linewidth=1.1)
                        axes[1].plot(x, i+delta, marker=marker, markersize=4,
                            markerfacecolor=fill, color=color,
                            label='Checks '+('on' if mode else 'off') if i==0 else None)
                axes[0].axvline(0, color=INK, linestyle='--', linewidth=.8)
                axes[1].axvline(1, color=INK, linestyle='--', linewidth=.8)
                axes[0].set_xlabel('100 × (time on / time off − 1), %')
                axes[1].set_xlabel('Ratio of median times (log scale)')
                axes[1].set_xscale('log')
                axes[0].set_xlim(xmin-pad, xmax+pad)
                axes[1].set_xlim(ratio_min/1.1, ratio_max*1.1)
                lo, hi = axes[1].get_xlim()
                ticks = [unit*10**exponent
                         for exponent in range(math.floor(math.log10(lo)), math.ceil(math.log10(hi))+1)
                         for unit in (1, 1.25, 1.5, 2, 3, 5, 7.5)
                         if lo <= unit*10**exponent <= hi]
                axes[1].xaxis.set_major_locator(FixedLocator(ticks))
                axes[1].xaxis.set_major_formatter(FuncFormatter(lambda value, _: f'{value:g}'))
                axes[1].xaxis.set_minor_locator(NullLocator())
                for ax in axes:
                    ax.set_yticks(range(len(chunk)))
                    ax.set_ylim(len(chunk)-.5, -.5)
                    ax.grid(axis='x', color='#dddddd', linewidth=.5)
                    ax.set_axisbelow(True)
                    ax.spines[['top', 'right']].set_visible(False)
                    ax.legend(loc='upper left', bbox_to_anchor=(0, -.16), ncol=2,
                              frameon=False, fontsize=9)
                axes[0].set_yticklabels([label(family, c) for c in chunk])
                axes[1].set_yticklabels([])
                fig.text(.30, .055,
                    'Intervals: exploratory 95% bootstrap; no multiple-comparison correction. CPU frequency was not fixed.\n'
                    'Source: audited summary.json and measurements.jsonl. These plots do not measure hardware CEU on/off cost.'
                    + ('\nTigon time is inverse reported commit rate, not transaction latency.' if family == 'tigon-ycsb' else ''),
                    fontsize=8, color='#555555')
                stem = f'{family}-{page+1}'
                fig.savefig(output/(stem+'.svg'))
                fig.savefig(output/(stem+'.png'), dpi=160)
                pdf.savefig(fig)
                plt.close(fig)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--summary', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    plot(json.loads(a.summary.read_text()), a.output)
