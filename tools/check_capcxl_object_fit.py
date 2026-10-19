#!/usr/bin/env python3
"""Verify fitted directory/window retention and report actual FPGA resources."""
import argparse
import hashlib
import json
from pathlib import Path
import re

PREFIX = 'u_capcxl|g_object_directory.u_objects'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def parse_resources(text, mapping_windows=False):
    required = {PREFIX: ('capcxl_object_pair', 2*32*(512+23), True),
                PREFIX+'|u_control': ('capcxl_object_csr', 0, True)}
    for stripe in range(2):
        core = PREFIX+f'|g_stripe[{stripe}].u_filter|u_directory'
        required[core] = ('capcxl_object_ceu', 32*(512+23), True)
        required[core+'|cache_data_rtl_0'] = ('altera_syncram', 32*512, False)
        required[core+'|cache_tag_rtl_0'] = ('altera_syncram', 32*23, False)
    window = PREFIX+'|g_windows.u_windows'
    if mapping_windows:
        required[window] = ('capcxl_mapping_windows', 0, True)
        for stripe in range(2):
            required[window+f'|g_query[{stripe}].u_bounds'] = ('capcxl_cheri_check', 0, True)
    headers, rows = None, {}
    for line in text.splitlines():
        cells = [c.strip() for c in line.split(';')[1:-1]]
        if 'Compilation Hierarchy Node' in cells and 'Full Hierarchy Name' in cells:
            require(headers is None, 'Ambiguous fitted resource tables')
            headers = cells
            continue
        if headers is None or len(cells) != len(headers):
            continue
        row = dict(zip(headers, cells))
        name = row['Full Hierarchy Name']
        if name not in required:
            continue
        entity, minimum_bits, has_logic = required[name]
        require(name not in rows and row['Entity Name'] == entity,
                'Duplicate or unexpected fitted object entity: '+name)

        def number(field, integer=True):
            value = row[field].split()[0].replace(',', '')
            return int(value) if integer else float(value)

        record = dict(entity=entity,
            alms_used_in_final_placement=number('[A] ALMs used in final placement', False),
            combinational_aluts=number('Combinational ALUTs'),
            registers=number('Dedicated Logic Registers'),
            block_memory_bits=number('Block Memory Bits'), m20ks=number('M20Ks'))
        require(record['block_memory_bits'] >= minimum_bits,
                'Fitted directory/cache memory was pruned: '+name)
        require(not minimum_bits or record['m20ks'] > 0,
                'No fitted memory blocks for directory/cache: '+name)
        require(not has_logic or (record['combinational_aluts'] > 0 and record['registers'] > 0),
                'Fitted directory/control logic was pruned: '+name)
        rows[name] = record
    require(rows.keys() == required.keys(), 'Missing fitted object/cache entities')
    if mapping_windows:
        require(rows[window]['registers'] >= 16*128,
                'Fitted full-key window table was pruned')
    cache_rows = [r for name,r in rows.items() if name.endswith(('|cache_data_rtl_0','|cache_tag_rtl_0'))]
    require(rows[PREFIX]['m20ks'] >= sum(r['m20ks'] for r in cache_rows),
            'Fitted cache block accounting is inconsistent')
    return rows


def check(board):
    board = Path(board).resolve()
    require('CAPCXL_OBJECT_DIRECTORY=1' in (board/'ia780i_golden_top_bbrev1.qsf').read_text(),
            'ABI-3 directory is not selected')
    build = json.loads((board/'board-build.json').read_text())
    require(build.get('stages',{}).get('fit',{}).get('exit_code') == 0,
            'Fitter has not completed successfully')
    report = board/'output_files/ia780i_golden_top_bbrev1.fit.rpt'
    text = report.read_text()
    require(text.startswith('Fitter report for ia780i_golden_top_bbrev1\n') and
            re.search(r'^; Fitter Status\s*; Successful - ',text,re.M),
            'A successful final fitter report is required')
    windows = 'CAPCXL_MAPPING_WINDOWS=1' in (board/'ia780i_golden_top_bbrev1.qsf').read_text()
    rows = parse_resources(text, windows)
    return dict(passed=True, project=str(board), report=str(report),
        report_sha256=hashlib.sha256(report.read_bytes()).hexdigest(),
        directory_total=rows[PREFIX], entities=rows, mapping_windows=windows,
        logical_cache_data_bytes=2*32*64, logical_cache_tag_bits=2*32*23,
        scope='Final fitter resource retention only; timing and CDC require separate checks. '
              'Logical cache bytes are not physical FPGA RAM provisioning; M20K counts are reported separately. '
              'Hierarchy totals include descendants and must not be added together.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--board',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a = p.parse_args()
    result = check(a.board)
    with a.output.open('x') as f:
        json.dump(result,f,indent=2); f.write('\n')
    print(json.dumps({k:v for k,v in result.items() if k != 'entities'},indent=2))


if __name__ == '__main__':
    main()
