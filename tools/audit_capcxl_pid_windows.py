#!/usr/bin/env python3
"""Replay archived native PID-window acceptance, preserving its trust boundary."""
import argparse
import hashlib
import json
from pathlib import Path
import re

from capcxl_kernel_log import kernel_log_delta
from check_capcxl_pid_models import MUTATIONS

ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|'
                   r'EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', re.I)


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--evidence', type=Path, default=ROOT/'results/pid-windows-20261021')
    a = ap.parse_args(); out = a.evidence.resolve()
    def load(name):
        return json.loads((out/name).read_text())
    expected = {}
    for line in (out/'SHA256SUMS').read_text().splitlines():
        digest, name = line.split('  ', 1)
        path = out/name
        require(path.resolve().is_relative_to(out) and name not in expected, 'Invalid manifest path')
        require(sha(path) == digest, 'Archive hash changed: '+name)
        expected[name] = digest
    actual = {str(p.relative_to(out)) for p in out.rglob('*') if p.is_file()
              and p.name not in ['SHA256SUMS', 'audit.json']}
    require(set(expected) == actual, 'Incomplete archive manifest')

    sources = load('source-used/source-sha256.json')
    for name, digest in sources.items():
        used = out/'source-used'/Path(name).name
        require(sha(used) == digest, 'Executed source hash: '+name)
        if name == 'tools/activate_capcxl_pid_windows.py':
            corrected = used.read_text().replace(
                'LAM is masked, full keys use privileged MMIO. No malicious-kernel protection.',
                'Private window keys use privileged MMIO; PID authorization trusts the kernel. '
                'No pointer-tag transport or malicious-kernel protection.')
            require((ROOT/name).read_text() == corrected, 'Activation changed beyond scope clarification')
        else:
            require(sha(ROOT/name) == digest, 'Current source differs from tested source: '+name)

    build = load('build/build.json'); pid_build = load('build/pid-build-sha256.json')
    native = load('native/result.json'); repeats = load('repeats/result.json')
    image = load('image/image-evidence.json'); final = load('final-host.json')
    modules = load('native/modules.json'); executables = load('native/executables.json')
    require(build['passed'] and build['kernel'] == '7.0.0-38-generic' and
            not build['symbol_crc_mismatches'], 'Kernel module build/CRC failure')
    for name, module in modules.items():
        if name == 'capcxl_pid_windows':
            require(module['sha256'] == pid_build['pid-driver/capcxl_pid_windows.ko'], 'PID module mismatch')
        else:
            candidates = [v for p, v in build['modules'].items() if Path(p).stem == name]
            require(len(candidates) == 1 and all(module[k] == candidates[0][k]
                    for k in ['sha256', 'srcversion']), 'Base module mismatch: '+name)
        require((out/'native'/('srcversion-'+name+'.stdout')).read_text().strip() == module['srcversion'],
                'Loaded source version mismatch: '+name)
    require(executables['test-capcxl-pid-windows'] == pid_build['pid-driver/test-capcxl-pid-windows'] ==
            load('repeats/intent.json')['binary_sha256'], 'Executable mismatch')
    for name, digest in pid_build.items():
        base = Path(name).name
        if (out/'source-used'/base).exists():
            require(sha(out/'source-used'/base) == digest, 'PID build source mismatch: '+base)

    boot = native['boot_id']
    require(native['passed'] and repeats['passed'] and native['native_cxl_hardware'] and
            repeats['native_cxl_hardware'], 'Native run missing or failed')
    require(boot == repeats['boot_id'] == image['boot_id'] == final['boot_id'] ==
            load('native/boot.json')['boot_id'], 'Boot identity changed')
    require(image == load('native/image.json') and image['current_image_verified'] and
            image['flash_sha256_verified'] and image['fpga_configured_normal'], 'Image not attested')
    require(image['rbf_sha256'] == native['profile']['rbf_sha256'] and
            image['current_image'] == native['profile']['image'], 'Image/profile mismatch')
    require(load('final-image.stdout')['data']['current_image'] == image['current_image'], 'Final image changed')
    card = load('final-card.stdout')
    require(len(card) == 1 and card[0]['serial_number'] == image['card_serial'] == '9100125' and
            card[0]['card_status']['fpga_state'] == 'Configured Normal', 'Final card identity/state')
    require(final['kernel'] == build['kernel'] and final['driver'] == 'capcxl_memory' and
            final['dax_autoprobe'] == '0' and not final['bound_dax'] and
            not final['conflicting_modules'] and final['pid_module_refcnt'] == '0' and
            final['pid_module_srcversion'] == modules['capcxl_pid_windows']['srcversion'], 'Final host state')
    ceu = native['ceu']
    require(ceu == repeats['ceu'] == final['ceu'] and ceu['state'] == 'ready' and ceu['status'] == 26 and
            ceu['abi'] == 4 and ceu['sat_live'] == 1 and not ceu['pointer_tags'], 'CEU readiness changed')
    require(not native['profile']['untrusted_os_enforcement'] and not native['profile']['full_vendor_signoff'],
            'Native profile overclaims enforcement/signoff')

    def test_row(text, model):
        rows = [json.loads(x[len('PID_WINDOWS_RESULT '):]) for x in text.splitlines()
                if x.startswith('PID_WINDOWS_RESULT ')]
        require(len(rows) == 1, 'Missing/duplicate test result')
        row = rows[0]
        require(row['passed'] and row['native_cxl_hardware'] == (not model) and row['model'] == model and
                row['owner_pid'] > 0 and row['recipient_pid'] > 0 and row['owner_pid'] != row['recipient_pid'] and
                row['object_bytes'] == 65536 and row['hardware_windows'] == 2 and row['same_object_key'] and
                row['grant_cycles'] == 10 and row['withdrawals'] == 9 and
                not row['untrusted_os_enforcement'] and not row['lam_key_transport'], 'Incomplete test row')
        return row

    require(test_row((out/'native/native-pid-test.stdout').read_text(), False) == native['test'], 'Native row changed')
    require(len(repeats['runs']) == 3, 'Expected three additional native runs')
    for run in repeats['runs']:
        require(test_row((out/'repeats'/('run-%02d.log' % run['index'])).read_text(), False) == run['test'],
                'Repeat row changed')
    for name, before, after in [('native', 'dmesg-before.stdout', 'dmesg-after.stdout'),
                                ('repeats', 'dmesg-before.log', 'dmesg-after.log')]:
        require(load(name+'/aer-before.json') == load(name+'/aer-after.json'), 'AER changed: '+name)
        delta = kernel_log_delta((out/name/before).read_text(), (out/name/after).read_text())
        require(delta == (out/name/'new-dmesg.log').read_text() and not ERROR.search(delta), 'Kernel errors: '+name)
    require(final['aer'] == load('repeats/aer-after.json'), 'Post-model AER changed')
    post_delta = kernel_log_delta((out/'repeats/dmesg-after.log').read_text(),
                                 (out/'post-model-dmesg.log').read_text())
    require(post_delta == (out/'post-model-new-dmesg.log').read_text() and
            not ERROR.search(post_delta), 'Post-model kernel errors')

    models = load('model-mutations/result.json')
    require(models['passed'] and not models['native_cxl_hardware'] and
            models['semantic_mutations_detected'] == len(MUTATIONS) == 7, 'Model mutation coverage')
    require({r['mutation'] for r in models['results']} == {None, *MUTATIONS}, 'Model cases missing')
    original = (out/'source-used/capcxl_pid_windows.c').read_text()
    for case in models['results']:
        mutation = case['mutation']; name = mutation or 'positive'
        require(case == load('model-mutations/'+name+'/result.json') and case['passed'] and
                not case['native_cxl_hardware'], 'Model case mismatch: '+name)
        for source, digest in case['source_sha256'].items():
            require(sha(out/'source-used'/source) == digest, 'Model source mismatch: '+source)
        text = (out/'model-mutations'/name/'test.log').read_text()
        require(text.splitlines() == case['evidence'], 'Model evidence differs: '+name)
        if mutation:
            old, new, oracle = MUTATIONS[mutation]
            require(original.count(old) == 1 and case['test_exit'] != 0 and case['oracle'] == oracle and
                    oracle in text and 'PID_WINDOWS_RESULT ' not in text, 'Wrong negative oracle: '+name)
            tested = original.replace(old, new)
        else:
            require(case['test_exit'] == 0, 'Positive model failed')
            test_row(text, True); tested = original
        require(hashlib.sha256(tested.encode()).hexdigest() == case['tested_driver_sha256'], 'Mutant hash: '+name)
        labels = [x['label'] for x in load('model-mutations/'+name+'/commands.json')]
        require(labels == ['build', 'test-build', 'load', 'test', 'unload'], 'Incomplete model lifecycle: '+name)

    result = dict(passed=True, native_runs=4, native_object_bytes=65536, semantic_mutations_detected=7,
                  boot_id=boot, source_files=len(sources), archived_files=len(expected),
                  identity='trusted-kernel referenced TGID', native_cxl_hardware=True,
                  untrusted_os_enforcement=False, lam_key_transport=False,
                  protected_ingress_rtl_deployed=False, full_capacity_sweep=False)
    (out/'audit.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
