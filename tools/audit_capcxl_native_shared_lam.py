#!/usr/bin/env python3
"""Audit same-boot bare-metal LAM and CXL sharing; retain historical cohorts."""
import hashlib
import json
from pathlib import Path
import re

from capcxl_kernel_log import kernel_log_delta
from audit_capcxl_shared_malloc import archived_constants

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'results/shared-lam-native-20261022'
KERNEL = '6.18.0-rc5-capcxl-lam-20261017'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    def load(name):
        return json.loads((OUT / name).read_text())

    listed = {}
    for line in (OUT / 'SHA256SUMS').read_text().splitlines():
        digest, name = line.split('  ', 1)
        assert name not in listed and (OUT / name).resolve().is_relative_to(OUT)
        assert sha(OUT / name) == digest, name
        listed[name] = digest
    actual = {str(p.relative_to(OUT)) for p in OUT.rglob('*')
              if p.is_file() and p.name not in ('SHA256SUMS', 'audit.json')}
    assert set(listed) == actual
    deployment = ROOT / 'results/shared-malloc-20261021/deployment'
    prepared = json.loads((deployment / 'prepared.json').read_text())
    for name, digest in load('source-used/sha256.json').items():
        assert sha(OUT / 'source-used' / name) == digest
    SOURCES=archived_constants(OUT/'source-used/check_capcxl_shared_malloc.py')['SOURCES']
    pre, post = load('pre-reboot.json'), load('final-state.json')
    activation, native = load('activation/result.json'), load('native/result.json')
    boot, identity = load('activation/boot.json'), load('native/native-identity.json')
    image = load('image/image-evidence.json')
    assert pre['user_authorized_reboot'] and pre['boot_id'] != post['boot_id']
    assert pre['prepared_sha256'] == sha(deployment / 'prepared.json')
    assert pre['boot_files_verified'] == post['boot_files_verified'] == prepared['boot_files']
    assert boot['kernel'] == identity['kernel'] == post['kernel'] == KERNEL
    assert len({x['boot_id'] for x in (post, activation, native, boot, identity, image)}) == 1
    assert 'CONFIG_ADDRESS_MASKING=y' in post['lam_config']
    assert post['window_refcnt'] == 0 and post['dax_autoprobe'] == '0'
    assert not post['bound_dax']
    assert activation['passed'] and activation['native_cxl_hardware']
    assert activation['dax_autoprobe_left_disabled']
    assert image == load('activation/image.json')
    assert all(image[k] for k in ('current_image_verified', 'flash_sha256_verified', 'fpga_configured_normal'))
    assert image['card_serial'] == '9100125' and image['mode'] == 'native'
    assert image['host'] == load('image/host-before.stdout') == load('image/host-after.stdout')
    assert image['host']['boot_id'] == post['boot_id'] and image['host']['kernel'] == KERNEL
    profile = load('activation/profile.json')
    assert profile == activation['profile'] == json.loads((deployment / 'profile.json').read_text())
    assert image['current_image'] == profile['image']
    assert image['rbf_sha256'] == profile['rbf_sha256']
    modules = load('activation/modules.json')
    assert modules == identity['modules']
    for name, module in modules.items():
        rel = 'stage/' + module['path'].split('/stage/', 1)[1]
        assert module['sha256'] == prepared['modules'][rel]['sha256']
        assert module['srcversion'] == post['module_srcversions'][name]
    sources = load('native/source-sha256.json')
    assert set(sources['baseline']) == set(SOURCES)
    assert sources['baseline'] == sources['tested']
    for name in SOURCES:
        assert sha(OUT / 'native/source' / name) == sources['tested'][name]
    assert native['passed'] and native['lam_enabled'] and native['native_cxl_hardware']
    assert len(native['runs']) == 3
    for i, result in enumerate(native['runs']):
        log = (OUT / 'native' / ('native-%02d.log' % i)).read_text()
        rows = [json.loads(line.removeprefix('SHARED_MALLOC_RESULT '))
                for line in log.splitlines() if line.startswith('SHARED_MALLOC_RESULT ')]
        assert rows == [result]
        assert result['passed'] and result['lam_enabled'] and result['native_cxl_hardware'] and not result['model']
        assert result['owner_pid'] != result['recipient_pid']
        assert result['size_cases'] == 16 and result['allocations'] == 115
        assert result['minimum_requested_bytes'] == 1 and result['maximum_requested_bytes'] == 8192
        assert result['grants'] == 32 and result['withdrawals'] == 16
        assert result['hardware_granule_bytes'] == 4096 and result['cross_tag_alias_checks'] == 1024
        assert result['key_transport'] == 'grant_import_control_path'
        assert not result['per_load_tag_transport'] and not result['untrusted_os_enforcement']
    assert native['ceu'] == identity['ceu'] == activation['ceu'] == post['ceu']
    assert post['ceu']['state'] == 'ready' and post['ceu']['sat_live'] == 1
    for cohort, suffix in [('activation', '.stdout'), ('native', '.log')]:
        assert load(cohort + '/aer-before.json') == load(cohort + '/aer-after.json')
        delta = kernel_log_delta((OUT / cohort / ('dmesg-before' + suffix)).read_text(),
                                 (OUT / cohort / ('dmesg-after' + suffix)).read_text())
        assert delta == (OUT / cohort / 'new-dmesg.log').read_text()
        assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', delta, re.I)
    result = dict(passed=True, kernel=KERNEL, boot_id=post['boot_id'],
                  combined_native_lam_cxl_accepted=True, native_lam_cxl_runs=3,
                  object_sizes=16, hardware_granule_bytes=4096,
                  cross_tag_alias_checks_per_run=1024,
                  key_transport='grant/import control path', per_load_tag_transport=False,
                  untrusted_os_enforcement=False, archive_files=len(listed))
    (OUT / 'audit.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
