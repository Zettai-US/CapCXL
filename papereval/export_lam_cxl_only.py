#!/usr/bin/env python3
"""Replay only the native CXL LAM-on/off pairs; no hardware access."""
import argparse
import csv
import hashlib
import json
import math
import statistics as st
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / 'results/lam-workloads-20261022'
ORDER = ['libpgas', 'gapbs', 'memcached-pgas', 'arvm', 'tigon']
TITLES = {'libpgas': 'libpgas GET/PUT', 'gapbs': 'Splash GAPBS',
          'memcached-pgas': 'Memcached PGAS GET/INCR',
          'arvm': 'Damer Store/DSec', 'tigon': 'Tigon shared index + TwoPL'}


def read(path):
    return json.loads(path.read_text())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def label(row):
    c = row['config']; f = row['family']
    size = lambda n: f'{n // 1024} KiB' if n >= 1024 else f'{n} B'
    if f == 'libpgas':
        return c['operation'].upper() + ' / ' + size(c['object_bytes'])
    if f == 'gapbs':
        return c['algorithm'].upper() + f' / {c["nodes"] // 1024}K vertices'
    if f == 'arvm':
        return c['kind'] + ' / ' + size(c['capacity'])
    return f'{c["keys"]} keys / {c["read_pct"]}% ' + ('GET' if f == 'memcached-pgas' else 'read')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'papereval/lam-cxl-only')
    out = parser.parse_args().output
    out.mkdir(parents=True, exist_ok=True)
    audit = read(EVIDENCE / 'audit.json')
    assert audit['passed'] and audit['accepted_jobs'] == 800 and audit['cxl_jobs'] == 400
    manifest = dict(line.split('  ', 1)[::-1] for line in (EVIDENCE / 'SHA256SUMS').read_text().splitlines())
    inputs = ['matrix/results.json', 'matrix/result.json', 'analysis/report.json', 'analysis/paired-ratios.csv']
    for name in inputs:
        assert sha(EVIDENCE / name) == manifest[name], name
    status = read(EVIDENCE / 'matrix/result.json')
    assert status['passed'] and status['repetitions'] == 5 and status['boot_id'] == audit['boot_id']
    rows = read(EVIDENCE / 'matrix/results.json')
    groups = {}
    for row in rows:
        job = row['job']
        if job['mode'] not in ('cxl-off', 'cxl-on'):
            continue
        result = row['result']; name = 'matrix/' + row['label'] + '.log'
        assert sha(EVIDENCE / name) == manifest[name]
        entries = [json.loads(line.removeprefix('LAM_WORKLOAD_RESULT ')) for line in
                   (EVIDENCE / name).read_text().splitlines() if line.startswith('LAM_WORKLOAD_RESULT ')]
        assert entries == [result] and result['passed'] and result['backend'] == 'cxl'
        assert result['lam_enabled'] == (job['mode'] == 'cxl-on')
        assert result['pregrant_denied'] and result['revoked_fault'] and row['aer_unchanged']
        assert row['window_refcnt_after'] == 0 and result['owner_pid'] != result['recipient_pid']
        key = job['family'], job['label'], job['rep'], job['mode']
        assert key not in groups
        groups[key] = result
    assert len(groups) == 400
    previous = read(EVIDENCE / 'analysis/report.json')
    pairs = []; configurations = []
    for entry in previous['configurations_detail']:
        family = entry['family']; name = entry['configuration']; current = []
        for rep in range(5):
            off = groups[family, name, rep, 'cxl-off']; on = groups[family, name, rep, 'cxl-on']
            assert off['config'] == on['config'] == entry['config']
            assert off['operations'] == on['operations'] > 0
            ratio = on['wall_ns'] / off['wall_ns']
            pair = dict(family=family, configuration=name, rep=rep,
                        cxl_ms=off['wall_ns'] / 1e6, cxl_lam_ms=on['wall_ns'] / 1e6,
                        cxl_ops_s=off['operations'] * 1e9 / off['wall_ns'],
                        cxl_lam_ops_s=on['operations'] * 1e9 / on['wall_ns'],
                        time_ratio=ratio, time_overhead_pct=100 * (ratio - 1),
                        throughput_ratio=1 / ratio, throughput_change_pct=100 * (1 / ratio - 1))
            current.append(pair); pairs.append(pair)
        assert [x['time_overhead_pct'] for x in current] == entry['lam_cxl_pct']['samples']
        row = dict(family=family, configuration=name, label=label(entry),
                   repetitions=5, operations=off['operations'],
                   throughput_unit='graph runs/s' if family == 'gapbs' else 'operations/s')
        for metric in ('cxl_ms', 'cxl_lam_ms', 'cxl_ops_s', 'cxl_lam_ops_s', 'time_ratio',
                       'time_overhead_pct', 'throughput_ratio', 'throughput_change_pct'):
            row[metric + '_median'] = st.median(x[metric] for x in current)
        row.update(time_ratio_min=min(x['time_ratio'] for x in current),
                   time_ratio_max=max(x['time_ratio'] for x in current))
        assert row['cxl_ms_median'] == entry['modes']['cxl-off']['wall_ms_median']
        assert row['cxl_lam_ms_median'] == entry['modes']['cxl-on']['wall_ms_median']
        configurations.append(row)
    assert len(configurations) == 40 and len(pairs) == 200
    details = {(x['family'],x['configuration']):x['config'] for x in previous['configurations_detail']}
    def sort_key(row):
        family=row['family']; c=details[family,row['configuration']]
        if family=='libpgas': key=c['object_bytes'],c['operation']
        elif family=='gapbs': key=c['algorithm'],c['nodes']
        elif family=='arvm': key=c['kind'],c['capacity']
        else: key=c['keys'],-c['read_pct']
        return ORDER.index(family),key
    configurations.sort(key=sort_key)
    pairs.sort(key=lambda row:(sort_key(row),row['rep']))
    with (EVIDENCE / 'analysis/paired-ratios.csv').open() as f:
        for old in csv.DictReader(f):
            found = [p for p in pairs if (p['family'], p['configuration'], p['rep']) ==
                     (old['family'], old['configuration'], int(old['rep']))]
            assert len(found) == 1 and found[0]['time_overhead_pct'] == float(old['lam_cxl_pct'])
    families = {}
    for family in ORDER:
        selected = [x for x in configurations if x['family'] == family]
        families[family] = dict(configurations=len(selected),
            time_ratio_config_median_range=[min(x['time_ratio_median'] for x in selected), max(x['time_ratio_median'] for x in selected)],
            overhead_config_median_range_pct=[min(x['time_overhead_pct_median'] for x in selected), max(x['time_overhead_pct_median'] for x in selected)])
    report = dict(passed=True,source_cohort='lam-workloads-20261022',new_hardware_runs=0,
        cxl_jobs=400,paired_comparisons=200,configurations=40,repetitions=5,
        baseline='Native UC CXL, LAM off; same SAT/CEU, grants and application checks as LAM on.',
        metric='Per repetition T(CXL+LAM)/T(CXL); summarize five paired ratios by median. Values above 1 are slower.',
        timing=previous['timing'],scope=previous['scope'],
        uncertainty='Observed min/max and all five samples, not confidence intervals. Negative deltas do not establish speedups.',
        families=families,source_sha256={name:sha(EVIDENCE / name) for name in inputs},
        exporter_sha256=sha(Path(__file__)))
    (out / 'report.json').write_text(json.dumps(report,indent=2)+'\n')
    for name,data in [('configurations.csv',configurations),('pairs.csv',pairs)]:
        with (out / name).open('w',newline='') as f:
            writer=csv.DictWriter(f,fieldnames=list(data[0]));writer.writeheader();writer.writerows(data)
    lines=['CXL + LAM versus CXL: same native memory path','============================================',
           '400 existing native jobs; 40 configurations; five paired repeats. No new hardware run.',
           report['baseline'], report['metric'], '',
           'Family                  Configs   CXL baseline   CXL+LAM normalized time    LAM overhead']
    for family,values in families.items():
        low,high=values['time_ratio_config_median_range'];a,b=values['overhead_config_median_range_pct']
        lines.append(f'{family:24s}{values["configurations"]:5d}       1.000       {low:.4f} .. {high:.4f}          {a:+.2f}% .. {b:+.2f}%')
    lines += ['', 'Ranges span configuration medians; not confidence intervals or pooled workload averages.',
              report['uncertainty'], '',
              'configurations.csv: all 40 configurations, absolute median two-worker times (ms),',
              'combined throughput and paired time/throughput ratios. GAPBS uses graph runs/s.',
              'Median paired ratios need not equal the ratio of separately reported median times.',
              'pairs.csv: all 200 pairs, including per-pair time and throughput changes.',
              'comparison.pdf/svg/png: every configuration and all five pairs; shared axis.',
              'LAM is a local handle; keys use grant/import. No hardware CEU-ablation claim.',
              'Reproduce from repo root: python3 papereval/export_lam_cxl_only.py']
    (out/'README.txt').write_text('\n'.join(lines)+'\n')
    plot(out,configurations,pairs)
    print('\n'.join(lines[:14]))


