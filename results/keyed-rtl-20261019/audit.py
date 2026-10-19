#!/usr/bin/env python3
"""Offline audit of accepted RTL results; diagnostics are historical failures."""
import hashlib
import json
from pathlib import Path

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
REMOTE='/tmp/capcxl-keyed-rtl-20261019/'
LOCAL='/root/CapCXL/'

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def load(p):return json.loads((HERE/p).read_text())

def main():
    manifest=load('sha256.json')
    for p,h in manifest.items():assert (HERE/p).is_file() and sha(HERE/p)==h,p
    checked=set()
    def verify_source(p,h):
        mappings=[(REMOTE+'build/accepted-refine/',HERE/'accepted'),
                  (REMOTE+'build/accepted/',HERE/'accepted'),
                  (REMOTE+'build/existing-regression/',HERE/'existing-regression'),
                  (LOCAL+'build/keyed-rtl-20261019/verilator-v3/',HERE/'verilator'),
                  (REMOTE,ROOT),(LOCAL,ROOT)]
        target=None
        for prefix,base in mappings:
            if p.startswith(prefix):target=base/p[len(prefix):];break
        if target is None:target=ROOT/p
        assert target.is_file() and sha(target)==h,str(target)
        checked.add(str(target))
    def walk(data):
        if isinstance(data,dict):
            for p,h in data.get('source_sha256',{}).items():verify_source(p,h)
            for v in data.values():walk(v)
        elif isinstance(data,list):
            for v in data:walk(v)
    positive={'backend':'KEYED_BACKEND_PASS: cpu_ops=335 extra_held_response=1 denied=11',
              'endpoint':'KEYED_ENDPOINT_PASS: requests=154 rejected=149',
              'host':'KEYED_HOST_PASS: cases=12'}
    negative={'drop-key':'KEYED_CPU_ORACLE','short-key':'KEYED_CPU_ORACLE',
              'early-fence':'KEYED_EARLY_FENCE','reuse-key':'KEYED_MANAGEMENT_ORACLE',
              'ignore-epoch':'KEYED_ENDPOINT_ORACLE','wrong-reply':'KEYED_HOST_ORACLE'}
    matrix=load('accepted/matrix.json')
    assert matrix['passed'] and len(matrix['cases'])==9
    assert {c['name'] for c in matrix['cases']}==set(positive)|set(negative)
    for name,marker in dict(positive,**negative).items():
        report=load('accepted/'+name+'/report.json');walk(report)
        log=(HERE/'accepted'/name/'run.log').read_text()
        assert report['passed'] and marker in log,name
        assert report['negative_control']==(name in negative)
        assert ('Fatal:' in log)==(name in negative),name
        if name in negative:assert '_PASS:' not in log,name
    ver=load('verilator/report.json');walk(ver)
    assert ver['passed'] and not ver['negative_control'] and ver['simulator']=='verilator'
    log=(HERE/'verilator/run.log').read_text()
    assert positive['backend'] in log and '%Error' not in log
    legacy=load('existing-regression/regression.json')
    assert legacy['passed'] and legacy['sources_unchanged'] and len(legacy['suites'])==21
    assert legacy['reported_cases']==105 and legacy['negative_controls']==9
    assert load('existing-regression/source-before.json')==load('existing-regression/source-after.json')
    for p,h in load('existing-regression/artifact-sha256.json').items():
        assert sha(HERE/'existing-regression'/p)==h,p
    for suite in legacy['suites']:
        assert suite['passed'] and all(c['expectation_met'] for c in suite['cases'])
        report=load('existing-regression/'+suite['report']);walk(report)
        assert sha(HERE/'existing-regression'/suite['report'])==suite['report_sha256']
        assert sha(HERE/'existing-regression'/suite['log'])==suite['log_sha256']
    summary=load('report.json');walk(summary)
    assert summary['rtl_validation_passed'] and not summary['native_cpu_cxl_implemented']
    assert not summary['sof_accepted'] and not summary['physical_signoff_passed']
    synth=(HERE/'synthesis/keyed.syn.rpt').read_text()
    assert 'Quartus Prime Synthesis was successful. 0 errors' in synth
    assert all(n in synth for n in ('hosts[0].host','hosts[1].host','capcxl_keyed_endpoint','capcxl_cheri_check'))
    for name in ('yosys.log','bridge-yosys.log'):
        text=(HERE/'synthesis'/name).read_text()
        assert 'Found and reported 0 problems.' in text and 'ERROR:' not in text,name
    assert 'RES-10204' in (HERE/'synthesis/keyed.drc.partitioned.rpt').read_text()
    assert 'RES-30134' in (HERE/'synthesis/keyed.drc.synthesized.rpt').read_text()
    print(json.dumps(dict(passed=True,portable_artifacts_verified=len(manifest),
        source_dependencies_verified=len(checked),new_vcs_positive_suites=3,
        new_vcs_mutants_detected=6,verilator_integrated_pass=True,
        integrated_cpu_port_operations=335,additional_held_response=1,
        endpoint_requests=154,host_fault_cases=12,
        existing_vcs_items=105,existing_vcs_mutants=9,
        quartus_synthesis_pass=True,native_cpu_cxl_implemented=False,
        physical_signoff_passed=False,sof_accepted=False),indent=2,sort_keys=True))

if __name__=='__main__':main()
