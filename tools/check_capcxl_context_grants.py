#!/usr/bin/env python3
"""Verify two ingress-bound contexts, explicit grants and two actual CEU pipelines."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top

SOURCES = ['rtl/capcxl_key_transport_pkg.sv', 'rtl/capcxl_cheri_check.sv',
           'rtl/capcxl_context_ceu.sv', 'rtl/capcxl_context_grants.sv',
           'rtl/tb/tb_capcxl_context_grants.sv']
MUTATIONS = {
    'ignore-context': ('rtl/capcxl_context_grants.sv',
        'policy_rights[p]={records[i].write_mask[p],records[i].read_mask[p]};',
        "policy_rights[p]=2'b11;", 'GRANT_ACCESS_ORACLE'),
    'ignore-owner': ('rtl/capcxl_context_grants.sv',
        'records[ctl_index].owner==context_id[selected]', "1'b1", 'GRANT_CONTROL_ORACLE'),
    'short-key': ('rtl/capcxl_context_grants.sv',
        'records[i].key==lookup_key[p]', 'records[i].key[5:0]==lookup_key[p][5:0]', 'GRANT_ACCESS_ORACLE'),
    'short-id': ('rtl/capcxl_context_grants.sv',
        'context_id[p]==ctl_target[selected]',
        'context_id[p][31:0]==ctl_target[selected][31:0]', 'GRANT_CONTROL_ORACLE'),
    'early-fence': ('rtl/capcxl_context_grants.sv',
        '(&ack_current) && all_idle', 'ack_current[0] && all_idle', 'GRANT_EARLY_FENCE'),
    'stale-ack': ('rtl/capcxl_context_grants.sv',
        'ack_fence[p]==fence_sequence', "1'b1", 'GRANT_STALE_ACK'),
    'ignore-epoch': ('rtl/capcxl_context_ceu.sv',
        'incoming.epoch==epoch &&', "1'b1 &&", 'GRANT_ACCESS_ORACLE'),
    'escalate-write': ('rtl/capcxl_context_grants.sv',
        '(!ctl_rights[selected][1] || records[ctl_index].write_mask[int\'(selected)])',
        "1'b1", 'GRANT_CONTROL_ORACLE'),
    'no-withdraw': ('rtl/capcxl_context_grants.sv',
        'records[ctl_index].read_mask[target_index]<=0;',
        "records[ctl_index].read_mask[target_index]<=1;", 'GRANT_ACCESS_ORACLE'),
    'reuse-key': ('rtl/capcxl_context_grants.sv',
        '!seen_key &&', "1'b1 &&", 'GRANT_CONFIG_ORACLE'),
    'withdraw-valid': ('rtl/capcxl_context_ceu.sv',
        'state==MEMORY_SEND || drain_mem', 'state==MEMORY_SEND', 'GRANT_TIMEOUT_HOLD'),
    'transient-fault': ('rtl/capcxl_context_grants.sv',
        'if(backend_fault) manager_fault<=1;', '', 'GRANT_BACKEND_FAULT_STICKY'),
    'unsolicited-reply': ('rtl/capcxl_context_ceu.sv',
        'if(mem_rsp_valid && state!=MEMORY_WAIT && !fault)',
        "if(1'b0)", 'GRANT_UNSOLICITED_REPLY'),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--simulator', choices=['vcs', 'verilator'], default='verilator')
    parser.add_argument('--seeds', nargs='+', type=lambda x: int(x, 0), default=[1, 23, 1987, 0x12a75c01])
    parser.add_argument('--mutation', choices=sorted(MUTATIONS))
    args = parser.parse_args()
    if any(s <= 0 or s > 0xffffffff for s in args.seeds):
        parser.error('Seeds must be nonzero uint32 values')
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=False)
    sources = list(SOURCES)
    if args.mutation:
        name, old, new, oracle = MUTATIONS[args.mutation]
        original = (ROOT / name).read_text()
        assert original.count(old) == 1, (args.mutation, original.count(old))
        candidate = build / Path(name).name
        candidate.write_text(original.replace(old, new))
        sources[sources.index(name)] = str(candidate)
    paths = [ROOT / name for name in sources] + [Path(__file__),
        ROOT / 'tools/bench_capcxl_core.py', ROOT / 'tools/check_capcxl_core_correctness.py']
    hashes = {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    binary = compile_top(args.simulator, build, 'tb_capcxl_context_grants', sources)
    runs = []
    for seed in (args.seeds[:1] if args.mutation else args.seeds):
        rc, output, seconds = execute([binary, '+SEED=%08x' % seed], build,
                                     build / ('seed-%08x.log' % seed), 120)
        fatal = 'Fatal:' in output or '%Error' in output
        marker = 'CONTEXT_GRANTS_PASS:'
        passed = (rc == 0 and marker in output and not fatal)
        if args.mutation:
            passed = fatal and oracle in output and marker not in output
        evidence = [line for line in output.splitlines() if 'GRANT' in line]
        runs.append(dict(seed=seed, passed=passed, exit_code=rc, seconds=seconds, evidence=evidence))
        print(json.dumps(runs[-1]), flush=True)
    assert hashes == {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    report = dict(passed=all(r['passed'] for r in runs), simulator=args.simulator,
        mutation=args.mutation, runs=runs, source_sha256=hashes, rtl_simulated=True,
        native_hardware_measured=False, protected_ingress_assumed=True,
        cpu_key_transport_implemented=False, board_integrated=False,
        scope='Two CEUs and one fixed 64-byte/record grant directory in synthesizable RTL; '
              'trusted provisioner, ingress identity, fence ACKs and shared RAM are test fixtures. '
              'No native CPU/CXL key path, hostile-OS isolation or board timing claim.')
    (build / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
