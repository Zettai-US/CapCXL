#!/usr/bin/env python3
"""Replay the separate 32 GiB laboratory cohort without accessing hardware."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import statistics

ROOT = Path(__file__).resolve().parents[1]


def audit(data):
    used = {}

    def raw(name):
        content = (data/name).read_bytes()
        used[name] = hashlib.sha256(content).hexdigest()
        return content.decode()

    def read(name):
        return json.loads(raw(name))

    def clean_log(name):
        assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
            r'AER:.*error|EDAC.*error|CXL.*error|WARNING:|BUG:|Oops:|general protection fault',raw(name),re.I)

    profile = read('native-hardware-profile.json')
    accepted = read('full-acceptance/result.json')
    activation = read('activation/state.json')
    image = read('native-image-attestation/image-evidence.json')
    flash = read('flash-s11/flash-verified.json')
    size = 2**35
    boot = accepted['boot_id']
    assert profile['capacity_bytes'] == size
    assert accepted['passed'] and accepted['hardware'] and accepted['native_capcxl_memory']
    assert accepted['profile'] == profile and accepted['correctness_capacity_bytes'] == size
    assert image == accepted['image'] == activation['image']
    assert activation['state'] == 'FIRST_CACHELINES_PASS'
    assert activation['bytes'] == size and activation['boot_id'] == boot == image['boot_id']
    assert image['current_image_verified'] and image['flash_sha256_verified']
    assert image['rbf_sha256'] == profile['rbf_sha256'] == flash['sha256']
    assert flash['flash_sha256_verified'] and flash['all_other_entries_unchanged']
    assert image['current_image'] == profile['image'] == flash['image']
    assert image['card_serial'] == profile['card_serial'] == flash['card_serial']

    def ceu(value):
        assert value['state'] == 'ready' and value['scope'] == 'context_range'
        assert value['bytes'] == size and value['hpa'] == profile['hpa']
        assert value['sat_live'] == 1 and value['pointer_tags'] is False

    ceu(activation['ceu'])
    ceu(accepted['ceu_after'])
    aer = read('full-acceptance/aer-before.json')
    assert aer == read('full-acceptance/aer-after.json')
    assert len(aer) == accepted['aer_files_unchanged']
    assert not accepted['new_hardware_errors']
    clean_log('full-acceptance/new-dmesg.log')
    stages = {r['name']: r for r in accepted['stages']}
    capacities = [2**p for p in (21,28,30,32,33,34,35)]
    for capacity in capacities:
        name = f'correctness-{capacity}'
        assert stages[name]['returncode'] == 0
        events = [json.loads(line) for line in raw(f'full-acceptance/{name}.jsonl').splitlines()]
        assert events[-1]['event'] == 'MEMORY_TEST_PASS' and events[-1]['end'] == capacity
        assert not any(e['event'] == 'MISMATCH' for e in events)
        patterns = [e for e in events if e['event'] == 'PATTERN_PASS']
        assert [(e['pass'],e['begin'],e['end']) for e in patterns] == [(p,0,capacity) for p in range(4)]
        expected = [(0,128)] + [(2**p-64,2**p+64) for p in range(20,capacity.bit_length()) if 2**p <= capacity-64] + [(capacity-128,capacity)]
        assert [(e['begin'],e['end']) for e in events if e['event'] == 'SUBWORD_PASS'] == expected
        assert stages[name]['subword_ranges'] == [list(r) for r in expected]
        assert f'MEMORY_TEST_PASS bytes={capacity}' in raw(f'full-acceptance/{name}.stdout')

    for backend in ('capcxl','ordinary-dram'):
        summary = read(f'full-acceptance/{backend}-summary.json')
        assert summary == accepted['measurements'][backend] and summary['passed']
        for name, digest in summary['input_sha256'].items():
            raw('full-acceptance/'+name)
            assert used['full-acceptance/'+name] == digest
        records = [json.loads(s) for s in raw(f'full-acceptance/{backend}.stdout').splitlines()]
        assert records[0] == summary['configuration'] and len(records) == 16
        for kernel, observation in summary['measurements'].items():
            samples = sorted([r for r in records[1:] if r['kernel'] == kernel],key=lambda r:r['iteration'])
            assert [r['iteration'] for r in samples] == list(range(5))
            values = [r['elapsed_ns']/r['accesses'] if r['accesses'] else r['working_set_bytes']/r['elapsed_ns'] for r in samples]
            assert values == observation['per_run']
            assert statistics.median(values) == observation['median_across_runs']

    workloads = read('capacity-workloads/result.json')
    manifest = read('capacity-workloads/manifest.json')
    source_pins = read('sources/SHA256.json')
    for name, digest in source_pins.items():
        raw('sources/'+name)
        assert used['sources/'+name] == digest
    for name, digest in manifest['source_sha256'].items():
        if '/source/' in name:
            assert source_pins[name.split('/source/',1)[1]] == digest
    transfer = read('userspace-transfer.json')['source_sha256']
    assert transfer['sw/workloads/hybrid_shared.cpp'] == source_pins['sw/workloads/hybrid_shared.cpp']
    update = read('userspace-high-subword/stage-update.json')
    metadata = read('full-acceptance/metadata.json')
    assert metadata['binaries']['capcxl-memory-test'] == update['new_binary_sha256']
    assert source_pins['tools/accept_capcxl_kernel7.py'] == update['acceptance_script_sha256']
    assert workloads['passed'] and workloads['hardware'] and workloads['profile'] == profile
    assert workloads['physical_capacity_bytes'] == size and workloads['performance_target_measured'] is False
    assert manifest['profile'] == profile and manifest['processes'] == 4
    rows = workloads['cases']
    assert [r['name'] for r in rows] == ['reserved-matched','compact-matched','compact-full-1024','compact-full-4096','compact-full-16384']

    def guard(folder, binary_sha):
        before = read(folder+'/before.json')
        result = read(folder+'/result.json')
        assert result['passed'] and result['exit_code'] == 0
        assert result['aer_unchanged'] and result['boot_unchanged']
        assert before['boot'] == boot and before['image'] == image
        assert before['aer'] == aer and before['backend'] == 'dax'
        assert before['executable_sha256'] == binary_sha
        ceu(before['ceu']); ceu(result['ceu'])
        clean_log(folder+'/new-dmesg.log')
        return before, result

    build = read('workload-build.json')['binaries']
    for r in rows:
        folder = 'capacity-workloads/'+r['name']
        actual = read(folder+'/stdout')
        for key, value in actual.items():
            assert r[key] == value, (r['name'],key)
        for name, digest in r['evidence_sha256'].items():
            raw(folder+'/'+name)
            assert used[folder+'/'+name] == digest
        sha = next(v for k,v in build.items() if k.endswith('/hybrid-'+str(r['payload_bytes_per_object'])))
        before, _ = guard(folder,sha)
        assert before['threads'] == 4
        assert r['passed'] and r['hardware'] and r['cross_process_oracle'] and r['independent_mappings']
        assert r['canonical_backend'] == 'dax' and r['placement'] == 'tier'
        assert r['reads']+r['writes'] == 4*manifest['operations_per_process']
        assert r['version_sum'] == r['writes'] and r['processes'] == 4
        n, payload, record = r['objects'],r['payload_bytes_per_object'],r['record_bytes']
        assert record == payload+64 and r['record_metadata_bytes'] == n*64
        assert r['logical_payload_bytes'] == n*payload
        assert r['canonical_objects'] == (n-r['shared_hot_objects'] if r['canonical_layout'] == 'compact' else n)
        assert r['canonical_mapped_bytes'] == ((r['canonical_objects']*record+2**21-1)//2**21)*2**21 <= size
        assert r['control_scratch_budget_bytes'] == 4096+5*65536
        assert r['shared_hot_mapped_bytes'] == ((n*payload//2-r['control_scratch_budget_bytes'])//4096)*4096
        assert r['shared_hot_objects'] == r['shared_hot_mapped_bytes']//record
        assert r['aggregate_dram_bytes'] == r['shared_hot_mapped_bytes']+r['control_scratch_budget_bytes']
        assert r['aggregate_dram_bytes'] <= r['dram_budget_bytes'] == n*payload//2
        assert r['total_reserved_bytes'] == r['canonical_mapped_bytes']+r['aggregate_dram_bytes']
        assert r['capacity_overhead_bytes'] == r['total_reserved_bytes']-n*payload
        assert r['capacity_overhead_fraction'] == r['capacity_overhead_bytes']/(n*payload)
    assert rows[0]['objects'] == rows[1]['objects']
    saved = rows[0]['canonical_mapped_bytes']-rows[1]['canonical_mapped_bytes']
    assert saved == workloads['matched_cxl_reservation_saved_bytes'] > 0
    assert [r['objects'] for r in rows[2:]] == [59651745,16268656,4161748]

    tigon_build = read('tigon-capacity-build-v2.json')['sha256']
    for name, digest in tigon_build.items():
        if '/source/' in name:
            assert source_pins[name.split('/source/',1)[1]] == digest
    tigon_sha = next(v for k,v in tigon_build.items() if k.endswith('/tigon-capacity-test'))
    guard('tigon-capacity',tigon_sha)
    intent = read('tigon-capacity-intent.json')
    assert intent['environment']['CAPCXL_ARENA_BYTES'] == str(size)
    assert intent['environment']['CAPCXL_DIR_CAPACITY'] == '4096'
    assert intent['app_check'] == '1'
    assert 'TIGON_CAPACITY_PASS bytes=34359738368 allocated_payload_bytes=33285996544 objects=31' in raw('tigon-capacity/stdout')

    for seed in (10,11):
        prefix = f'physical/seed{seed}/'
        timing = read(prefix+'timing_audit/summary.json')
        source = read(prefix+'source-verification.json')
        assert timing['timing_passed'] and source['passed'] and source['actual_fitter_seed'] == seed
        assert not timing['device_model']['passed'] and not timing['passed']
        assert all(s >= 0 for s in timing['worst_slack_ns'].values())
        for name in ('csr_cdc_audit/summary.json','key_cdc_audit/summary.json','key_cdc_audit/fifo-cdc.json','bar_cdc_audit/summary.json'):
            assert read(prefix+name)['passed']
    package = read('physical/assembly.json')
    assert package['state'] == 'PACKAGED' and package['physical_timing_passed'] and not package['full_signoff']
    assert any(a['sha256'] == profile['rbf_sha256'] for a in package['artifacts'])
    memmap = read('host-memmap-bind-observation.json')
    assert memmap['boot_id'] == boot and memmap['capacity_bytes'] == size
    delta = memmap['global_vmstat_memmap']['nr_memmap_pages']
    assert delta['after']-delta['before'] == delta['delta'] == 32768
    return dict(passed=True,hardware_measured=True,physical_capacity_bytes=size,
        boot_id=boot,profile=profile,correctness_sizes=capacities,patterns_per_size=4,
        full_capacity_partial_write_windows=17,hybrid_cases=len(rows),tigon_allocated_payload_bytes=31*2**30,
        matched_cxl_reservation_saved_bytes=saved,aer_files_unchanged=len(aer),
        observed_global_memmap_backing_delta_bytes=32768*4096,
        performance_target_measured=False,independent_per_object_hardware_policy=False,
        full_vendor_signoff=False,data_sha256=used,
        scope='Single-host laboratory capacity/correctness; explicit application allocation budget excludes baseline runtime/OS RAM. Native policy is a privileged context. Global memmap delta is not total OS/CEU metadata.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--data',type=Path,default=ROOT/'results/capacity-20261015/hardware')
    a = p.parse_args()
    result = audit(a.data)
    (a.data/'audit.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k != 'data_sha256'},indent=2))


if __name__ == '__main__':
    main()
