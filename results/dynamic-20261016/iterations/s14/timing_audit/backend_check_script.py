#!/usr/bin/env python3
"""Reject a disconnected or synthesis-pruned board DDR backend."""
import argparse
import hashlib
import json
from pathlib import Path
import re


def check_mode(build):
    top = build / 'rtl/capcxl_g5x8x2_top.sv'
    source = re.sub(r'//[^\n]*|/\*.*?\*/', '', top.read_text(), flags=re.S)
    modes = re.findall(r"\.emif_avmm_1_axi_0\s*\(\s*1'b([01])\s*\)", source)
    return {'avalon_selected': modes == ['1'],
            'board_top_sha256': hashlib.sha256(top.read_bytes()).hexdigest()}


def check_native_wiring(build):
    source = re.sub(r'//[^\n]*|/\*.*?\*/', '',
                    (build / 'rtl/capcxl_g5x8x2_top.sv').read_text(), flags=re.S)
    header = (build / 'rtl/mc_top/mc_top.sv').read_text().split(');', 1)[0]
    ports = sorted(set(re.findall(r'\b(?:ip2hdm|hdm2ip)_aximm_\w+', header)))
    mc = re.search(r'\bu_mc_top\s*\((.*?)\);', source, flags=re.S)
    if not mc or len(ports) < 40:
        raise ValueError('Native MC port inventory is incomplete')
    directory = 'CAPCXL_OBJECT_DIRECTORY=1' in (build / 'ia780i_golden_top_bbrev1.qsf').read_text()
    prefix = 'object_mc' if 'object_mc0_awvalid' in source else 'mc'
    pair = re.search(r'\bu_objects\s*\((.*?)\);', source, flags=re.S)
    for port in ports:
        suffix = port.split('_aximm_', 1)[1]
        expected = rf'\.{port}\s*\(\s*\{{\s*{prefix}1_{suffix}\s*,\s*{prefix}0_{suffix}\s*\}}\s*\)'
        if not re.search(expected, mc[1]):
            raise ValueError(f'Native memory requires both channels connected at {port}')
        if directory:
            if not pair:
                raise ValueError('Object directory enabled without paired backend filters')
            for side, wire in [('s', 'mc'), ('m', 'object_mc')]:
                expected_pair = rf'\.{side}_{suffix}\s*\(\s*\{{\s*{wire}1_{suffix}\s*,\s*{wire}0_{suffix}\s*\}}\s*\)'
                if not re.search(expected_pair, pair[1]):
                    raise ValueError(f'Object directory disconnected at {side}_{suffix}')
    protected = re.findall(
        r'capcxl_sat_interceptor\s*#\(\s*\.MC_SINGLE_BEAT\(1\x27b1\),\s*'
        r'\.MEMORY_POLICY\(1\x27b1\)'
        r'(?:,\s*\.MC_READ_DEPTH\(`CAPCXL_MC_READ_DEPTH\))?'
        r'(?:,\s*\.SAT_LOOKUP_CACHE_ENTRIES\(`CAPCXL_SAT_LOOKUP_CACHE_ENTRIES\))?'
        r'\)\s+u_p([01])_interceptor', source)
    if sorted(protected) != ['0', '1']:
        raise ValueError('Both native slices must instantiate SAT and CEU')
    if directory:
        for required in ['memory_pause || hold_admission', '.upstream_idle(&memory_slice_idle)',
                         '.memory_idle((&memory_slice_idle) && object_idle)',
                         '.memory_pause(memory_admission_pause)']:
            if required not in source:
                raise ValueError('Missing object-directory drain/admission wiring: '+required)
    return {'both_mc_channels_connected': True, 'axi_ports_checked': len(ports),
            'external_object_directory': directory,
            'both_slices_protected': True}


