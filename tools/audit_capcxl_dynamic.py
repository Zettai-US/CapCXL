#!/usr/bin/env python3
"""Recompute the partial old-image baseline and complete DRAM control.

An evidence audit passing does not turn the failed hardware run into a pass.
The new object-directory image is not yet represented by this cohort.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SIZE = 33317453824


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def read(p):
    return json.loads(p.read_text())


def rows(p):
    return [json.loads(line) for line in p.read_text().splitlines() if line]


def audit(root):
    manifest = read(root/'manifest.json')
    assert manifest['hardware_candidate_deployed'] is False
    assert manifest['baseline_complete'] is False and manifest['dram_control_complete'] is True
    for name,digest in manifest['files'].items():
        assert sha(root/name) == digest, name
    for name,digest in manifest['uncompressed_log_sha256'].items():
        assert hashlib.sha256(gzip.decompress((root/name).read_bytes())).hexdigest() == digest
    assert (SIZE//1024)*32 == 1041170432
    assert SIZE % 2**21 == 0 and SIZE+1041170432+1114112 == 2**35
    assert SIZE+1041170432 <= 0x7fffff000 and 0x7fffff000+4096 == 2**35

    failed = root/'hardware/baseline-failure'
    control = root/'hardware/dram-31g'
    fmeta, dmeta = read(failed/'metadata.json'), read(control/'metadata.json')
    for key in ['boot_id','kernel','profile','image','modules','cpu','numa_node',
                'bytes','repeats','seed','ceu','governor']:
        assert fmeta[key] == dmeta[key], key
    assert dmeta['bytes'] == SIZE and dmeta['repeats'] == 3 and dmeta['cpu'] == 2
    assert dmeta['numa_node'] == 0 and dmeta['permission_scope'] == 'context_range'
    assert fmeta['permission_scope'] == 'existing_context_range_baseline'
    assert fmeta['ceu']['scope'] == dmeta['ceu']['scope'] == 'context_range'
    assert dmeta['external_object_metadata_enabled'] is False
    binary = '/root/capcxl-capacity-20261015/kernel7/driver/capcxl-memory-bench'
    assert fmeta['input_sha256'][binary] == dmeta['input_sha256'][binary]
    runner = '/root/capcxl-dynamic-20261016/tools/bench_capcxl_capacity.py'
    assert sha(root/'source/baseline-failure-runner.py') == fmeta['input_sha256'][runner]
    assert sha(root/'source/bench_capcxl_capacity.py') == dmeta['input_sha256'][runner]
    assert read(failed/'progress.json')['passed'] is False
    assert read(failed/'progress.json')['stages'][0]['returncode'] == 1
    events = rows(failed/'capcxl-journal.jsonl')
    assert not any(e['event'] in ('BENCHMARK_PASS','COLD_DEPENDENT_LOADS_PASS') for e in events)
    assert events[-1]['event'] == 'INTENT_POINTER_RING_INITIALIZE'
    raw = rows(failed/'capcxl.stdout')
    assert len(raw) == 7 and raw[0]['memory_kind'] == 'devdax'
    partial = {}
    for kernel,event in [('cold_scalar_read','COLD_SCALAR_READ_PASS'),
                         ('cached_store_and_writeback','CACHED_STORE_WRITEBACK_PASS')]:
        samples = sorted([r for r in raw[1:] if r['kernel'] == kernel],key=lambda r:r['iteration'])
        assert [r['iteration'] for r in samples] == list(range(3))
        assert [r['iteration'] for r in events if r['event'] == event] == list(range(3))
        values = []
        for row in samples:
            assert row['working_set_bytes'] == SIZE and row['elapsed_ns'] > 0
            value = SIZE/row['elapsed_ns']
            assert abs(value-row['useful_GB_s']) < .00000051
            values.append(value)
        partial[kernel] = dict(metric='useful_GB_s',per_run=values,median=statistics.median(values),
                              sample_validation='phase passed; enclosing CXL benchmark failed')
    for folder,after in [(failed,'aer-delayed-after-failure.json'),(control,'aer-after.json')]:
        before = read(folder/'aer-before.json')
        assert len(before) == 195 and before == read(folder/after)

    dram = read(control/'result.json')
    assert dram['passed'] is True and dram['hardware'] is False
    assert dram['working_set_bytes'] == SIZE and dram['aer_files_unchanged'] == 195
    assert rows(control/'ordinary-dram-journal.jsonl')[-1]['event'] == 'BENCHMARK_PASS'
    with tempfile.TemporaryDirectory() as tmp:
        output = Path(tmp)/'summary.json'
        subprocess.run([sys.executable,str(ROOT/'tools/summarize_capcxl_memory_bench.py'),
                        '--results',str(control/'ordinary-dram.stdout'),
                        '--journal',str(control/'ordinary-dram-journal.jsonl'),
                        '--output',str(output)],check=True,stdout=subprocess.DEVNULL)
        assert read(output) == read(control/'ordinary-dram-summary.json')
        assert read(output) == dram['measurements']['ordinary-dram']
    assert rows(root/'hardware/ring-audit.jsonl')[-1]['event'] == 'RING_AUDIT_FAILED'
    assert rows(root/'hardware/cell-test.jsonl')[-1]['event'] == 'CELL_MISMATCH'
    assert rows(root/'hardware/spare-cell-test.jsonl')[-1]['event'] == 'TARGETED_CELL_PASS'
    sim = {}
    for tool in ['verilator','vcs']:
        report = read(root/f'simulation/{tool}/object-directory.json')
        assert report['passed'] is True and len(report['cases']) == 3
        assert all(c['passed'] for c in report['cases'])
        sim[tool] = {}
        for case in report['cases']:
            hashes = {}
            for name,digest in case['source_sha256'].items():
                if Path(name).is_absolute():
                    assert Path(name).name == 'fifo_models.sv'
                    assert sha(root/f'simulation/{tool}/backend/fifo_models.sv') == digest
                    name = 'generated/fifo_models.sv'
                hashes[name] = digest
            sim[tool][case['top']] = hashes
    assert sim['verilator'] == sim['vcs'], 'Cross-simulator sources differ'
    csr_sources = []
    for tool in ['verilator','vcs']:
        csr = read(root/f'simulation/{tool}/csr/csr-fabric.json')
        assert csr['passed'] and csr['object_directory'] and csr['guard_boundary_passed']
        assert csr['native_memory'] and csr['capacity_bytes'] == 2**35
        csr_sources.append(csr['source_sha256'])
    assert csr_sources[0] == csr_sources[1]
    # Retain a failed routed iteration as a failure. Its passing crossing and
    # resource checks cannot substitute for setup closure or hardware tests.
    s13 = root/'iterations/s13'
    timing = read(s13/'timing_audit/summary.json')
    assert not timing['passed'] and not timing['timing_passed']
    assert timing['violating_pairs'] == 180181
    assert read(s13/'object-fit.json')['passed']
    for name in ['csr_cdc_audit/summary.json','key_cdc_audit/summary.json',
                 'key_cdc_audit/fifo-cdc.json','bar_cdc_audit/summary.json']:
        assert read(s13/name)['passed'], name
    pipeline_sources = []
    for tool in ['verilator','vcs']:
        directory = root/f'iterations/s14/simulation/{tool}'
        report = read(directory/'object-directory.json')
        expected = {'tb_capcxl_object_'+s for s in ['control','ceu','geometry','backend']}
        assert report['passed'] and {c['top'] for c in report['cases']} == expected
        hashes = {}
        for case in report['cases']:
            assert case['passed']
            for name,digest in case['source_sha256'].items():
                if Path(name).is_absolute():
                    assert Path(name).name == 'fifo_models.sv'
                    assert sha(directory/'backend/fifo_models.sv') == digest
                    name = 'generated/fifo_models.sv'
                if name in hashes:
                    assert hashes[name] == digest
                hashes[name] = digest
                saved = root/'iterations/s14/source'/name
                if saved.exists():
                    assert sha(saved) == digest
        csr = read(directory/'csr/csr-fabric.json')
        assert csr['passed'] and csr['object_directory'] and csr['guard_boundary_passed']
        assert csr['native_memory'] and csr['capacity_bytes'] == 2**35
        for name,digest in csr['source_sha256'].items():
            if name in hashes:
                assert hashes[name] == digest
            hashes[name] = digest
        pipeline_sources.append(hashes)
    assert pipeline_sources[0] == pipeline_sources[1]
    s14 = root/'iterations/s14'
    routed = read(s14/'timing_audit/summary.json')
    assert not routed['timing_passed'] and not routed['passed']
    pairs = list(csv.DictReader(io.StringIO(gzip.decompress(
        (s14/'timing_audit/violating_pairs.tsv.gz').read_bytes()).decode()), delimiter='\t'))
    assert len(pairs) == routed['violating_pairs'] == 33770
    assert all(p['check'] == 'setup' and float(p['slack_ns']) < 0 for p in pairs)
    assert min(float(p['slack_ns']) for p in pairs) == routed['worst_slack_ns']['setup'] == -0.290
    for name in ['csr_cdc_audit/summary.json','key_cdc_audit/summary.json',
                 'key_cdc_audit/fifo-cdc.json','bar_cdc_audit/summary.json']:
        assert read(s14/name)['passed'], name
    from check_capcxl_object_fit import parse_resources, PREFIX
    fitted = read(s14/'object-fit.json')
    fit_text = gzip.decompress((s14/'fit.rpt.gz').read_bytes())
    assert fitted['passed'] and fitted['report_sha256'] == hashlib.sha256(fit_text).hexdigest()
    assert fitted['directory_total'] == parse_resources(fit_text.decode())[PREFIX]
    assert fitted['directory_total']['m20ks'] == 37
    assert fitted['directory_total']['block_memory_bits'] == 34240
    storage_dir = root/'hardware/metadata-storage'
    storage = read(storage_dir/'result.json')
    assert storage['passed'] and storage['hardware'] and storage['exit_code'] == 0
    assert storage['profile'] == dmeta['profile'] and storage['boot_id'] == dmeta['boot_id']
    assert (storage['begin'],storage['end']) == (SIZE,SIZE+1041170432)
    assert storage['records_per_replica'] == 32536576 and storage['replicas'] == 2
    assert storage['passes'] == 3 and storage['checked_bytes'] == 3*1041170432
    assert storage['aer_files_unchanged'] == 195
    assert read(storage_dir/'aer-before.json') == read(storage_dir/'aer-after.json')
    storage_events = rows(storage_dir/'journal.jsonl')
    assert storage_events[-1]['event'] == 'METADATA_STORAGE_PASS'
    assert [e['iteration'] for e in storage_events if e['event']=='METADATA_PATTERN_PASS'] == [0,1,2]
    assert sha(root/'source/check_capcxl_metadata_storage.py') == read(storage_dir/'metadata.json')['source_sha256']
    storage_build = read(storage_dir/'build-manifest.json')
    assert storage_build['files']['capcxl-metadata-storage-test'] == read(storage_dir/'metadata.json')['binary_sha256']
    for name in ['capcxl_metadata_storage_test.c','capcxl_memory_bench.c']:
        assert sha(root/'source'/name) == storage_build['files'][name]
    retention = read(root/'synthesis/backend-retention.json')
    assert retention['passed'] and retention['wiring']['external_object_directory']
    synthesis = gzip.decompress((root/'synthesis/synthesis.rpt.gz').read_bytes())
    assert hashlib.sha256(synthesis).hexdigest() == retention['synthesis_report_sha256']
    cache_memory_bits = 0
    for channel in (0,1):
        directory = f'u_capcxl|g_object_directory.u_objects|g_stripe[{channel}].u_filter|u_directory'
        for suffix,bits in [('cache_data_rtl_0',16384),('cache_tag_rtl_0',736)]:
            hierarchy = directory+'|'+suffix
            matched = [line.split(';') for line in synthesis.decode().splitlines()
                       if len(line.split(';')) > 9 and line.split(';')[8].strip() == hierarchy]
            assert len(matched) == 1 and int(matched[0][4].strip()) == bits
            assert retention['object_directory_resources'][hierarchy]['block_memory_bits'] == bits
            cache_memory_bits += bits
    return dict(evidence_audit_passed=True,hardware_candidate_deployed=False,
        baseline_benchmark_passed=False,dram_control_passed=True,
        working_set_bytes=SIZE,working_set_GiB=SIZE/2**30,
        raw_capacity_bytes=2**35,metadata_bytes=1041170432,reserved_tail_bytes=2**35-SIZE,
        metadata_over_payload_percent=100*1041170432/SIZE,
        reserved_over_raw_percent=100*(2**35-SIZE)/2**35,
        old_image_partial_phases=partial,old_image_dependent_load_latency=None,
        dram=dram['measurements']['ordinary-dram']['measurements'],
        repeatable_bad_dpa=22543102464,retired_page=0x53fac7000,spare_page=0x7fffff000,
        synthesized_cache_data_and_tag_bits=cache_memory_bits,
        routed_s13_timing_passed=False,pipelined_s14_functional_passed=True,
        routed_s14_timing_passed=False,routed_s14_worst_setup_ns=-0.290,
        routed_s14_violating_pairs=len(pairs),routed_s14_scoped_cdc_passed=True,
        old_image_metadata_backing_store_passed=True,
        failure_root_cause='Not established: pattern-sensitive data corruption, no AER increment',
        scope='Single-thread software kernels, CPU 2 / NUMA 0, three repetitions. '
              'DRAM mapping page geometry not forced or captured. No new-directory hardware performance '
              'or isolated media latency. The CXL enclosing benchmark failed; its phase samples are diagnostics.',
        source_manifest_sha256=sha(root/'manifest.json'),audit_source_sha256=sha(Path(__file__)))


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--data',type=Path,default=ROOT/'results/dynamic-20261016')
    p.add_argument('--output',type=Path,required=True)
    a = p.parse_args()
    result = audit(a.data)
    a.output.parent.mkdir(parents=True,exist_ok=True)
    a.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:result[k] for k in ['evidence_audit_passed','baseline_benchmark_passed',
                                         'dram_control_passed','hardware_candidate_deployed']}))