def plot(out,configurations,pairs):
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from matplotlib import font_manager
    for path in Path('/usr/share/fonts/truetype/liberation').glob('LiberationSerif-*.ttf'):
        font_manager.fontManager.addfont(str(path))
    assert any(f.name=='Liberation Serif' for f in font_manager.fontManager.ttflist)
    plt.rcParams.update({'font.family':'Liberation Serif','font.size':9,'pdf.fonttype':42,
        'svg.fonttype':'none','svg.hashsalt':'capcxl-cxl-lam-only','axes.spines.top':False,'axes.spines.right':False})
    fig,axes=plt.subplots(5,1,figsize=(7.2,10.3),sharex=True,gridspec_kw={'height_ratios':[6,10,8,8,8]})
    low=math.floor(min(x['time_ratio'] for x in pairs)*20)/20
    high=math.ceil(max(x['time_ratio'] for x in pairs)*20)/20
    for ax,family in zip(axes,ORDER):
        selected=[x for x in configurations if x['family']==family]
        for i,row in enumerate(selected):
            values=[p['time_ratio'] for p in pairs if p['family']==family and p['configuration']==row['configuration']]
            ax.plot([min(values),max(values)],[i,i],color='#34699a',lw=.8)
            ax.scatter(values,[i-.12+j*.06 for j in range(5)],s=9,color='#34699a',alpha=.55)
            ax.scatter(row['time_ratio_median'],i,s=23,marker='D',facecolor='white',edgecolor='#222222',zorder=3)
            ax.text(1.025,i,f'{row["time_overhead_pct_median"]:+.2f}%',transform=ax.get_yaxis_transform(),va='center',fontsize=8)
        ax.set_yticks(range(len(selected)),[r['label'] for r in selected]);ax.invert_yaxis()
        ax.set_title(TITLES[family],loc='left',fontsize=10)
        ax.axvline(1,color='#333333',ls='--',lw=.8);ax.grid(axis='x',color='#dddddd',lw=.4)
        ax.set_xlim(low,high);ax.tick_params(labelsize=8.5);ax.set_axisbelow(True)
    axes[-1].set_xlabel('Timed-span ratio: CXL + LAM / CXL (CXL = 1; lower is faster)')
    fig.suptitle('CXL + LAM versus CXL: two-process sharing',y=.99,fontsize=13)
    fig.text(.89,.947,'Median\noverhead',fontsize=8,ha='left')
    fig.text(.02,.015,'Open diamonds: paired medians; dots/ranges: all five pairs and observed min–max.\nSame UC CXL, SAT/CEU and application checks. Ranges are not confidence intervals.',fontsize=8)
    fig.subplots_adjust(left=.27,right=.87,top=.93,bottom=.09,hspace=.48)
    for suffix in ('pdf','svg','png'):
        metadata={'CreationDate':None,'ModDate':None} if suffix=='pdf' else {'Date':None} if suffix=='svg' else {'Software':'CapCXL CXL-only comparison'}
        fig.savefig(out/('comparison.'+suffix),dpi=160,metadata=metadata)
    plt.close(fig)


if __name__=='__main__':
    main()
