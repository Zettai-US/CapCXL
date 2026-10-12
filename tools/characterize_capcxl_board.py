#!/usr/bin/env python3
"""Snapshot and fit the full IA-780I board without programming the FPGA.

Relocates the project's two missing legacy vendor roots into an isolated build.
RTL, board pin assignments, generated clocks, and timing exceptions are retained.
Each iteration gets its own directory and source hashes.
"""
import argparse
from datetime import datetime, timezone
import difflib
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CXL = Path('/root/cxl_mem_expansion_0.3.1')
DEFAULT_RESET = Path('/root/cxl_type2_nic/ia780i_ethernet01_1x400GE_src/'
                     'ethernet01_1x400GE/cc/hardware_test_design/common/intel_reset_release')
QSF = 'ia780i_golden_top_bbrev1.qsf'
FILES = [QSF, 'ia780i_golden_top.qpf', 'ia780i_device_bbrev1.tcl', 'ia780i_golden_top.v']


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', required=True, type=Path)
    parser.add_argument('--cxl-root', type=Path, default=DEFAULT_CXL)
    parser.add_argument('--reset-root', type=Path, default=DEFAULT_RESET)
    parser.add_argument('--quartus-bin', type=Path, default=Path('/opt/altera_pro/25.1/quartus/bin'))
    parser.add_argument('--seed', type=int, default=5)
    parser.add_argument('--jobs', type=int, default=8)
    parser.add_argument('--prepare-only', action='store_true')
    args = parser.parse_args()
    if args.jobs < 1 or args.seed < 1:
        parser.error('Jobs and seed must be positive')
    for p in [args.cxl_root / 'source', args.reset_root]:
        if not p.is_dir(): parser.error(f'Missing vendor root: {p}')
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=False)
    report = {'utc': datetime.now(timezone.utc).isoformat(), 'scope': 'Full IA-780I board',
              'seed': args.seed, 'jobs': args.jobs, 'status': 'PREPARING', 'stages': {},
              'vendor_roots': {'cxl': str(args.cxl_root.resolve()), 'reset': str(args.reset_root.resolve())}}

    def save():
        temporary = build / 'board-build.json.tmp'
        temporary.write_text(json.dumps(report, indent=2)+'\n')
        temporary.replace(build / 'board-build.json')

    save()
    for name in FILES:
        shutil.copy2(ROOT / name, build / name)
    for name in ['rtl', 'constraints']:
        shutil.copytree(ROOT / name, build / name)
    shutil.copytree(args.cxl_root / 'source', build / 'vendor/cxl/source')
    shutil.copytree(args.reset_root, build / 'vendor/reset_release')
    # The recovered vendor bundle may predate the repo's documented two-PF
    # identity patch. Restore only the four explicit PF0 parameters checked by
    # verify_cxl_x8x8.py, in both vendor wrappers. Never mutate the vendor root.
    ip = build / 'vendor/cxl/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice'
    native = bool(re.search(r'CAPCXL_NATIVE_MEMORY=1', (ROOT / QSF).read_text()))
    report['native_memory_profile'] = native
    old_identity = {'RID': '00000010', 'PI': '00000000', 'SUBCC': '00000000', 'BCC': '00010010'}
    vendor_identity = {'RID': '00000001', 'PI': '00010000', 'SUBCC': '00000010', 'BCC': '00000101'}
    profiles = {0: old_identity}
    if native:
        profiles = {0: {**vendor_identity, 'RID': '00000011'},
                    1: {**old_identity, 'RID': '00000011'}}
    report['vendor_identity_patch'] = []
    for kind in ('synth', 'sim'):
        wrapper = ip / kind / 'cxl_t3_2slice.v'
        original = wrapper.read_text()
        patched = original
        for pf, fields in profiles.items():
            for field, wanted in fields.items():
                pattern = rf"(\.PF{pf}_CCRID_{field}\s+\(8'b)([01]{{8}})(\))"
                matches = list(re.finditer(pattern, patched))
                if len(matches) != 1 or matches[0][2] not in (vendor_identity[field], old_identity[field], wanted):
                    raise ValueError(f'Unexpected vendor PF{pf} {field} in {wrapper}')
                patched = re.sub(pattern, lambda m: m[1]+wanted+m[3], patched)
        wrapper.write_text(patched)
        patch = ''.join(difflib.unified_diff(original.splitlines(True), patched.splitlines(True),
                        fromfile=f'vendor/{kind}/original', tofile=f'vendor/{kind}/capcxl'))
        (build / f'pf0_identity_{kind}.diff').write_text(patch)
        report['vendor_identity_patch'].append({'wrapper': str(wrapper.relative_to(build)),
            'original_sha256': hashlib.sha256(original.encode()).hexdigest(), 'patched_sha256': digest(wrapper)})
    remaps = {
        '/root/cxl_type3_ssd/third_party/qts/ips/cxl_mem_expansion_0.3.1': str(build / 'vendor/cxl'),
        '/root/cxl_t2_dual_port/hardware_test_design/common/intel_reset_release': str(build / 'vendor/reset_release')}
    qsf = (build / QSF).read_text()
    for old, new in remaps.items():
        if old not in qsf: raise ValueError(f'Expected legacy dependency root missing: {old}')
        qsf = qsf.replace(old, new)
    # A supported IP upgrade changes its generated version directory. Resolve
    # the actual example-design assignments instead of importing stale 1.15
    # settings beside a regenerated 1.16 QIP. Require an unambiguous match.
    physical_candidates = list(ip.glob('intel_rtile_cxl_top_*/synth/cxltyp3ddr_quartus_constraints_ed_dis.tcl'))
    if len(physical_candidates) != 1:
        raise ValueError(f'Expected one CXL physical-constraints file, found {physical_candidates}')
    legacy_physical = ip / 'intel_rtile_cxl_top_1150/synth/cxltyp3ddr_quartus_constraints_ed_dis.tcl'
    if str(legacy_physical) not in qsf:
        raise ValueError('Expected CXL physical-constraints import is missing')
    qsf = qsf.replace(str(legacy_physical), str(physical_candidates[0]))
    report['vendor_physical_constraints'] = {
        'file': str(physical_candidates[0].relative_to(build)),
        'sha256': digest(physical_candidates[0]),
        'version_directory_updated': physical_candidates[0] != legacy_physical}
    (build / QSF).write_text(qsf)
    report['dependency_relocations'] = remaps
    originals = [ROOT / name for name in FILES]
    originals += [p for name in ['rtl', 'constraints'] for p in (ROOT / name).rglob('*') if p.is_file()]
    report['workspace_source_sha256'] = {str(p.relative_to(ROOT)): digest(p) for p in originals}
    report['snapshot_sha256'] = {str(p.relative_to(build)): digest(p)
        for p in build.rglob('*') if p.is_file() and p.name != 'board-build.json'}
    shutil.copy2(ROOT / 'tools/build_capcxl_board.tcl', build / 'build.tcl')
    shutil.copy2(ROOT / 'tools/check_capcxl_board_backend.py', build / 'check_backend.py')
    report['build_script_sha256'] = digest(build / 'build.tcl')
    report['backend_check_script_sha256'] = digest(build / 'check_backend.py')
    report['status'] = 'PREPARED'
    save()
    # Validate the actual copied vendor wrappers before launching synthesis.
    import verify_cxl_x8x8 as verify
    gates = [verify.check_ip_topology(str(build))]
    report['structural_preflight'] = [{'name': g.name, 'status': g.status, 'detail': g.detail} for g in gates]
    save()
    if any(g.status != verify.PASS for g in gates):
        report['status'] = 'PREFLIGHT_FAILED'
        save()
        raise RuntimeError('Board input topology validation failed')
    from check_capcxl_board_backend import check_mode
    report['backend_preflight'] = check_mode(build)
    save()
    if not report['backend_preflight']['avalon_selected']:
        report['status'] = 'PREFLIGHT_FAILED'
        save()
        raise RuntimeError('Board DDR requires Avalon-MM backend selection')
    if args.prepare_only: return
    report['quartus_version'] = subprocess.check_output([args.quartus_bin / 'quartus_sh', '--version'], text=True).strip()
    report['status'] = 'FITTING'
    save()
    command = [args.quartus_bin / 'quartus_sh', '-t', build / 'build.tcl', str(args.seed), str(args.jobs)]
    start = time.monotonic()
    with (build / 'fit.log').open('w') as log:
        log.write('COMMAND: '+ ' '.join(str(p) for p in command)+'\n')
        log.flush()
        run = subprocess.run(command, cwd=build, stdout=log, stderr=subprocess.STDOUT)
    report['stages']['fit'] = {'exit_code': run.returncode, 'wall_seconds': time.monotonic()-start}
    passed = run.returncode == 0 and 'CAPCXL_BOARD_FIT_COMPLETE' in (build / 'fit.log').read_text()
    report['status'] = 'FITTED' if passed else 'FIT_FAILED'
    save()
    if not passed: raise RuntimeError(f'Board fit failed: {build / "fit.log"}')
    print('CAPCXL_BOARD_FITTED', build, flush=True)


if __name__ == '__main__':
    main()