def check_backend(build):
    result = check_mode(build)
    native = 'CAPCXL_NATIVE_MEMORY=1' in (build / 'ia780i_golden_top_bbrev1.qsf').read_text()
    channels = (0, 1) if native else (1,)
    result['native_memory'] = native
    if native:
        result['wiring'] = check_native_wiring(build)
    path = build / 'output_files/ia780i_golden_top_bbrev1.syn.rpt'
    # RAM Summary reports the requested width even when the payload was pruned.
    # Use the actual post-synthesis hierarchy memory usage instead.
    entities = {
        'request': ('inst_cdc_reqfifo', 'mc_single_chan_cdc_reqfifo_ver2', 64 * 512),
        'response': ('inst_rspfifo_rchan', 'rspfifo_580b_256w', 256 * 512)}
    matches = {(channel, kind): [] for channel in channels for kind in entities}
    policy_rows = {}
    object_rows = {}
    object_required = {}
    if native and result['wiring']['external_object_directory']:
        base = 'u_capcxl|g_object_directory.u_objects'
        object_required[base+'|u_control'] = ('capcxl_object_csr', 0, True)
        for channel in channels:
            directory = base+f'|g_stripe[{channel}].u_filter|u_directory'
            object_required[directory] = ('capcxl_object_ceu', 32*(512+23), True)
            object_required[directory+'|cache_data_rtl_0'] = ('altera_syncram', 32*512, False)
            object_required[directory+'|cache_tag_rtl_0'] = ('altera_syncram', 32*23, False)
    for line in path.read_text().splitlines():
        fields = [f.strip() for f in line.split(';')]
        if len(fields) > 9 and fields[8] in object_required:
            hierarchy = fields[8]
            entity, minimum, logic_required = object_required[hierarchy]
            if hierarchy in object_rows or fields[9] != entity:
                raise ValueError('Duplicate or unexpected object-directory resource: '+hierarchy)
            row = dict(logic_cells=int(fields[2].split()[0].replace(',', '')),
                       registers=int(fields[3].split()[0].replace(',', '')),
                       block_memory_bits=int(fields[4].replace(',', '')))
            if row['block_memory_bits'] < minimum or (logic_required and
                    (row['logic_cells'] == 0 or row['registers'] == 0)):
                raise ValueError('Object directory or cache was pruned: '+hierarchy)
            object_rows[hierarchy] = row
        if native and len(fields) > 9:
            for channel in channels:
                for suffix in ('u_sat', 'g_memory_ceu.u_ceu'):
                    hierarchy = f'u_capcxl|u_p{channel}_interceptor|{suffix}'
                    if fields[8] == hierarchy:
                        # Resource table: logic cells, dedicated registers.
                        cells = int(fields[2].split()[0].replace(',', ''))
                        registers = int(fields[3].split()[0].replace(',', ''))
                        if hierarchy in policy_rows:
                            raise ValueError(f'Duplicate policy resource row: {hierarchy}')
                        policy_rows[hierarchy] = {'logic_cells': cells, 'registers': registers}
        for channel in channels:
            for kind, (instance, entity, _) in entities.items():
                hierarchy = f'u_capcxl|u_mc_top|GENFOR_CHAN_COUNT[{channel}].' + instance
                if len(fields) > 9 and fields[8] == hierarchy and fields[9] == entity:
                    matches[channel, kind].append(int(fields[4].replace(',', '')))
    result['channels'] = {}
    for channel in channels:
        row = {}
        for kind, (_, _, minimum) in entities.items():
            if len(matches[channel, kind]) != 1:
                raise ValueError(f'Missing or duplicate channel {channel} {kind} FIFO resource row')
            row[kind + '_fifo_block_memory_bits'] = matches[channel, kind][0]
            row['minimum_' + kind + '_payload_bits'] = minimum
        result['channels'][str(channel)] = row
    # Preserve the original channel-1 fields for historical report consumers.
    result.update(result['channels']['1'])
    result['synthesis_report_sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
    if native:
        result['policy_resources'] = policy_rows
        if len(policy_rows) != 4 or any(r['logic_cells'] == 0 or r['registers'] == 0
                                        for r in policy_rows.values()):
            raise ValueError('A native SAT or CEU instance is missing or pruned')
    if object_required:
        if object_rows.keys() != object_required.keys():
            raise ValueError('Missing object-directory/cache hierarchy resources')
        result['object_directory_resources'] = object_rows
    result['passed'] = result['avalon_selected'] and all(
        matches[channel, kind][0] >= minimum
        for channel in channels for kind, (_, _, minimum) in entities.items())
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', required=True, type=Path)
    args = parser.parse_args()
    result = check_backend(args.build_dir)
    (args.build_dir / 'backend-retention.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
    if not result['passed']:
        raise SystemExit('Board DDR backend is disconnected or payload was pruned')


if __name__ == '__main__':
    main()
