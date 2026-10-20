"""Assemble a physically reviewed frozen candidate; never programs hardware."""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import time

root = Path(__file__).resolve().parents[1]
base = root / 'build'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--review', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--artifact-name', default='capcxl_native_ddrfix_agib023_450mhz',
                    help='Unique basename for this candidate, without extension')
args = parser.parse_args()

def read(path):
    return json.loads(path.read_text())

def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

review = read(args.review)
require(re.fullmatch(r'capcxl_[a-zA-Z0-9_]{1,64}', args.artifact_name), 'Invalid image basename')
board = Path(review['project']).resolve()
require(board.is_relative_to(base) and board.is_dir(), 'Unexpected project')
require(review.get('approved_for_controlled_hardware_test') is True, 'Missing reviewed lab decision')
require(review.get('scope') == 'controlled native-memory hardware acceptance', 'Wrong review scope')
for name, expected in review['reviewed_input_sha256'].items():
    path = Path(name)
    require(path.is_file() and sha(path) == expected, f'Reviewed input changed: {path}')

build = read(board / 'board-build.json')
timing = read(board / 'timing_audit/summary.json')
from summarize_capcxl_board_timing import fitted_seed
require(timing['seed'] == fitted_seed(board), 'Timing report does not identify the actual fitted seed')
if timing['seed'] != build['seed']:
    require(review.get('effective_seed') == timing['seed'],
            'Requested/fitted seed mismatch requires explicit metadata review')
for stage in ('syn', 'fit', 'sta', 'board-audit', 'csr-cdc-audit'):
    require(build.get('stages', {}).get(stage, {}).get('exit_code') == 0, f'Incomplete {stage}')
require(timing['timing_passed'] and timing['violating_pairs'] == 0, 'Physical timing is not closed')
require(timing['reset_sequence']['passed'], 'Reset sequence check failed')
require(timing['backend_retention']['passed'], 'DDR or policy retention failed')
require(timing['unexpected_reset_exception_pairs'] == 0, 'Unexpected excluded reset violations')
require(timing['device_model']['device'] == 'AGIB023R18A1E2VR0', 'Wrong target FPGA')
clocks_path = board / 'timing_audit/clocks.rpt'
require(review['reviewed_input_sha256'].get(str(clocks_path)) == sha(clocks_path),
        'Clock report was not reviewed')
core_clocks = []
for line in clocks_path.read_text().splitlines():
    cells = [v.strip() for v in line.split(';')[1:-1]]
    if cells and cells[0].endswith('.coreclkout_hip'):
        core_clocks.append(float(cells[2]))
require(len(core_clocks) == 1 and 0 < core_clocks[0] <= 2.223,
        'The reviewed core clock does not meet the 450 MHz target')
required_reports = ['timing_audit/summary.json', 'csr_cdc_audit/summary.json',
                    'key_cdc_audit/summary.json', 'key_cdc_audit/fifo-cdc.json',
                    'bar_cdc_audit/summary.json']
for relative in required_reports:
    path = board / relative
    require(review['reviewed_input_sha256'].get(str(path)) == sha(path), f'Unreviewed {relative}')
    if not relative.startswith('timing_audit/'):
        require(read(path)['passed'], f'Crossing check failed: {relative}')
require(build['native_memory_profile'], 'Native memory is not selected')
for leaf in ('0', '1'):
    require(timing['retained_entries_by_slice'][leaf]['distinct_entries'] == 256,
            f'Slice {leaf} SAT is incomplete')
require(review.get('vendor_limitations'), 'Vendor/model limitations must remain explicit')

# The newly exported calibration interface has a misleading reset port name.
# Recompute its source contract against the frozen fitted tree before assembly.
spec = importlib.util.spec_from_file_location('emif_debug_check', root/'tools/check_capcxl_emif_debug.py')
debug_check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(debug_check)
debug_result = debug_check.check(board)
require(debug_result['passed'], 'DDR debug reset/clock contract failed')
if debug_result['debug_enabled']:
    debug_path = Path(review['debug_reset_contract'])
    require(review['reviewed_input_sha256'].get(str(debug_path)) == sha(debug_path),
            'Debug reset source contract was not reviewed')
    require(read(debug_path) == debug_result, 'Debug contract differs from frozen sources')

