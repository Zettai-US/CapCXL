#!/usr/bin/env python3
"""Replay ABI-3 deployment, policy, full-payload and paired kernel evidence.

Consumes saved evidence only. A passing simulation or partial hardware run is
insufficient. Counter ratios cover entire benchmark children, not timed regions.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from accept_capcxl_object_directory import decode_record

ROOT = Path(__file__).resolve().parents[1]
RAW = 2**35
PAYLOAD = 33317453824


def audit(data):
    used = {}

    def raw(name):
        p = data/name
        if not p.exists():
            p = p.with_name(p.name+'.gz')
            value = gzip.decompress(p.read_bytes())
        else:
            value = p.read_bytes()
        used[str(p.relative_to(data))] = hashlib.sha256(p.read_bytes()).hexdigest()
        return value.decode()

    def read(name):
        return json.loads(raw(name))

    profile = read('native-hardware-profile.json')
    assert profile['abi'] == 3 and profile['capacity_bytes'] == RAW
    assert profile['payload_bytes'] == PAYLOAD
    activation = read('activation/state.json')
    full = read('full-acceptance/result.json')
    policy = read('object-acceptance/result.json')
    bench = read('benchmark/result.json')
    meta = read('benchmark/metadata.json')
    image = read('native-image-attestation/image-evidence.json')
    flash = read('flash/flash-verified.json')
    assembly = read('physical/assembly.json')
    timing = read('physical/timing_audit/summary.json')
    boot = image['boot_id']
    assert activation['state'] == 'FIRST_CACHELINES_PASS'
    assert activation['boot_id'] == boot and activation['bytes'] == PAYLOAD
    assert image == activation['image'] == full['image'] == meta['image']
    assert image['current_image_verified'] and image['flash_sha256_verified']
    assert flash['flash_sha256_verified'] and flash['all_other_entries_unchanged']
    assert profile['rbf_sha256'] == image['rbf_sha256'] == flash['sha256']
    assert profile['image'] == image['current_image'] == flash['image']
    assert profile['card_serial'] == image['card_serial'] == flash['card_serial']
    assert assembly['state'] == 'PACKAGED' and assembly['physical_timing_passed']
    assert any(a['sha256'] == profile['rbf_sha256'] for a in assembly['artifacts'])
    assert timing['timing_passed'] and timing['violating_pairs'] == 0
    assert timing['reset_sequence']['passed'] and timing['backend_retention']['passed']
    for name in ['csr_cdc_audit/summary.json','key_cdc_audit/summary.json',
                 'key_cdc_audit/fifo-cdc.json','bar_cdc_audit/summary.json']:
        assert read('physical/'+name)['passed']
    assert read('physical/object-fit.json')['passed']

    def ceu(value):
        assert value['abi'] == 3 and value['scope'] == 'object_directory'
        assert value['state'] == 'ready' and value['object_status'] == 6
        assert value['bytes'] == PAYLOAD and value['raw_bytes'] == value['hdm_bytes'] == RAW
        assert value['hpa'] == profile['hpa'] and value['sat_live'] == 1
        assert not value['pointer_tags']
        assert value['retired_dpa_page'] == 0x53fac7000 and value['spare_dpa_page'] == 0x7fffff000

    ceu(activation['ceu'])
    for folder, result, last_ceu in [('full-acceptance',full,'ceu_after'),
                                    ('object-acceptance',policy,'final_ceu'),
                                    ('benchmark',bench,'ceu_after')]:
        assert result['passed'] and result['hardware'] and result['boot_id'] == boot
        assert result['profile'] == profile
        before = read(folder+'/aer-before.json')
        assert before == read(folder+'/aer-after.json')
        assert len(before) == result['aer_files_unchanged'] >= 3
        assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
            r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',
            raw(folder+'/new-dmesg.log'),re.I)
        ceu(result[last_ceu])
    assert full['correctness_capacity_bytes'] == PAYLOAD and full['passes'] == 4
    expected_sizes = [2**p for p in (21,28,30,32,33,34)]+[PAYLOAD]
    stages = {s['name']:s for s in full['stages']}
    for size in expected_sizes:
        name = 'correctness-'+str(size)
        assert stages[name]['returncode'] == 0
        events = [json.loads(line) for line in raw('full-acceptance/'+name+'.jsonl').splitlines()]
        assert events[-1]['event'] == 'MEMORY_TEST_PASS' and events[-1]['end'] == size
        assert [(e['pass'],e['begin'],e['end']) for e in events if e['event']=='PATTERN_PASS'] == [
            (p,0,size) for p in range(4)]
        windows = [(0,128)]+[(2**p-64,2**p+64) for p in range(20,size.bit_length())
                            if 2**p <= size-64]+[(size-128,size)]
        assert [(e['begin'],e['end']) for e in events if e['event']=='SUBWORD_PASS'] == windows

    # Reconstruct policy decisions and the 32-line direct-mapped cache from
    # the command trace, independently of the acceptance script's pass flag.
    records, cache, previous = {}, {}, None
    probes = updates = 0
    default = dict(valid=1,rights=3,host=1,lower=0,upper=1024,generation=1)
    for stage in policy['stages']:
        if 'status' not in stage:
            assert stage['passed']
            continue
        name, status = stage['name'], stage['status']
        assert read('object-acceptance/'+name+'.stdout') == status
        argv = read('object-acceptance/'+name+'-intent.json')['argv']
        command, args = argv[2], [int(a) for a in argv[3:-1]]
        assert status['abi'] == 3 and status['object_status'] == 6
        counters = status['object_counters']
        assert len(counters) == 2
        if command == 'object-check':
            index, host, write, offset = args
            record = records.get(index,default)
            allowed = bool(record['valid'] and record['host'] == host and
                record['rights'] & (2 if write else 1) and offset >= record['lower'] and
                offset+64 <= record['upper'])
            assert status['object_readback'] == [int(allowed),0,int(allowed),0]
            line = index//4
            hit = cache.get(line % 32) == line
            cache[line % 32] = line
            assert previous is not None
            for before,after in zip(previous,counters):
                for key,expected in dict(lookups=1,hits=int(hit),misses=int(not hit),
                                          fills=int(not hit),denied=int(not allowed),invalidations=0).items():
                    assert after[key]-before[key] == expected,(name,key)
            probes += 1
        elif command in ('object-read','object-set','object-invalidate'):
            cache.clear()
            if previous is not None:
                for before,after in zip(previous,counters):
                    assert after['invalidations']-before['invalidations'] == 1
                    assert all(after[k]==before[k] for k in ['lookups','hits','misses','fills','denied'])
            if command == 'object-set':
                index,host,rights,lower,upper,generation = args
                records[index] = dict(valid=1,host=host,rights=rights,lower=lower,upper=upper,generation=generation)
                updates += 1
            if command == 'object-read':
                index, = args
                rb = status['object_readback']
                assert rb[:2] == rb[2:]
                observed = decode_record(*rb[:2],index)
                if index not in records:
                    assert dict(observed,generation=1) == default
                    records[index] = observed
                assert observed == records[index]
        else:
            assert command == 'resume'
        previous = counters
    assert probes == 54 and updates == 18
    assert policy['objects'] == [0,0x53fac7000 >> 10,PAYLOAD//1024-1]
    quarantine = [json.loads(s) for s in raw('object-acceptance/quarantine.jsonl').splitlines()]
    assert quarantine[-1]['event'] == 'TARGETED_CELL_PASS'

    assert bench['working_set_bytes'] == meta['bytes'] == PAYLOAD
    assert bench['repeats'] == meta['repeats'] == 3
    assert meta['boot_id'] == boot and meta['profile'] == profile
    assert meta['cpu'] == 2 and meta['numa_node'] == 0 and meta['seed'] == 20261016
    assert meta['permission_scope'] == 'object_directory' and meta['external_object_metadata_enabled']
    assert set(bench['measurements']) == {'capcxl','ordinary-dram'}
    deltas = {}
    for backend,kind in [('capcxl','devdax'),('ordinary-dram','ordinary_dram')]:
        summary = read('benchmark/'+backend+'-summary.json')
        assert summary == bench['measurements'][backend]
        assert summary['configuration']['memory_kind'] == kind
        with tempfile.TemporaryDirectory() as tmp:
            td=Path(tmp)
            for suffix in ['.stdout','-journal.jsonl']:
                (td/(backend+suffix)).write_text(raw('benchmark/'+backend+suffix))
            subprocess.run([sys.executable,str(ROOT/'tools/summarize_capcxl_memory_bench.py'),
                '--results',str(td/(backend+'.stdout')),'--journal',str(td/(backend+'-journal.jsonl')),
                '--output',str(td/'result.json')],check=True,stdout=subprocess.DEVNULL)
            assert json.loads((td/'result.json').read_text()) == summary
        count = read('benchmark/'+backend+'-object-counters.json')
        delta = [{k:a[k]-b[k] for k in a} for b,a in zip(count['before'],count['after'])]
        assert delta == count['delta'] and len(delta) == 2
        for row in delta:
            assert all(v>=0 for v in row.values())
            assert row['lookups'] == row['hits']+row['misses'] and row['misses'] == row['fills']
            assert row['denied'] == row['invalidations'] == 0
            assert (row['lookups']>0) if backend=='capcxl' else all(v==0 for v in row.values())
        deltas[backend] = delta
    metrics = {n:v['measurements'] for n,v in bench['measurements'].items()}
    slowdown = {k:(metrics['capcxl'][k]['median_across_runs']/v['median_across_runs']
                  if v['metric']=='mean_ns_per_dependent_load' else
                  v['median_across_runs']/metrics['capcxl'][k]['median_across_runs'])
                for k,v in metrics['ordinary-dram'].items()}
    return dict(passed=True,hardware_measured=True,boot_id=boot,profile=profile,
        physical_capacity_bytes=RAW,payload_bytes=PAYLOAD,metadata_bytes=1041170432,
        policy_probes=probes,policy_updates=updates,correctness_sizes=expected_sizes,
        measurements=metrics,slowdown_vs_same_boot_dram=slowdown,
        whole_child_cache_counters=deltas,full_vendor_signoff=assembly['full_signoff'],
        scope='Single-host laboratory result; software-kernel means include mapping and TLB effects. '
              'Metadata counters include initialization/validation. No isolated CEU overhead or per-process identity claim.',
        data_sha256=used)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--data',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a = p.parse_args()
    result = audit(a.data.resolve())
    a.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:result[k] for k in ['passed','hardware_measured','payload_bytes','policy_probes']}))
