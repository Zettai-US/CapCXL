#!/usr/bin/env python3
"""Audit the revised window-command RTL; no board acceptance is implied."""
import argparse
import csv
import hashlib
import json
import re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(report, directory):
    for name, expected in report.get('source_sha256', {}).items():
        relative = name if name.startswith('rtl/') else (
            'rtl/' + name.split('/rtl/', 1)[1] if '/rtl/' in name else None)
        path = ROOT / relative if relative else directory / Path(name).name
        assert sha(path) == expected, str(path)


def pipeline_evidence(directory, manifest):
    expected = {(sim, name) for sim in ['verilator', 'vcs'] for name in
                ['core-mc', 'core-axi', 'pipelines', 'native-32g', 'read-window',
                 'pipelines-omit-end-bound', 'pipelines-live-top',
                 'pipelines-stale-idle', 'pipelines-ignore-byte-mask']}
    found = set()
    oracles = {'omit-end-bound': 'CEU_PIPELINE_ORACLE',
               'live-top': 'CEU_PIPELINE_ORACLE',
               'stale-idle': 'POLICY_STALE_IDLE',
               'ignore-byte-mask': 'POLICY_BYTE_FORWARD'}
    for entry in manifest['additional_reports']:
        path = ROOT / entry['path']
        assert entry['passed'] and sha(path) == entry['sha256']
        report = json.loads(path.read_text())
        found.add((report['simulator'], path.parent.name))
        assert report.get('passed', True)
        sources(report, path.parent)
        for case in report.get('cases', []):
            assert case['passed']
            sources(case, path.parent)
        if report.get('negative_control'):
            mutation = report['mutation']
            assert path.parent.name == 'pipelines-' + mutation
            assert len(report['cases']) == 1
            case = report['cases'][0]
            log = (path.parent / case['top'] / 'run.log').read_text()
            # VCS may return zero after $fatal; require the semantic failure
            # and absence of the positive completion marker in both tools.
            assert oracles[mutation] in log
            if report['simulator'] == 'verilator':
                assert case['simulator_exit_code'] != 0
            assert 'Fatal:' in log or 'Error' in log
            assert 'CEU_PIPELINE_PASS ' not in log and 'MEMORY_CONTROL_PASS:' not in log
        elif path.name == 'correctness.json':
            assert len(report['cases']) == (35 if report['mc_frontend'] else 32)
            for case in report['cases']:
                assert case['simulator_exit_code'] == 0
                assert (path.parent / case['log']).is_file()
        elif path.name == 'board-pipelines.json':
            assert len(report['cases']) == 3
            evidence = '\n'.join(x for c in report['cases'] for x in c['evidence'])
            assert 'compared=1278 denied=885 blocked=3724 reset_discarded=4 all_reasons=1' in evidence
            assert 'policy_pending_read byte_masks stale_idle resume_order pending_reset' in evidence
        elif path.name == 'backend.json':
            assert report['native_memory'] and report['capacity_bytes'] == 34359738368
            if path.parent.name == 'read-window':
                assert report['read_depth'] == 4 and report['lookup_cache_entries'] == 4
                assert report['read_window_test']
            else:
                assert report['sparse_capacity'] and report['extended_policy']
    assert found == expected

    admission = directory / 'admission-proof-v2'
    report = json.loads((admission / 'formal.json').read_text())
    assert report['passed'] and report['read_depth'] == 1
    sources(report, admission)
    assert len(report['experiments']) == 9
    for case in report['experiments']:
        assert case['expectation_met'] and case['exit_code'] == 0
        log = (admission / case['log']).read_text()
        marker = ('Induction step proven: SUCCESS!' if case['type'] == 'inductive_proof'
                  else 'SAT proof finished - model found: FAIL!' if case['type'] == 'negative_control'
                  else 'SAT solving finished - model found:')
        assert marker in log
    footprint = directory / 'footprint-proof-v2'
    report = json.loads((footprint / 'equivalence.json').read_text())
    assert report['passed'] and report['split_board_footprint']
    assert report['registered_stage_alignment_proved'] is False
    assert len(report['experiments']) == 11
    for name, expected in report['source_sha256'].items():
        path = (footprint / 'reference-interceptor.sv' if '/board-s18/' in name
                else ROOT / 'rtl' / Path(name).name)
        assert sha(path) == expected
    for case in report['experiments']:
        assert case['passed']
        marker = ('SAT proof finished - no model found: SUCCESS!' if case['name'].startswith('current-')
                  else 'SAT proof finished - model found: FAIL!')
        assert marker in (footprint / case['log']).read_text()
    return len(found)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--directory',type=Path,default=ROOT/'results/windows-pipeline-20261020/v21')
    a=p.parse_args(); d=a.directory.resolve()
    artifacts=json.loads((d.parent/'artifacts.json').read_text())
    assert artifacts['hardware_evidence'] is False
    for name,expected in artifacts['files'].items():
        path=(d.parent/name).resolve()
        assert path.is_relative_to(d.parent)
        assert sha(path)==expected,name
    manifest=json.loads((d/'functional.json').read_text())
    assert manifest['passed'] and manifest['hardware_evidence'] is False
    seen=set()
    for entry in manifest['reports']:
        assert entry['passed'] is True
        path=ROOT/entry['path']; assert sha(path)==entry['sha256']
        report=json.loads(path.read_text()); assert report['passed'] and not report.get('negative_control')
        if path.name=='object-directory.json':
            assert report['mapping_windows'] and len(report['cases'])==4
            assert any('transactions=3970 denied=1173' in x for x in report['cases'][-1]['evidence'])
        if path.name=='csr-fabric.json':
            assert report['mapping_windows'] and report['guard_boundary_passed']
            assert any('timed-out pending write cancelled before late target acceptance' in x
                       for x in report['evidence'])
        if path.name=='mapping-windows.json':
            assert any('pending_write_abort=2 reset_cancels_command=1' in x for x in report['evidence'])
            assert any('queries=188 denials=119 commands=162' in x and
                       'generation_64bit_carry_and_saturation=1' in x for x in report['evidence'])
            assert any('WINDOW_CSR_PIPELINE_PASS commit_snapshot=1 simultaneous_slot_write=1 '
                       'consecutive_reads=4 reset_flush=2' in x for x in report['evidence'])
        for case in [report,*report.get('cases',[])]:
            assert case['passed']
            for name,expected in case.get('source_sha256',{}).items():
                relative=name if name.startswith('rtl/') else (
                    'rtl/'+name.split('/rtl/',1)[1] if '/rtl/' in name else None)
                if relative: assert sha(ROOT/relative)==expected,relative
        sim=report.get('simulator',report.get('cases',[{}])[0].get('simulator'))
        seen.add((sim,path.name))
    assert seen=={(s,n) for s in ['verilator','vcs'] for n in
                  ['mapping-windows.json','object-directory.json','csr-fabric.json']}
    negatives=0
    for sim in ['verilator','vcs']:
        for mutation in ['short-key','ignore-rights','wrong-backing','early-revoke','short-generation',
                         'csr-live-generation','csr-live-address','csr-reset-pending']:
            directory=d/sim/('table-'+mutation)
            r=json.loads((directory/'mapping-windows.json').read_text())
            assert r['passed'] and r['negative_control'] and r['mutation']==mutation
            assert r['mutation_base_sha256']==sha(ROOT/'rtl/capcxl_mapping_windows.sv')
            text=(directory/'run.log').read_text()
            assert r['oracle'] in text and 'MAPPING_WINDOWS_PASS ' not in text
            assert 'Fatal:' in text or 'Error' in text
            hashes=[v for k,v in r['source_sha256'].items() if Path(k).name=='capcxl_mapping_windows.sv']
            assert hashes==[sha(directory/'capcxl_mapping_windows.sv')]
            for name,expected in r['source_sha256'].items():
                if name.startswith('rtl/'):
                    assert sha(ROOT/name)==expected,name
            negatives+=1
    reset_sims=set()
    for entry in manifest['reset_reports']:
        path=ROOT/entry['path'];assert entry['passed'] and sha(path)==entry['sha256']
        r=json.loads(path.read_text());assert r['passed']
        sources(r,path.parent)
        log=(path.parent/'run.log').read_text()
        assert 'RESET_PASS: 200 assertions,' in log
        assert 'Fatal:' not in log and 'RESET_EXTENSION:' not in log
        reset_sims.add(r['simulator'])
    assert reset_sims=={'verilator','vcs'}
    late_write_sims=set()
    for entry in manifest['csr_negative_controls']:
        path=ROOT/entry['path'];assert entry['passed'] and sha(path)==entry['sha256']
        r=json.loads(path.read_text())
        assert r['negative_control'] and r['mutation']=='late-write'
        assert r['expectation_met'] and r['passed'] is False
        assert r['mutation_base_sha256']==sha(ROOT/'rtl/capcxl_csr_fabric.sv')
        sources(r,path.parent)
        log=(path.parent/'run.log').read_text()
        assert 'CSR_LATE_WRITE' in log and 'CSR_FABRIC_PASS:' not in log
        assert 'Fatal:' in log or 'Error' in log
        late_write_sims.add(r['simulator'])
    assert late_write_sims=={'verilator','vcs'}
    additional = pipeline_evidence(d, manifest)
    diagnostic=d.parent/manifest['standalone_diagnostic']
    timing=json.loads((diagnostic/'summary.json').read_text())
    assert timing['internal_setup_hold_passed'] and timing['board_timing_accepted'] is False
    assert timing['frequency_mhz']==450 and len(timing['corners'])==5
    rows=list(csv.DictReader((diagnostic/'timing.tsv').open(),delimiter='\t'))
    assert {(r['corner'],r['check']) for r in rows}=={
        (corner,check) for corner in timing['corners'] for check in ['setup','hold']}
    assert all(float(r['slack_ns'])>=0 for r in rows)
    for check in ['setup','hold']:
        assert min((r for r in rows if r['check']==check),key=lambda r:float(r['slack_ns']))==timing['worst'][check]
    for name,expected in json.loads((diagnostic/'source.json').read_text()).items():
        assert sha(ROOT/'rtl'/name)==expected,name
        assert sha(diagnostic/name)==expected,name
    interceptor=d.parent/manifest['interceptor_diagnostic']
    report=json.loads((interceptor/'summary.json').read_text())
    assert report['internal_timing_passed'] and report['board_timing_accepted'] is False
    assert report['frequency_mhz']==450 and report['retained_sat_entries']==256
    assert sha(interceptor/'capcxl_interceptor_timing_top.sv')==report['wrapper_sha256']
    indices={int(r['index']) for r in csv.DictReader((interceptor/'retained_entries.tsv').open(),delimiter='\t')}
    assert indices==set(range(256))
    rows=list(csv.DictReader((interceptor/'timing.tsv').open(),delimiter='\t'))
    assert {r['check'] for r in rows}=={'setup','hold','recovery','removal'}
    assert len({r['corner'] for r in rows})==5
    assert all(float(r['slack_ns'])>=0 and r['has_violation']=='0' for r in rows)
    for name,expected in json.loads((interceptor/'source.json').read_text()).items():
        assert sha(ROOT/'rtl'/name)==expected and sha(interceptor/name)==expected,name
    driver=d.parent/'driver-async'
    guests=json.loads((driver/'manifest.json').read_text())
    assert guests['hardware_evidence'] is False
    positive_build=json.loads((driver/'build/build.json').read_text())
    for name,expected in positive_build['source_sha256'].items():
        assert sha(ROOT/name)==expected,name
        assert sha(driver/'build/source'/Path(name).name)==expected,name
    assert len(guests['positive'])==4 and len(guests['negative'])==5
    cpus=set(); timeouts=0
    for entry in guests['positive']:
        path=ROOT/entry['path'];assert sha(path)==entry['sha256']
        r=json.loads(path.read_text());assert r['passed'] and r['native_cxl_hardware'] is False
        assert r['kvm']=={'enabled':True,'present':True}
        assert r['initrd_sha256']==positive_build['artifact_sha256']['windows-test-initrd.cpio.gz']
        assert r['test']['checks']==4429 and r['test']['model_deferred_reads']>=400
        assert r['test']['lam_key_transport'] is False
        log=(path.parent/'console.log').read_text()
        assert 'WINDOW_DRIVER_GUEST_EXIT 0' in log
        assert not re.search(r'BUG:|Oops:|WARNING:|general protection fault|Kernel panic',log,re.I)
        if r['test']['model_command_timeout']:timeouts+=1
        else:cpus.add(int(r['argv'][r['argv'].index('-smp')+1]))
    assert cpus=={1,4,8} and timeouts==1
    stage=json.loads((driver/'native-stage-manifest.json').read_text())
    assert stage['loaded'] is False and stage['hardware_actions'] is False
    assert stage['wrong_kernel_guard']['passed']
    assert stage['wrong_kernel_guard']['boot_id']==stage['boot_id']
    assert stage['files']['stage/driver/capcxl_windows.ko']['sha256']==positive_build['artifact_sha256']['driver/capcxl_windows.ko']
    native_test=json.loads((driver/'native-test-build.json').read_text())
    assert native_test['exit_code']==0
    assert native_test['source_sha256']==sha(ROOT/'sw/driver/test_capcxl_windows.c')
    assert native_test['binary_sha256']==stage['files']['stage/driver/test-capcxl-windows']['sha256']
    for entry in guests['negative']:
        path=ROOT/entry['path'];assert sha(path)==entry['sha256']
        r=json.loads(path.read_text());assert r['passed'] and r['negative_control']
        mutation=path.parent.name.removeprefix('kvm-v7-')
        b=json.loads((driver/('build-'+mutation)/'build.json').read_text())
        assert b['mutation']==mutation
        assert r['initrd_sha256']==b['artifact_sha256']['windows-test-initrd.cpio.gz']
        for name,expected in b['source_sha256'].items():
            assert sha(driver/('build-'+mutation)/'source'/Path(name).name)==expected,name
        log=(path.parent/'console.log').read_text()
        assert entry['oracle']==r['oracle'] and r['oracle'] in log and '"passed":true' not in log
    print(json.dumps(dict(passed=True,functional_reports=len(seen),negative_controls=negatives,
        reset_reports=len(reset_sims),late_write_negative_controls=len(late_write_sims),
        additional_pipeline_reports=additional,formal_experiments=20,
        standalone_internal_setup_hold_passed=True,
        interceptor_internal_timing_passed=True,
        kvm_delayed_command_cases=4,kvm_negative_controls=5,
        hardware_evidence=False,board_timing_accepted=False,
        scope='Matched asynchronous-command window RTL; board timing/CDC and native hardware remain separate'),indent=2))


if __name__=='__main__':
    main()
