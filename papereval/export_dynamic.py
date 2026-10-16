#!/usr/bin/env python3
"""Export full-payload diagnostics without inventing a successful CXL arm."""
import csv
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from audit_capcxl_dynamic import audit


def main():
    data = ROOT/'results/dynamic-20261016'
    out = ROOT/'papereval'
    report = audit(data)
    (out/'dynamic-audit.json').write_text(json.dumps(report,indent=2)+'\n')
    samples = []
    for backend,path,complete in [
        ('old-context-CEU',data/'hardware/baseline-failure/capcxl.stdout',False),
        ('ordinary-DRAM',data/'hardware/dram-31g/ordinary-dram.stdout',True)]:
        raw = [json.loads(s) for s in path.read_text().splitlines()]
        for row in raw[1:]:
            sparse = row['kernel'].startswith('cold_dependent')
            samples.append(dict(backend=backend,enclosing_benchmark_passed=complete,
                sample_scope='complete run' if complete else 'validated phase of failed benchmark',
                kernel=row['kernel'],iteration=row['iteration'],working_set_bytes=row['working_set_bytes'],
                elapsed_ns=row['elapsed_ns'],accesses=row['accesses'],cpu=2,numa_node=0,threads=1,
                value=row['elapsed_ns']/row['accesses'] if sparse else row['working_set_bytes']/row['elapsed_ns'],
                metric='mean_ns_per_dependent_load' if sparse else 'useful_GB_s',
                source=str(path.relative_to(ROOT))))
    with (out/'data/dynamic-full-payload.csv').open('w') as f:
        w=csv.DictWriter(f,fieldnames=list(samples[0]),lineterminator='\n');w.writeheader();w.writerows(samples)
    lines = [r'\begin{tabular}{lrr}',r'\toprule',
             r'Kernel & Old CXL attempt$^{\dagger}$ & DRAM\\',r'\midrule']
    for kernel,label in [('cold_scalar_read','Cold read (GB/s)'),
                         ('cached_store_and_writeback','Store/writeback (GB/s)')]:
        old=report['old_image_partial_phases'][kernel]['median']
        dram=report['dram'][kernel]['median_across_runs']
        lines.append(f'{label} & {old:.3f} & {dram:.3f}'+r'\\')
    latency=report['dram']['cold_dependent_loads_with_bounds_check']['median_across_runs']
    lines.extend([f'Dependent load (ns) & unavailable & {latency:.1f}'+r'\\',
                  r'Full benchmark & failed & passed\\',r'\bottomrule',r'\end{tabular}'])
    (out/'data/dynamic-full-payload.tex').write_text('\n'.join(lines)+'\n')
    print('Exported 15 observed samples; failed CXL arm remains explicitly incomplete')


if __name__ == '__main__':
    main()
