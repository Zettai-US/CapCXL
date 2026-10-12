#!/usr/bin/env python3
"""Validate sixteen PF1 BAR-valid bounds and both retained register stages."""
import argparse
import csv
import json
from pathlib import Path
from check_capcxl_fifo_cdc import native_rules


def audit(directory):
    errors = []
    with (directory / 'nodes.tsv').open() as f:
        nodes = list(csv.DictReader(f, delimiter='\t'))
    pairs = set()
    stage_pairs = set()
    ids = {f'{parser}:{bar}' for parser in range(4) for bar in range(4)}
    for identity in sorted(ids):
        parser, bar = identity.split(':')
        roles = {}
        for role, suffix in [('source', f'cmb_pf1_bar{bar}_valid'),
                             ('first_stage', f'pf1_bar{bar}_valid_sync1'),
                             ('second_stage', f'pf1_bar{bar}_valid_sync2')]:
            found = [n['node'] for n in nodes if n['bar'] == identity and n['role'] == role]
            if len(found) != 1 or not found[0].endswith('|' + suffix):
                errors.append(f'BAR {bar}: missing or unexpected {role}')
            else:
                if role != 'source' and f'|cxl_io_rx_avst_parser_inst{parser}|' not in found[0]:
                    errors.append(f'{identity}: stage belongs to the wrong parser')
                roles[role] = found[0]
        if 'source' in roles and 'first_stage' in roles:
            pairs.add((roles['source'], roles['first_stage']))
        if 'first_stage' in roles and 'second_stage' in roles:
            stage_pairs.add((roles['first_stage'], roles['second_stage']))
    if len(nodes) != 48 or {n['bar'] for n in nodes} != ids:
        errors.append('Expected all sixteen BAR crossings and both retained register stages')
    with (directory / 'data_delay.tsv').open() as f:
        paths = list(csv.DictReader(f, delimiter='\t'))
    corners = {p['corner'] for p in paths}
    if len(corners) != 5:
        errors.append('Expected five measured timing corners')
    for corner in corners:
        measured = [p for p in paths if p['corner'] == corner]
        if len(measured) != 16 or {(p['from'], p['to']) for p in measured} != pairs:
            errors.append(corner + ': incomplete BAR data-delay coverage')
    if any(float(p['slack_ns']) < 0 for p in paths):
        errors.append('A BAR data-delay bound fails physical timing')
    with (directory / 'stages.tsv').open() as f:
        stages = list(csv.DictReader(f, delimiter='\t'))
    if {p['corner'] for p in stages} != corners:
        errors.append('Register-stage timing corners differ from input bounds')
    for corner in corners:
        measured = [p for p in stages if p['corner'] == corner]
        if len(measured) != 16 or {(p['from'], p['to']) for p in measured} != stage_pairs:
            errors.append(corner + ': missing physical first-to-second register path')
    if any(float(p['slack_ns']) < 0 for p in stages):
        errors.append('A first-to-second register path fails setup timing')
    rules = native_rules(directory / 'native_rules.rpt')
    codes = {k.split(' - ')[0]: v for k, v in rules.items()}
    if not {'CDC-50004', 'CDC-50102'} <= codes.keys():
        errors.append('Required native BAR CDC rules are missing')
    for code in ('CDC-50004', 'CDC-50102'):
        rule = codes.get(code)
        if rule and (len(rule['rows']) != rule['total'] or rule['waived']):
            errors.append(code + ': truncated or waived native findings')
    if codes.get('CDC-50004', {}).get('total') != 0:
        errors.append('MUX-type CDC constraints remain insufficient')
    chains = []
    for row in codes.get('CDC-50102', {}).get('rows', []):
        r = dict(zip(codes['CDC-50102']['columns'], row))
        if (r.get('Source Nodes'), r.get('Synchronization Nodes')) in pairs:
            chains.append(r)
    if len(chains) != codes.get('CDC-50102', {}).get('total') or any(r.get('Chain Length') != '2' for r in chains):
        errors.append('Native MUX-type advisory has an unexpected endpoint or chain length')
    return dict(passed=not errors, errors=errors, physical_checks=len(paths), register_stage_checks=len(stages),
                worst_register_stage_slack_ns=min((float(p['slack_ns']) for p in stages), default=None),
                worst_data_delay_slack_ns=min((float(p['slack_ns']) for p in paths), default=None),
                retained_chains=chains, full_signoff=False,
                scope='Sixteen PF1 BAR-valid input bounds and connected first/second register stages. This does not establish protection of reset-gated chains; vendor mixed-clock CDC/reset findings remain open.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    args = parser.parse_args()
    result = audit(args.directory)
    (args.directory / 'summary.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k:v for k,v in result.items() if k != 'retained_chains'}, indent=2))
    return int(not result['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
