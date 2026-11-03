#!/usr/bin/env python3
"""Exercise both board CSR ingresses, real CEU/SAT, CDC, HDM and watchdogs."""
import argparse
import hashlib
import json
from pathlib import Path

from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--simulator', choices=['verilator', 'vcs'], default='verilator')
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--pipeline-config-read', action='store_true')
    parser.add_argument('--negative-control', action='store_true')
    parser.add_argument('--mutation', choices=['late-write'])
    parser.add_argument('--native-memory', action='store_true')
    parser.add_argument('--object-directory', action='store_true')
    parser.add_argument('--mapping-windows', action='store_true')
    parser.add_argument('--dax-ablation', action='store_true')
    parser.add_argument('--capacity-gib',type=int,choices=(4,8,16,32),default=4)
    args = parser.parse_args()
    if args.mutation and args.negative_control:
        parser.error('Choose one negative control')
    if args.mapping_windows and not args.object_directory:
        parser.error('Mapping windows require the object-directory profile')
    if args.dax_ablation and not args.mapping_windows:
        parser.error('DAX ablation requires the native mapping-window profile')
    if args.object_directory and (not args.native_memory or args.capacity_gib != 32):
        parser.error('Object directory requires the native 32 GiB profile')
    if args.native_memory and args.negative_control:
        parser.error('Native memory cannot use the legacy disconnected control')
    build = args.build_dir.resolve()
    sources = ['rtl/capcxl_pkg.sv', 'rtl/capcxl_reset_sync.sv',
               'rtl/capcxl_avmm_256to64.sv', 'rtl/capcxl_cafu_avmm_router.sv',
               'rtl/capcxl_csr_cdc.sv', 'rtl/capcxl_csr_guard.sv', 'rtl/capcxl_csr_arbiter.sv', 'rtl/capcxl_csr_fabric.sv',
               'rtl/capability_extension_unit.sv', 'rtl/capcxl_access_control.sv',
               'rtl/tb/tb_capcxl_csr_fabric.sv']
    defines = ['+define+CAPCXL_TEST_CAPACITY_BITS='+str(30+args.capacity_gib.bit_length()-1)]
    if args.pipeline_config_read:
        defines.append('+define+CAPCXL_PIPELINE_CFG_READ')
    if args.negative_control:
        defines.append('+define+LEGACY_CAFU_DISCONNECTED')
    if args.native_memory:
        defines.append('+define+CAPCXL_NATIVE_MEMORY_TEST')
    if args.object_directory:
        defines.append('+define+CAPCXL_OBJECT_DIRECTORY_TEST')
        sources = ['rtl/capcxl_object_pkg.sv','rtl/capcxl_object_csr.sv']+sources
    if args.mapping_windows:
        defines.append('+define+CAPCXL_MAPPING_WINDOWS_TEST')
        sources += ['rtl/capcxl_cheri_check.sv', 'rtl/capcxl_mapping_windows.sv']
    if args.dax_ablation:
        defines.append('+define+CAPCXL_DAX_ABLATION')
    if args.simulator == 'verilator':
        # Verilator 5.032 can split the coroutine containing fork/join and
        # lose VlForkSync state in this larger integrated testbench. Keep
        # that coroutine intact; assertions and all concurrent tests stay on.
        defines.extend(['--output-split', '0', '--output-split-cfuncs', '0'])
    mutation_base_sha256 = None
    if args.mutation:
        build.mkdir(parents=True, exist_ok=True)
        source = ROOT/'rtl/capcxl_csr_fabric.sv'
        mutation_base_sha256 = hashlib.sha256(source.read_bytes()).hexdigest()
        original = source.read_text()
        old = 'wire target_run_n = rst_n && !csr_fault;'
        assert original.count(old) == 1
        mutated = build/source.name
        mutated.write_text(original.replace(old, 'wire target_run_n = rst_n;'))
        sources[sources.index('rtl/capcxl_csr_fabric.sv')] = str(mutated)
    guard_sources = ['rtl/capcxl_reset_sync.sv', 'rtl/capcxl_csr_guard.sv',
                     'rtl/tb/tb_capcxl_csr_guard.sv']
    checked_sources = sorted(set(sources + guard_sources))
    hashes = {s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in checked_sources}
    binary = compile_top(args.simulator, build, 'tb_capcxl_csr_fabric', sources, defines)
    code, output, _ = execute([binary], build, build / 'run.log', 120)
    passed = code == 0 and 'CSR_FABRIC_PASS:' in output and 'Fatal:' not in output
    guard_passed = None
    if not args.negative_control and not args.mutation:
        guard_build = build / 'guard-boundaries'
        guard_binary = compile_top(args.simulator, guard_build, 'tb_capcxl_csr_guard', guard_sources)
        guard_code, guard_output, _ = execute([guard_binary], guard_build, guard_build / 'run.log', 60)
        guard_passed = guard_code == 0 and 'CSR_GUARD_PASS:' in guard_output and 'Fatal:' not in guard_output
        passed = passed and guard_passed
        output += guard_output
    expectation_met = ((code != 0 or 'Fatal:' in output) and
                       'CAFU response timeout at 1c0008' in output and
                       'CSR_FABRIC_PASS:' not in output) if args.negative_control else passed
    if args.mutation:
        expectation_met = ('CSR_LATE_WRITE' in output and 'CSR_FABRIC_PASS:' not in output and
                           ('Fatal:' in output or 'Error' in output))
    if hashes != {s: hashlib.sha256((ROOT / s).read_bytes()).hexdigest() for s in checked_sources}:
        raise RuntimeError('RTL changed during CSR regression')
    report = dict(passed=passed, expectation_met=expectation_met,
                  negative_control=args.negative_control or bool(args.mutation), simulator=args.simulator,
                  mutation=args.mutation, mutation_base_sha256=mutation_base_sha256,
                  pipeline_config_read=args.pipeline_config_read,
                  native_memory=args.native_memory,capacity_bytes=args.capacity_gib*2**30,
                  object_directory=args.object_directory,
                  mapping_windows=args.mapping_windows,
                  dax_ablation=args.dax_ablation,
                  guard_boundary_passed=guard_passed,
                  simulator_exit_code=code, source_sha256=hashes,
                  evidence=[line for line in output.splitlines() if 'CSR_' in line or 'timeout' in line],
                  scope='Actual shared CSR fabric/adapter/CEU/SAT; unrelated digital clocks. Vendor hard-IP routing and physical CDC/timing require board validation.')
    (build / 'csr-fabric.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not expectation_met)


if __name__ == '__main__':
    raise SystemExit(main())
