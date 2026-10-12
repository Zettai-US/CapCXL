#!/usr/bin/env python3
"""Check the 24 repaired FIFO crossings and native CDC findings without waivers.

Consumes output from report_capcxl_spdm_cdc.tcl. This is a focused check, not a
full-board signoff: remaining vendor findings and timing-model status stay open.
"""
import argparse
import json
from pathlib import Path
import re

RULES = {'CDC-50001', 'CDC-50002', 'CDC-50003', 'CDC-50004', 'CDC-50005',
         'CDC-50006', 'CDC-50007', 'CDC-50011', 'CDC-50012',
         'RES-50001', 'RES-50002', 'RES-50003', 'RES-50004'}
NODE_COLUMNS = {'From', 'To', 'Source Nodes', 'Synchronization Nodes',
                'Reset Source', 'Sample Register Being Reset', 'Control Signal'}


def native_rules(path):
    rules, active = {}, None
    for line in path.read_text().splitlines():
        if not line.startswith(';'):
            if line.startswith('Status:'):
                active = None
            continue
        cells = [v.strip() for v in line.split(';')[1:-1]]
        if len(cells) == 5 and re.match(r'^(CDC|RES)-\d+ - ', cells[0]) and cells[2].replace(',', '').isdigit():
            rules[cells[0]] = dict(total=int(cells[2].replace(',', '')),
                                  waived=int(cells[3].replace(',', '')),
                                  columns=None, rows=[])
        elif len(cells) == 1 and cells[0] in rules:
            active = cells[0]
        elif active and len(cells) > 1:
            if rules[active]['columns'] is None:
                rules[active]['columns'] = cells
            else:
                rules[active]['rows'].append(cells)
    return rules


def audit(directory):
    errors, paths, custom = [], [], []
    rules = native_rules(directory / 'native_rules.rpt')
    identifiers = {name.split(' - ')[0] for name in rules}
    if identifiers != RULES:
        errors.append('Native rule set incomplete or unexpected: ' + str(sorted(identifiers ^ RULES)))
    for name, rule in rules.items():
        if len(rule['rows']) != rule['total']:
            errors.append(f'{name}: truncated native details')
        if rule['waived']:
            errors.append(f'{name}: unexpected waivers')
        if name.startswith('CDC-50007') and rule['total']:
            errors.append('FIFO synchronizer buses still have insufficient constraints')
        indices = [i for i, col in enumerate(rule['columns'] or []) if col in NODE_COLUMNS]
        for row in rule['rows']:
            for i in indices:
                # The report may abbreviate a multi-source list. Classify only
                # explicitly named endpoints, never clock names or hidden fan-in.
                for node in row[i].split():
                    if node.startswith('u_capcxl|') and not node.startswith(('u_capcxl|u_cxl_ip|', 'u_capcxl|u_emif|')):
                        custom.append(dict(rule=name, endpoint=node))
    if custom:
        errors.append(f'{len(custom)} explicitly reported custom-logic high-severity endpoints remain')
    for report in sorted(directory.glob('*_max_skew.rpt')):
        corner = report.name[:-len('_max_skew.rpt')]
        rows = []
        for line in report.read_text().splitlines():
            cells = [v.strip() for v in line.split(';')[1:-1]]
            if len(cells) == 10 and cells[0] == 'set_max_skew' and 'capcxl_vendor_fifo_cdc.sdc' in cells[-1]:
                try:
                    row = dict(corner=corner, slack_ns=float(cells[1]),
                               required_skew_ns=float(cells[2]), actual_skew_ns=float(cells[3]),
                               source=cells[4], destination=cells[5])
                except ValueError:
                    errors.append(f'{corner}: unmeasured FIFO skew constraint')
                    continue
                rows.append(row)
        if len(rows) != 24:
            errors.append(f'{corner}: expected 24 measured FIFO bounds, found {len(rows)}')
        if len({(r['source'], r['destination']) for r in rows}) != len(rows):
            errors.append(f'{corner}: duplicate FIFO constraint coverage')
        paths.extend(rows)
    if len({p['corner'] for p in paths}) != 5:
        errors.append('Expected five measured timing corners')
    if any(p['slack_ns'] < 0 for p in paths):
        errors.append('A repaired FIFO skew constraint fails physical timing')
    return dict(passed=not errors, errors=errors, physical_checks=len(paths),
                worst_skew_slack_ns=min((p['slack_ns'] for p in paths), default=None),
                native_rule_counts={k:v['total'] for k,v in rules.items()},
                reported_custom_high_endpoints=custom, paths=paths,
                full_signoff=False,
                scope='24 repaired FIFO crossings, all 13 native high CDC/reset rules complete, and explicitly named custom endpoints. Remaining vendor findings and device-model status are not waived.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    args = parser.parse_args()
    result = audit(args.directory)
    (args.directory / 'fifo-cdc.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k not in ('paths', 'native_rule_counts')}, indent=2))
    return int(not result['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
