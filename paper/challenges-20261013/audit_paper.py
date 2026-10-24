#!/usr/bin/env python3
"""Check the local draft mechanically; venue compliance requires separate review."""
import collections
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import pymupdf


def main():
    root = Path(__file__).resolve().parent
    pdf = root / 'build/main.pdf'
    document = pymupdf.open(pdf)
    source_files = ['main.tex', 'intro.tex', 'background.tex', 'challenge.tex', 'design.tex',
                    'sharing.tex', 'latest-results.tex', 'contract.tex', 'implementation.tex', 'case_study.tex',
                    'verification.tex', 'eval.tex', 'discussion.tex', 'related.tex',
                    'conclusion.tex', 'results.tex', 'cycle-table.tex', 'optimization-results.tex',
                    'evaluation-ranges.tex', 'cache-results.tex', 'permission-results.tex',
                    'shared-hardware-results.tex', 'workload-results.tex']
    source = '\n'.join((root / p).read_text() for p in source_files)
    bib = (root / 'cite.bib').read_text()
    keys = re.findall(r'@\w+\s*\{\s*([^,\s]+)', bib)
    cited = {key.strip() for group in re.findall(r'\\(?:cite|bstctlcite)\{([^}]+)\}', source)
             for key in group.split(',')}
    log = (root / 'build/main.log').read_text()
    bbl = (root / 'build/main.bbl').read_text()
    text = '\n'.join(p.get_text() for p in document)
    ref_pages = [i + 1 for i, p in enumerate(document)
                 if re.search(r'\bREFERENCES\b', re.sub(r'(?<=\w) (?=\w)', '', p.get_text()))
                 or re.search(r'R\s*EFERENCES', p.get_text())]
    separate_references = bool(ref_pages) and bool(re.match(
        r'R\s*EFERENCES\b', document[min(ref_pages) - 1].get_text().strip()))
    body_pages = min(ref_pages) - int(separate_references) if ref_pages else len(document)
    fonts = subprocess.check_output(['pdffonts', str(pdf)], text=True)
    font_rows = fonts.splitlines()[2:]
    # The five trailing pdffonts columns are emb, sub, uni, object, ID.
    embedded = all(row.split()[-5] == 'yes' for row in font_rows)
    bounds = []
    font_sizes = collections.Counter()
    for i, page in enumerate(document):
        for block in page.get_text('dict')['blocks']:
            for line in block.get('lines', []):
                for span in line['spans']:
                    if not span['text'].strip():
                        continue
                    x0, y0, x1, y1 = span['bbox']
                    font_sizes[round(span['size'], 2)] += len(span['text'])
                    # Tolerate font bearings, but detect text outside either
                    # 0.625-inch side margin or beyond the physical page.
                    if x0 < 43 or x1 > 569 or y0 < 0 or y1 > 792:
                        bounds.append({'page': i + 1, 'text': span['text'], 'bbox': span['bbox']})
    checks = {
        'letter_pages': all(abs(p.rect.width - 612) < .1 and abs(p.rect.height - 792) < .1
                            for p in document),
        'exactly_12_total_pages': len(document) == 12,
        'within_provisional_11_body_pages': bool(ref_pages) and body_pages <= 11,
        'references_on_separate_page': separate_references,
        'no_blank_pages': all(len(p.get_text().split()) > 60 for p in document),
        'official_class_unmodified': hashlib.sha256((root / 'IEEEtran.cls').read_bytes()).hexdigest()
            == 'da751920a317ed318b7b5cd7fa585a6cc7d28502d457856382e9be24b10a3bd7',
        'empty_pdf_author': not document.metadata.get('author'),
        'all_fonts_embedded': bool(font_rows) and embedded,
        'no_type3_fonts': not any('Type 3' in row for row in font_rows),
        'no_undefined_citations_or_references': not re.search(r'undefined|multiply defined', log, re.I),
        'no_latex_errors_or_overfull_boxes': not re.search(r'Overfull|! LaTeX Error|Fatal error', log),
        'bibliography_keys_unique': len(keys) == len(set(keys)),
        'all_cited_keys_present': cited <= set(keys),
        'all_active_bibliography_entries_cited': set(keys) <= cited,
        'no_bibliography_et_al': not re.search(r'\bet\s+al\b|\band others\b', bbl),
        'no_repeated_author_dash': '\\BIBdash' not in bbl,
        'no_text_outside_horizontal_margins': not bounds,
        'ai_disclosure_present': 'Use of Generative AI' in source,
        'no_private_hostnames_or_addresses': not re.search(
            r'6787p|192\.168\.|128\.114\.|108\.181\.|/root/|victoryang|@ucsc', text, re.I),
        'incomplete_status_visible': 'hardware evaluation incomplete' in text,
    }
    report = {'mechanical_checks_passed': all(checks.values()), 'checks': checks,
              'pdf_pages': len(document), 'body_pages': body_pages, 'references_start_pages': ref_pages,
              'font_size_character_counts': dict(sorted(font_sizes.items())),
              'out_of_bounds_text': bounds,
              'pdf_sha256': hashlib.sha256(pdf.read_bytes()).hexdigest(),
              'source_sha256': {f: hashlib.sha256((root / f).read_bytes()).hexdigest()
                                for f in source_files + ['cite.bib', 'IEEEtran.cls']},
              'isca_2027_compliance_certified': False,
              'submission_ready': False,
              'open_items': ['ISCA 2027 CFP checked; detailed formatting rules still announced separately', 'Submission ID and author declarations',
                             'Read-window board timing/CDC and hardware measurements; matched CEU ablation', 'Actual external review comments, if any',
                             'Stronger novelty and matched comparative evaluation',
                             'Protected host/key transport and cache acknowledgments are not deployed',
                             'Full-capacity resweep after quarantine; UC and cacheable alias comparison',
                             'Allocation churn, application revocation pause and process-exit cleanup'],
              'scope': 'Mechanical draft checks under provisional 2026 layout; not peer review or scientific validation'}
    (root / 'build/paper-audit.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({k: report[k] for k in ['mechanical_checks_passed', 'checks', 'pdf_pages',
                                           'body_pages', 'references_start_pages', 'submission_ready']}, indent=2))
    return 0 if report['mechanical_checks_passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
