#!/usr/bin/env python3
"""Validate and summarize a completed full-board timing audit."""
import argparse
import csv
import fnmatch
import hashlib
import json
import math
import re
from pathlib import Path

from characterize_capcxl_sat import read_final_resources, read_timing
from check_capcxl_board_backend import check_backend


def rows(path):
    with path.open() as source:
        return list(csv.DictReader(source, delimiter='\t'))


def fitted_seed(build):
    """Use the completed Fitter report, not a requested iteration label."""
    report = build / 'output_files/ia780i_golden_top_bbrev1.fit.rpt'
    seeds = re.findall(r'^;\s*Fitter Initial Placement Seed\s*;\s*(\d+)\s*;',
                       report.read_text(), re.M)
    settings = re.findall(r'^set_global_assignment\s+-name\s+SEED\s+(\d+)\s*$',
                          (build/'ia780i_golden_top_bbrev1.qsf').read_text(), re.M)
    if len(seeds) != 1 or len(settings) != 1 or seeds != settings:
        raise ValueError('Missing or inconsistent fitted seed evidence')
    return int(seeds[0])


def board_entries(path, required=128):
    entries = rows(path)
    indices = {int(r['index']) for r in entries}
    if (len(indices) != len(entries) or not set(range(required)) <= indices or
            not indices <= set(range(256)) or any(int(r['register_copies']) < 1 for r in entries)):
        raise ValueError('Missing programmable board SAT entries')
    return {'distinct_entries': len(entries), 'required_programmable_entries': required,
            'valid_registers_including_copies': sum(int(r['register_copies']) for r in entries)}


def owner(name):
    for token in ('u_p1_interceptor|u_sat', 'u_p1_interceptor', 'u_p0_interceptor',
                  'u_p0_sram', 'u_capcxl_reset_sync',
                  'u_ceu', 'u_emif', 'u_mc_top', 'u_bar_width_adapter',
                  'u_csr_fabric', 'u_bar_csr_router', 'u_cxl_io_bridge', 'u_cxl_ip', 'u_spdm', 'u_doe'):
        if token in name: return token
    return name.split('|')[0]