# SPD-correct candidates carry a reviewed capture and minimum-timing check.
# Historical diagnostic images can omit this; their review must not claim SPD
# compatibility. New candidates that cite SPD must bind it to the actual IP.
if 'spd_contract' in review:
    spd_path = Path(review['spd_contract'])
    require(review['reviewed_input_sha256'].get(str(spd_path)) == sha(spd_path),
            'Physical SPD contract was not reviewed')
    spd = read(spd_path)
    emif_ip = board/'rtl/mc_top/emif_ddr4_gen/emif_ddr4.ip'
    require(spd['passed'] and spd['ip_sha256'] == sha(emif_ip),
            'SPD check failed or does not match fitted EMIF IP')
    require(len(spd['channels']) == 2 and
            all(ch['passed'] and all(c['passed'] for c in ch['checks'])
                for ch in spd['channels']), 'Incomplete physical DIMM checks')

# Recheck all physical inputs at assembly time. Changed project metadata needs
# an exact reviewed hash; all other implementation source changes are rejected.
metadata_review = review.get('reviewed_snapshot_metadata_sha256', {})
changes = []
for name, expected in build['snapshot_sha256'].items():
    path = board / name
    actual = sha(path) if path.is_file() else None
    if actual != expected:
        require(name.endswith(('.qsf', '.sopcinfo')) and
                metadata_review.get(name) == actual and actual is not None,
                f'Frozen input changed: {name}')
        changes.append(name)

functional_path = Path(review['functional_manifest'])
require(review['reviewed_input_sha256'].get(str(functional_path)) == sha(functional_path),
        'Functional manifest was not reviewed')
functional = read(functional_path)
require(functional['passed'] and not functional['hardware_evidence'], 'Missing matched functional tests')
object_cases = set()
object_csr_simulators = set()
window_backend_simulators = set()
window_csr_simulators = set()
window_unit_simulators = set()
for item in functional['reports']:
    path = root / item['path']
    require(item['passed'] and sha(path) == item['sha256'], f'Functional report changed: {path}')
    report = read(path)
    require(report['passed'], f'Failed functional report: {path}')
    if report.get('object_directory') and report.get('guard_boundary_passed'):
        object_csr_simulators.add(report['simulator'])
        if report.get('mapping_windows'):
            window_csr_simulators.add(report['simulator'])
    if report.get('scope', '').startswith('Privileged-MMIO key registration'):
        require(not report.get('negative_control'), 'Mutated window RTL is not a fitted functional test')
        window_unit_simulators.add(report['simulator'])
    for case in [report, *report.get('cases', [])]:
        require(case['passed'], f'Failed nested functional case: {path}')
        if case.get('top', '').startswith('tb_capcxl_object_'):
            object_cases.add((case['simulator'], case['top']))
        if case.get('top') == 'tb_capcxl_object_backend' and case.get('mapping_windows'):
            window_backend_simulators.add(case['simulator'])
        hashes = case.get('source_sha256', {})
        if isinstance(hashes, str):
            hashes = {'rtl/mc_top/mc_single_chan_cdc_reqfifo_ver2.sv': hashes}
        for name, expected in hashes.items():
            relative = name if name.startswith('rtl/') else ('rtl/' + name.split('/rtl/', 1)[1]
                        if '/rtl/' in name else None)
            if relative and relative.startswith('rtl/tb/'):
                # Test revisions are validation collateral, not fitted inputs.
                require(relative not in (board/'ia780i_golden_top_bbrev1.qsf').read_text(),
                        f'Testbench unexpectedly included in synthesis: {relative}')
                require(review.get('validation_testbench_sha256', {}).get(relative) == expected,
                        f'Unreviewed testbench revision: {relative}')
            elif relative:
                require(sha(board / relative) == expected, f'Tested RTL differs from fit: {relative}')

if 'CAPCXL_OBJECT_DIRECTORY=1' in (board/'ia780i_golden_top_bbrev1.qsf').read_text():
    require(object_cases == {(sim,'tb_capcxl_object_'+case) for sim in ('verilator','vcs')
                             for case in ('control','ceu','geometry','backend')},
            'ABI 3 requires matched admission control, core, full-address geometry and real-backend tests in both simulators')
    require(object_csr_simulators == {'verilator','vcs'}, 'Missing ABI-3 board CSR ingress tests')
    from check_capcxl_board_backend import check_backend
    retention = check_backend(board)
    require(retention['passed'] and len(retention['object_directory_resources']) == 7,
            'Object-directory logic or block-RAM cache was pruned')
    checker = root/'tools/check_capcxl_board_backend.py'
    require(review['reviewed_input_sha256'].get(str(checker)) == sha(checker),
            'Unreviewed object-directory retention check')
    from check_capcxl_object_fit import check as check_object_fit
    fitted_path = Path(review['object_fit_contract'])
    fitted_checker = root/'tools/check_capcxl_object_fit.py'
    require(review['reviewed_input_sha256'].get(str(fitted_path)) == sha(fitted_path) and
            review['reviewed_input_sha256'].get(str(fitted_checker)) == sha(fitted_checker),
            'Unreviewed fitted object-directory retention check')
    require(read(fitted_path) == check_object_fit(board),
            'Fitted object-directory resources differ from review')

