#!/usr/bin/env python3
"""Check exported figure geometry, fonts and coverage; visual review is separate."""
import hashlib
import json
from pathlib import Path
import subprocess
import pymupdf

root = Path(__file__).resolve().parent
records = []
for path in sorted((root/'figures').glob('*.pdf')):
    doc = pymupdf.open(path)
    sizes, outside = [], []
    for i, page in enumerate(doc):
        for block in page.get_text('dict')['blocks']:
            for line in block.get('lines', []):
                for span in line['spans']:
                    if not span['text'].strip():
                        continue
                    sizes.append(span['size'])
                    x0,y0,x1,y1=span['bbox']
                    if x0 < -1 or y0 < -1 or x1 > page.rect.width+1 or y1 > page.rect.height+1:
                        outside.append({'page':i+1,'text':span['text'],'bbox':span['bbox']})
    fonts=subprocess.check_output(['pdffonts',str(path)],text=True).splitlines()[2:]
    checks={'embedded_fonts':bool(fonts) and all(r.split()[-5]=='yes' for r in fonts),
            'no_type3':not any('Type 3' in r for r in fonts),
            'minimum_8pt':bool(sizes) and min(sizes)>=7.95,
            'no_text_clipping':not outside,
            'vector_graphics':all(not p.get_images() for p in doc)}
    records.append({'file':str(path.relative_to(root)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
                    'pages':len(doc),'minimum_font_pt':min(sizes),'checks':checks,'outside':outside})
configs=json.loads((root/'data/configurations.json').read_text())
full=pymupdf.open(root/'figures/all-configurations.pdf')
full_text='\n'.join(p.get_text() for p in full)
coverage=all(full_text.count(r['id'])==1 for r in configs)
latest = json.loads((root.parent/'paper/challenges-20261013/latest-evidence.json').read_text())
latest_figure = root/'figures/eval-lam-sharing.pdf'
latest_ok = (latest['passed'] and latest['configurations'] == 40 and latest['pairs'] == 200
             and latest['figure_sha256'] == hashlib.sha256(latest_figure.read_bytes()).hexdigest())
workload = json.loads((root/'workload-optimization/report.json').read_text())
workload_figure = json.loads((root/'workload-optimization/figure-data.json').read_text())
workload_paper = json.loads((root.parent/'paper/challenges-20261013/workload-evidence.json').read_text())
key = lambda r:(r['family'],r['configuration'],r['mode'],r['variant'])
workload_ok = (workload['passed'] and workload['jobs']==840 and workload['native_cxl_jobs']==420
    and len(workload_figure['points'])==108
    and {key(r):r for r in workload_figure['points']}=={key(r):r for r in workload['comparisons']}
    and workload_figure['report_sha256']==hashlib.sha256((root/'workload-optimization/report.json').read_bytes()).hexdigest()
    and workload_paper['source_report_sha256']==workload_figure['report_sha256']
    and workload_paper['figure_sha256']==hashlib.sha256((root/'figures/workload-optimization-overview.pdf').read_bytes()).hexdigest()
    and all(hashlib.sha256((root/'workload-optimization'/n).read_bytes()).hexdigest()==h for n,h in workload_figure['figure_sha256'].items()))
report={'passed':all(all(r['checks'].values()) for r in records) and coverage and latest_ok and workload_ok,
        'workload_optimization':{'passed':workload_ok,'jobs':840,'native_cxl_jobs':420,'configurations':30,'comparisons_per_backend':54,'scope':workload['scope']},
        'configuration_ids_exactly_once':coverage,
        'latest_lam':{'passed':latest_ok, 'configurations':40, 'paired_comparisons':200,
                      'source':'paper/challenges-20261013/latest-evidence.json',
                      'scope':'Separate latest cohort; historical 101-ID coverage below is unchanged.'},'configuration_count':len(configs),
        'all_configuration_pages':len(full),'figures':records,
        'scope':'Mechanical PDF/font/coverage audit; final-context color and grayscale inspection recorded separately in revision-audit.txt.'}
(root/'figure-audit.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k not in ('figures',)},indent=2))
for r in records:
    if not all(r['checks'].values()):print(r)
raise SystemExit(0 if report['passed'] else 1)