def reset_sequence(build):
    """Check the fitted startup requirement against the board reset extension."""
    path = build / 'output_files/ia780i_golden_top_bbrev1.fit.retime.rpt'
    top = build / 'rtl/capcxl_g5x8x2_top.sv'
    if not path.is_file() or not top.is_file():
        raise ValueError('Missing reset sequence evidence')
    text = path.read_text()
    if '; Reset Sequence Requirement' not in text or 'Note: Due to retiming' not in text:
        raise ValueError('Missing reset sequence report')
    section = text.split('; Reset Sequence Requirement', 1)[1].split('Note: Due to retiming', 1)[0]
    cycles = {name.strip(): int(value) for name, value in
              re.findall(r'^;\s*([^;\n]+?)\s*;\s*(\d+)\s*;', section, re.M)}
    core = [name for name in cycles if name.endswith('.coreclkout_hip')]
    if len(core) != 1:
        raise ValueError('Missing core clock reset sequence requirement')
    match = re.search(r'\.EXTRA_RELEASE_CYCLES\s*\(\s*(\d+)\s*\)', top.read_text())
    extension = int(match[1]) if match else 0
    return {'additional_cycles_by_clock': cycles,
            'board_core_extension_cycles': extension,
            'passed': cycles[core[0]] <= extension and
                      all(value == 0 for name, value in cycles.items() if name != core[0]),
            'retime_report_sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
            'board_top_sha256': hashlib.sha256(top.read_bytes()).hexdigest()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    inputs = json.loads((build / 'board-build.json').read_text())
    native = inputs.get('native_memory_profile', False)
    # A staged runner may already be collecting audits. Require successful
    # synthesis, fit and STA records rather than interpreting its current
    # stage label as evidence that fitting never finished.
    completed_stages = all(inputs.get('stages', {}).get(stage, {}).get('exit_code') == 0
                           for stage in ('syn', 'fit', 'sta'))
    if inputs['status'] != 'FITTED' and not completed_stages:
        raise ValueError('Fit is not complete')
    audit = build / 'timing_audit'
    timing = read_timing(audit / 'timing.tsv')
    counts = rows(audit / 'violation_counts.tsv')
    failures = rows(audit / 'violating_pairs.tsv')
    conditions = rows(audit / 'corners.tsv')
    if not conditions or len({r['corner'] for r in conditions}) != len(conditions):
        raise ValueError('Missing or duplicate operating conditions')
    if any(r['hold_only'] not in ('0', '1') for r in conditions):
        raise ValueError('Invalid operating condition type')
    expected = {(r['corner'], kind) for r in conditions
                for kind in (('hold', 'removal') if r['hold_only'] == '1'
                             else ('setup', 'hold', 'recovery', 'removal'))}
    if ({(r['corner'], r['check']) for r in counts} != expected or
            {(r['corner'], r['check']) for r in timing} != expected or len(counts) != len(expected)):
        raise ValueError('Incomplete violation query coverage')
    for r in counts:
        matching = [p for p in failures if (p['corner'], p['check']) == (r['corner'], r['check'])]
        if len(matching) != int(r['start_end_pairs']): raise ValueError('Violation count mismatch')
        if len({p['to'] for p in matching}) != int(r['endpoints']): raise ValueError('Endpoint count mismatch')
        flag = next(p['has_violation'] for p in timing if (p['corner'], p['check']) == (r['corner'], r['check']))
        if bool(matching) != flag: raise ValueError('Worst-path and exhaustive queries disagree')
    checks, unconstrained, pulse, columns = {}, {}, {}, {}
    for r in csv.reader((audit / 'checks.tsv').read_text().splitlines(), delimiter='\t'):
        if len(r) < 3: continue
        if 'CapCXL Checks' in r[0] and r[1] in ('no_clock', 'multiple_clock', 'loops', 'uncertainty'):
            checks[r[1]] = int(r[2])
        if 'CapCXL Unconstrained' in r[0] and r[1] in (
                'Illegal Clocks', 'Unconstrained Clocks', 'Unconstrained Input Ports',
                'Paths from Unconstrained Input Ports (Pairs-Only)', 'Unconstrained Output Ports',
                'Paths to Unconstrained Output Ports (Pairs-Only)'):
            unconstrained[r[1]] = [int(r[2]), int(r[3])]
        if 'CapCXL Pulse ' in r[0]:
            if 'Slack' in r[1:]: columns[r[0]] = r.index('Slack')
            elif r[0] in columns:
                corner = r[0].split('CapCXL Pulse ', 1)[1].split('||', 1)[0]
                value = float(r[columns[r[0]]])
                if not math.isfinite(value): raise ValueError('Invalid pulse slack')
                pulse[corner] = min(pulse.get(corner, value), value)
    if len(checks) != 4 or len(unconstrained) != 6 or set(pulse) != {r['corner'] for r in timing}:
        raise ValueError('Incomplete timing coverage checks')
    signoff = {r[1].strip(): r[2].strip() for r in
               csv.reader((audit / 'signoff.tsv').read_text().splitlines(), delimiter='\t')
               if len(r) >= 3 and r[1].strip() != 'Panel Name'}
    required_signoff = {'Design Closure Summary', 'Design Assistant Summary',
                        'Timing Closure', 'Setup Summary', 'Hold Summary',
                        'Recovery Summary', 'Removal Summary', 'Minimum Pulse Width Summary',
                        'Max Skew Summary', 'Net Delay Summary', 'Metastability Summary'}
    if not required_signoff <= signoff.keys():
        raise ValueError('Missing standard Quartus timing signoff coverage')
    groups = {}
    for r in failures:
        key = (r['corner'], r['check'], owner(r['to']))
        g = groups.setdefault(key, {'corner': key[0], 'check': key[1], 'destination_group': key[2],
                                   'pairs': 0, 'worst_slack_ns': 0})
        g['pairs'] += 1
        if float(r['slack_ns']) <= g['worst_slack_ns']:
            g['worst_slack_ns'] = float(r['slack_ns'])
            g['worst_path'] = {field: r[field] for field in
                               ('from', 'to', 'from_clock', 'to_clock', 'data_delay_ns',
                                'logic_levels', 'clock_skew_ns') if field in r}
    actual_seed = fitted_seed(build)
    report = {'scope': 'Full IA-780I board', 'seed': actual_seed,
              'requested_seed': inputs['seed'],
              'seed_matches_requested': actual_seed == inputs['seed'], 'counts': counts,
              'worst_slack_ns': {kind: min(r['slack_ns'] for r in timing if r['check'] == kind)
                                for kind in ('setup', 'hold', 'recovery', 'removal')},
              'timing': timing, 'checks': checks, 'unconstrained': unconstrained,
              'quartus_design_closure': signoff,
              'minimum_pulse_or_period_slack_ns': pulse,
              'retained_entries': board_entries(audit / 'retained_entries.tsv', 256 if native else 128),
              'resources': read_final_resources(audit / 'resources.tsv'),
              'violating_pairs': len(failures), 'groups': list(groups.values())}
    if native:
        report['retained_entries_by_slice'] = {'0': board_entries(audit / 'retained_entries_p0.tsv', 256),
                                               '1': report['retained_entries']}
    report['timing_passed'] = (signoff['Timing Closure'] == 'Pass' and
                              not failures and all(v >= 0 for v in report['worst_slack_ns'].values())
                              and min(pulse.values()) >= 0)
    report['coverage_passed'] = not any(checks.values()) and not any(any(v) for v in unconstrained.values())
    report['native_design_closure_passed'] = signoff['Design Closure Summary'] == 'Pass'
    report['reset_sequence'] = reset_sequence(build)
    report['backend_retention'] = check_backend(build)
    models = rows(audit / 'device_model.tsv')
    if (len(models) != 1 or not models[0].get('device') or
            models[0].get('final_timing_model') not in ('0', '1')):
        raise ValueError('Missing or invalid device timing model evidence')
    report['device_model'] = dict(models[0], passed=models[0]['final_timing_model'] == '1')
    excluded_reset = rows(audit / 'reset_exception_paths.tsv')
    # Generated dual-clock FIFOs synchronize reset release themselves.
    # The response FIFO exception covers only its wraclr synchronizer.
    # These explicit endpoint exceptions remain intentional; source-wide cuts on
    # the functional registers must never make a failing reset look closed.
    fifo_reset_patterns = (
        '*u_mc_top*inst_cdc_reqfifo*reqfifo_inst*dcfifo_component*',
        '*u_mc_top*inst_rspfifo_bchan*dcfifo_component*|wraclr|*',
        '*u_mc_top*inst_rspfifo_rchan*dcfifo_component*|wraclr|*',
    )
    intentional_fifo = [r for r in excluded_reset if any(
        fnmatch.fnmatchcase(r['to'], pattern) for pattern in fifo_reset_patterns)]
    # A mailbox combines the CSR and CEU reset assertions and synchronizes
    # release separately in each clock domain. Only those reset synchronizer
    # registers may be excepted, never the payload/handshake consumers.
    mailbox_reset_instances = (
        'u_spdm_key_cdc|u_src_reset_sync',
        'u_spdm_key_cdc|u_dst_reset_sync',
        'u_cafu_cdc|u_src_reset_sync',
        'u_cafu_cdc|u_dst_reset_sync',
        'u_csr_fabric|u_cfg_reset_sync',
        'u_cafu_guard|u_reset_sync',
    )
    mailbox_reset_patterns = tuple(
        f'*{instance}|{register}*'
        for instance in mailbox_reset_instances
        for register in ('sync_ff[[]', 'release_q[[]'))
    intentional_mailbox = [r for r in excluded_reset if any(
        fnmatch.fnmatchcase(r['to'], pattern) for pattern in mailbox_reset_patterns)]
    report['reset_exception_violating_pairs'] = len(excluded_reset)
    report['intentional_fifo_reset_exception_pairs'] = len(intentional_fifo)
    report['intentional_mailbox_reset_exception_pairs'] = len(intentional_mailbox)
    report['unexpected_reset_exception_pairs'] = len(excluded_reset) - len(intentional_fifo) - len(intentional_mailbox)
    report['reset_exception_timing'] = rows(audit / 'reset_exception_timing.tsv')
    report['passed'] = (report['timing_passed'] and report['coverage_passed'] and
                        report['native_design_closure_passed'] and
                        report['unexpected_reset_exception_pairs'] == 0 and
                        report['reset_sequence']['passed'] and report['device_model']['passed'] and
                        report['backend_retention']['passed'])
    (audit / 'summary_script.py').write_bytes(Path(__file__).read_bytes())
    (audit / 'backend_check_script.py').write_bytes(Path(__file__).with_name('check_capcxl_board_backend.py').read_bytes())
    report['artifact_sha256'] = {str(p.relative_to(build)): hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in audit.iterdir() if p.is_file() and p.name != 'summary.json'}
    (audit / 'summary.json').write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps({k: report[k] for k in ('passed', 'timing_passed', 'coverage_passed',
                'worst_slack_ns', 'violating_pairs', 'reset_exception_violating_pairs',
                'groups', 'unconstrained')}, indent=2))


if __name__ == '__main__':
    main()