if 'CAPCXL_MAPPING_WINDOWS=1' in (board/'ia780i_golden_top_bbrev1.qsf').read_text():
    require(window_backend_simulators == {'verilator','vcs'} and
            window_csr_simulators == {'verilator','vcs'} and
            window_unit_simulators == {'verilator','vcs'},
            'ABI 4 requires matched window unit, integrated backend and CSR tests in both simulators')
    require(read(fitted_path).get('mapping_windows') is True,
            'ABI 4 requires fitted window and dual bounds-checker retention')
    require(review.get('native_transport_contract') == 'trusted-kernel-uc-mapping-windows',
            'ABI 4 must explicitly retain its trusted-kernel UC mapping contract')

# Full-capacity candidates must bind advertisement and physical address width
# to the actual two SO-DIMMs; a register-only capacity increase is insufficient.
from check_capcxl_capacity import check as check_capacity
geometry = Path(review['geometry_contract'])
require(review['reviewed_input_sha256'].get(str(geometry)) == sha(geometry),
        'Unreviewed physical-capacity contract')
require(read(geometry) == check_capacity(board, Path(review['spd_capture_directory'])),
        'Physical-capacity source contract changed')
require(read(geometry)['physical_capacity_bytes'] == 2**35,
        'This package must expose both complete 16 GiB channels')

output = args.output.resolve()
require(output.is_relative_to(root / 'build') and not output.exists(), 'Output must be a new build directory')
output.mkdir()
rev = 'ia780i_golden_top_bbrev1'
artifact = board / 'output_files' / (rev + '.sof')
require(not artifact.exists(), 'An existing SOF requires separate review')
qbin = Path('/opt/altera_pro/25.1/quartus/bin')
env = dict(os.environ, QUARTUS_ROOTDIR='/opt/altera_pro/25.1/quartus', LM_LICENSE_FILE='/opt/altera_pro/25.1/lic_qsim_24_any.dat',
           ALTERAD_LICENSE_FILE='/opt/altera_pro/25.1/lic_qsim_24_any.dat')
report = dict(state='ASSEMBLING', project=str(board),
              started_utc=datetime.now(timezone.utc).isoformat(),
              review_sha256=sha(args.review), source_metadata_changes=changes,
              physical_timing_passed=True, full_signoff=timing['passed'],
              programmed_hardware=False, vendor_limitations=review['vendor_limitations'])

def save():
    (output / 'assembly.json').write_text(json.dumps(report, indent=2) + '\n')

def run(name, command):
    start = time.monotonic()
    with (output / (name + '.log')).open('w') as log:
        rc = subprocess.run(list(map(str, command)), cwd=board, env=env,
                            stdout=log, stderr=subprocess.STDOUT).returncode
    report[name] = dict(exit_code=rc, seconds=time.monotonic() - start)
    if rc:
        report['state'] = 'FAILED'
    save()
    require(rc == 0, f'{name} failed; inspect preserved output')

save()
shutil.copy2(args.review, output / 'acceptance-review.json')
run('quartus_asm', ['numactl', '--membind=1', qbin / 'quartus_asm',
                   '--read_settings_files=on', 'ia780i_golden_top', '-c', rev])
require(artifact.is_file() and artifact.stat().st_size > 0, 'No nonempty SOF')
require('Assembler was successful' in (output / 'quartus_asm.log').read_text(errors='replace'),
        'Assembler success report is missing')
sof = output / (args.artifact_name + '.sof')
rbf = sof.with_suffix('.rbf')
shutil.copy2(artifact, sof)
require(sha(artifact) == sha(sof), 'SOF copy mismatch')
run('quartus_pfg', [qbin / 'quartus_pfg', '-c', sof, rbf])
require(rbf.is_file() and rbf.stat().st_size > 0, 'No nonempty RBF')
report.update(state='PACKAGED', finished_utc=datetime.now(timezone.utc).isoformat(),
              artifacts=[dict(file=str(p), bytes=p.stat().st_size, sha256=sha(p)) for p in (sof, rbf)])
(output / 'SHA256SUMS').write_text(''.join(sha(p) + '  ' + p.name + '\n' for p in (sof, rbf)))
save()
print(json.dumps(report, indent=2))
