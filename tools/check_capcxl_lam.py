#!/usr/bin/env python3
"""Destructive, exclusive native LAM / CapCXL data-path acceptance.

Tests bounded DAX windows on the existing ABI-2 image. This does not assert
per-pointer key delivery or enforcement. Run only with no active DAX users.
"""
import argparse
import fcntl
import gzip
import hashlib
import json
import mmap
import os
from pathlib import Path
import re
import struct
import subprocess
import time
from capcxl_hardware_profile import load_profile
from capcxl_kernel_log import kernel_log_delta

KERNEL = '6.18.0-rc5-capcxl-lam-20261017'
MASK64 = 2**64 - 1


def pattern(word):
    x = word ^ ((0x9e3779b97f4a7c15 * 3) & MASK64)
    x = ((x ^ (x >> 30)) * 0xbf58476d1ce4e5b9) & MASK64
    x = ((x ^ (x >> 27)) * 0x94d049bb133111eb) & MASK64
    return x ^ (x >> 31)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('profile', 'activation', 'binary', 'output'):
        p.add_argument('--' + name, type=Path, required=True)
    a = p.parse_args()
    assert os.geteuid() == 0 and os.uname().release == KERNEL
    profile = load_profile(a.profile)
    assert profile.get('abi', 2) == 2 and profile['capacity_bytes'] == 2**35
    boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
    active = json.loads((a.activation/'state.json').read_text())
    assert active['state'] == 'FIRST_CACHELINES_PASS' and active['boot_id'] == boot
    assert active['kernel'] == KERNEL and active['image']['rbf_sha256'] == profile['rbf_sha256']
    assert json.loads((a.activation/'hardware-profile.json').read_text()) == profile
    modules = json.loads((a.activation/'modules.json').read_text())
    lock = open('/run/lock/capcxl-0000:3b:00.0.lock', 'a')
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    pf = Path('/sys/bus/pci/devices/0000:3b:00.0')
    dax = Path('/sys/bus/dax/devices/dax0.0')

    def save(name, value):
        with (out/name).open('w') as f:
            json.dump(value, f, indent=2); f.write('\n'); f.flush(); os.fsync(f.fileno())

    def preflight():
        assert Path('/proc/sys/kernel/random/boot_id').read_text().strip() == boot
        assert (pf/'driver').resolve().name == 'capcxl_memory'
        assert (dax/'driver').resolve().name == 'device_dax'
        assert int((dax/'resource').read_text(), 0) == profile['hpa']
        assert int((dax/'size').read_text()) == 2**35
        assert int((dax/'align').read_text()) == 2**21
        assert (dax/'memmap_on_memory').read_text().strip() == '0'
        assert not Path('/sys/module/kmem').exists()
        assert subprocess.run(['fuser', '/dev/dax0.0'], capture_output=True).returncode == 1
        for name, info in modules.items():
            assert (Path('/sys/module')/name/'srcversion').read_text().strip() == info['srcversion']
            assert hashlib.sha256(Path(info['path']).read_bytes()).hexdigest() == info['sha256']
        ceu = json.loads((pf/'ceu_check').read_text())
        assert ceu['abi'] == 2 and ceu['scope'] == 'context_range' and ceu['state'] == 'ready'
        assert ceu['bytes'] == 2**35 and ceu['hpa'] == profile['hpa'] and ceu['sat_live'] == 1
        assert ceu['pointer_tags'] is False
        for line in Path('/proc/iomem').read_text().splitlines():
            m = re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
            if m:
                lo, hi = (int(v, 16) for v in m.groups())
                assert not (lo < profile['hpa'] + 2**35 and hi >= profile['hpa'])
        return ceu

    def aer():
        values = {str(f): f.read_text() for f in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        assert all(str(pf/('aer_dev_' + k)) in values for k in ('correctable', 'nonfatal', 'fatal'))
        return values

    config = gzip.decompress(Path('/proc/config.gz').read_bytes()).decode()
    assert all('CONFIG_' + k + '=y\n' in config for k in ('ADDRESS_MASKING', 'CPU_MITIGATIONS'))
    (out/'kernel.config').write_text(config)
    ceu = preflight(); before = aer()
    logs = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
    (out/'dmesg-before.log').write_text(logs); save('aer-before.json', before)
    # ABI 2 has a reproducible bad cell at 0x53fac7200. These selected windows
    # do not cover it; passing is not a claim of full 32 GiB correctness.
    windows = [(0, 2**21), (0, 2**26), (2**34, 2**26), (2**35 - 2**26, 2**26)]
    for offset, size in windows:
        assert not offset <= 0x53fac7200 < offset + size
    save('metadata.json', dict(boot_id=boot, kernel=KERNEL, profile=profile, modules=modules,
        ceu=ceu, windows=windows, binary_sha256=hashlib.sha256(a.binary.read_bytes()).hexdigest(),
        runner_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        scope='Native CPU LAM to device-DAX data path; no per-pointer CEU key transport',
        full_capacity_correctness=False, pointer_key_enforcement=False))
    results = []; start = time.monotonic()
    try:
        for index, window in enumerate([None] + windows):
            preflight()
            args = ['--dram'] if window is None else ['--dax', '/dev/dax0.0', *map(str, window)]
            argv = ['numactl', '--membind=0', '--physcpubind=2', str(a.binary.resolve()), *args]
            save(f'test-{index}-intent.json', dict(argv=argv, boot_id=boot))
            r = subprocess.run(argv, capture_output=True, text=True, timeout=900)
            (out/f'test-{index}.stdout').write_text(r.stdout)
            (out/f'test-{index}.stderr').write_text(r.stderr)
            assert r.returncode == 0, f'test {index} failed'
            lines = [x.removeprefix('LAM_RESULT ') for x in r.stdout.splitlines() if x.startswith('LAM_RESULT ')]
            assert len(lines) == 1
            result = json.loads(lines[0])
            assert result['passed'] and result['lam_off_fault_verified'] and result['tag_variants'] == 64
            assert result['cross_tag_alias_checks'] == 4096 and result['atomics'] == 64
            assert result['all_tags_alias_same_storage'] and not result['pointer_key_enforcement']
            if window:
                offset, size = window
                assert result['offset'] == offset and result['bytes'] == size
                # Independent, canonical-address readback from a separate process
                # whose mm never enabled LAM; validate every word left by C code.
                with open('/dev/dax0.0', 'rb', buffering=0) as device:
                    with mmap.mmap(device.fileno(), size, flags=mmap.MAP_SHARED,
                                   prot=mmap.PROT_READ, offset=offset) as memory:
                        for i, (word,) in enumerate(struct.iter_unpack('<Q', memory)):
                            assert word == pattern(i), f'canonical readback failed at {offset + 8*i:#x}'
                result['independent_canonical_readback_bytes'] = size
            assert aer() == before, 'AER counters changed'
            preflight(); results.append(result)
            save(f'test-{index}-result.json', result)
            print('LAM_TEST_PASS', index, flush=True)
        afterlog = subprocess.check_output(['dmesg', '--time-format', 'raw'], text=True)
        (out/'dmesg-after.log').write_text(afterlog)
        delta = kernel_log_delta(logs, afterlog); (out/'new-dmesg.log').write_text(delta)
        assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|'
                             r'EDAC.*error|BUG:|Oops:|WARNING:|general protection fault', delta, re.I)
        after = aer(); save('aer-after.json', after); assert after == before
        save('result.json', dict(passed=True, native_lam_device_dax=True, boot_id=boot, kernel=KERNEL,
            tests=results, aer_files_unchanged=len(before), seconds=time.monotonic()-start,
            full_capacity_correctness=False, pointer_key_enforcement=False))
        print('NATIVE_LAM_CAPCXL_DATA_PATH_PASS', flush=True)
    except BaseException as e:
        save('failure.json', dict(passed=False, error=str(e), seconds=time.monotonic()-start))
        raise


if __name__ == '__main__':
    main()
