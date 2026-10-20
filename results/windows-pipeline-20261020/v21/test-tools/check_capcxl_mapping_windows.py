#!/usr/bin/env python3
"""Check native PA-window resolution; no native CPU/LAM or board timing claim."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir', type=Path, required=True)
    p.add_argument('--simulator', choices=['vcs', 'verilator'], default='verilator')
    p.add_argument('--mutation', choices=['short-key', 'ignore-rights', 'wrong-backing', 'early-revoke', 'short-generation',
                                         'csr-live-generation', 'csr-live-address', 'csr-reset-pending'])
    a = p.parse_args()
    out = a.build_dir.resolve()
    out.mkdir(parents=True, exist_ok=False)
    sources = ['rtl/capcxl_object_pkg.sv', 'rtl/capcxl_cheri_check.sv',
               'rtl/capcxl_mapping_windows.sv', 'rtl/tb/tb_capcxl_mapping_windows.sv']
    mutations = {
        'short-key': ('keys[i][part*32 +: 32] == key_arg[part*32 +: 32]',
                      '(part >= 2) || keys[i][part*32 +: 32] == key_arg[part*32 +: 32]', 'WINDOW_COMMAND'),
        'ignore-rights': ('.cap_perms({1\'b0,rights_q})', '.cap_perms(3\'b011)', 'WINDOW_ORACLE'),
        'wrong-backing': ('translated_q <= base_q + {21\'b0,cursor_q};',
                          'translated_q <= {21\'b0,cursor_q};', 'WINDOW_ORACLE'),
        'early-revoke': ('!quiesced || !idle || byteenable',
                         '!quiesced || command_pending != 0 || byteenable', 'WINDOW_EARLY_REVOKE'),
        'short-generation': ("next_generation_q <= generation_q + 64'd1;",
                              "next_generation_q <= {32'b0, (generation_q[31:0] + 32'd1)};",
                              'WINDOW_GENERATION_CARRY'),
        'csr-live-generation': ("8'h50: readdata <= read_generation_q;",
                                "8'h50: readdata <= generation[slot];", 'WINDOW_CSR_SNAPSHOT'),
        'csr-live-address': ('case (read_address_q)', 'case (address)', 'WINDOW_CSR_SNAPSHOT'),
        'csr-reset-pending': ('read_pending_q <= 0;', 'read_pending_q <= read_pending_q;', 'WINDOW_CSR_RESET')}
    oracle = None
    mutation_base_sha256 = None
    if a.mutation:
        source = ROOT/sources[2]; s = source.read_text(); old, new, oracle = mutations[a.mutation]
        mutation_base_sha256 = hashlib.sha256(source.read_bytes()).hexdigest()
        assert s.count(old) == 1
        mutation = out/'capcxl_mapping_windows.sv'; mutation.write_text(s.replace(old, new))
        sources[2] = str(mutation)
    binary = compile_top(a.simulator, out, 'tb_capcxl_mapping_windows', sources, [])
    code, output, seconds = execute([binary], out, out/'run.log', 120)
    passed = (code == 0 and 'MAPPING_WINDOWS_PASS ' in output and 'Fatal:' not in output) if not oracle else (
              'MAPPING_WINDOWS_PASS ' not in output and oracle in output and
              ('Fatal:' in output or 'Error' in output))
    report = dict(passed=passed, simulator=a.simulator, seconds=seconds,
                  negative_control=bool(a.mutation), mutation=a.mutation, oracle=oracle,
                  mutation_base_sha256=mutation_base_sha256, simulator_exit_code=code,
                  scope='Privileged-MMIO key registration and native PA-window resolution; '
                        'trusted kernel/PTEs required. LAM does not carry the key.',
                  source_sha256={s:hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in sources},
                  evidence=[s for s in output.splitlines() if 'PASS' in s or 'Error' in s])
    (out/'mapping-windows.json').write_text(json.dumps(report, indent=2)+'\n')
    print(output)
    return int(not passed)


if __name__ == '__main__':
    raise SystemExit(main())
