#!/usr/bin/env python3
"""Audit source identity, raw pass/failure markers, mutation oracles and hardware limits."""
import hashlib
import json
from pathlib import Path
import re

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
REMOTE='/tmp/capcxl-keyed-stress-20261019/'
LOCAL='/root/CapCXL/'

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads((HERE/p).read_text())

def main():
    manifest=read('sha256.json')
    for p,h in manifest.items():assert sha(HERE/p)==h,p
    checked=set()
    def verify(p,h):
        mappings=[(REMOTE+'build/accepted-v2/',HERE/'vcs'),
                  (LOCAL+'build/keyed-stress-20261019/verilator-v3/',HERE/'verilator'),
                  (REMOTE,ROOT),(LOCAL,ROOT)]
        target=None
        for prefix,base in mappings:
            if p.startswith(prefix):target=base/p[len(prefix):];break
        if target is None:target=ROOT/p
        assert target.is_file() and sha(target)==h,str(target)
        checked.add(str(target))
    def walk(data):
        if isinstance(data,dict):
            for p,h in data.get('source_sha256',{}).items():verify(p,h)
            for value in data.values():walk(value)
        elif isinstance(data,list):
            for value in data:walk(value)
    oracles={
      'withdraw-host':'KEYED_HOST_TIMEOUT_HOLD','withdraw-endpoint':'KEYED_ENDPOINT_TIMEOUT_HOLD',
      'ignore-backend-fault':'STRESS_BACKEND_FAULT_ORACLE','local-fault-only':'STRESS_GLOBAL_FAULT_ORACLE','join-aw-w':'ADAPTER_SPLIT_HANDSHAKE_ORACLE',
      'wrong-stripe':'ADAPTER_SPLIT_HANDSHAKE_ORACLE','accept-bad-rid':'ADAPTER_RESPONSE_ORACLE',
      'leak-error-data':'ADAPTER_RESPONSE_ORACLE','drop-key':'KEYED_CPU_ORACLE',
      'short-key':'KEYED_CPU_ORACLE','early-fence':'KEYED_EARLY_FENCE',
      'reuse-key':'KEYED_MANAGEMENT_ORACLE','ignore-epoch':'KEYED_ENDPOINT_ORACLE',
      'wrong-reply':'KEYED_HOST_ORACLE'}
    positive={'stress','adapter','host','endpoint','backend','backend32g'}
    metrics={}
    for simulator,seed_count in [('vcs',32),('verilator',8)]:
        matrix=read(simulator+'/matrix.json')
        assert matrix['passed'] and matrix['hardware_accepted'] is False
        assert len(matrix['seeds'])==seed_count and matrix['iterations']==4096
        assert {r['name'] for r in matrix['suites']}==positive|set(oracles)
        totals={};maxima={}
        for row in matrix['suites']:
            name=row['name'];negative=name in oracles
            report=read(simulator+'/'+row['report']);walk(report)
            assert row['passed'] and report['passed'] and report['simulator']==simulator
            assert report['negative_control']==negative
            folder=HERE/simulator/name
            if 'runs' in report:
                runs=report['runs']
                assert report['sources_unchanged']
                if not negative and name in ('stress','adapter'):
                    assert [r['seed'] for r in runs]==matrix['seeds']
                else:assert len(runs)==1
            else:runs=[dict(log='run.log',passed=report['passed'])]
            for run in runs:
                log=(folder/run['log']).read_text()
                fatal=bool(re.search(r'Fatal:|%Fatal|%Error',log))
                assert run['passed'] and fatal==negative,(simulator,name,run)
                if negative:
                    assert oracles[name] in log and '_PASS:' not in log,(simulator,name)
                    continue
                assert 'KEYED_'+report['case'].upper()+'_PASS:' in log
                if name=='backend':assert 'cpu_ops=335 extra_held_response=1 denied=11' in log
                if name=='backend32g':
                    assert 'cpu_ops=471 extra_held_response=1 denied=19' in log
                    assert 'KEYED_WIDE_PASS: sparse_lines=62 logical_bytes=34359738368 stripes=2 backend_denials=8' in log
                if name=='host':assert 'KEYED_HOST_PASS: cases=15' in log and 'stalled_valid_timeout_hold=2 timeout_collision=1' in log
                if name=='endpoint':assert 'KEYED_ENDPOINT_PASS: requests=155 rejected=150' in log and 'stalled_write_timeout_hold=1' in log
                if name in ('stress','adapter'):
                    line=next(s for s in log.splitlines() if '_PASS:' in s)
                    values={k:int(v) for k,v in re.findall(r'(\w+)=(\d+)',line)}
                    assert values['seed']==run['seed']
                    if name=='stress':
                        assert values['cpu_ops']==8208 and values['host0']==4104 and values['host1']==4104
                        assert values['revokes']==4 and values['reset_cases']==8 and values['global_fault']==1 and values['backend_fault']==1
                        assert values['denied']>200
                        for k in ('max_admit0','max_admit1','max_reply0','max_reply1'):assert values[k]<2048
                    else:
                        assert values['operations']==4142 and values['errors']==21 and values['reset_cases']==7
                        assert values['aw_first']>10 and values['w_first']>10 and values['id_wraps']>=16
                        assert values['stripe0']>100 and values['stripe1']>100
                    for k,v in values.items():
                        if k=='seed':continue
                        k=name+'_'+k;totals[k]=totals.get(k,0)+v;maxima[k]=max(maxima.get(k,0),v)
        metrics[simulator]=dict(seeds=seed_count,totals=totals,maxima=maxima,distinct_mutants_detected=14)
    legacy=read('vcs/legacy/regression.json')
    assert legacy['passed'] and legacy['sources_unchanged'] and len(legacy['suites'])==21
    assert legacy['reported_cases']==105 and legacy['negative_controls']==9
    assert read('vcs/legacy/source-before.json')==read('vcs/legacy/source-after.json')
    for p,h in read('vcs/legacy/artifact-sha256.json').items():assert sha(HERE/'vcs/legacy'/p)==h,p
    for row in legacy['suites']:
        assert row['passed'] and all(r['expectation_met'] for r in row['cases'])
        assert sha(HERE/'vcs/legacy'/row['report'])==row['report_sha256']
        assert sha(HERE/'vcs/legacy'/row['log'])==row['log_sha256']
        walk(read('vcs/legacy/'+row['report']))
    summary=read('report.json');walk(summary)
    assert summary['rtl_validation_passed'] and not summary['hardware_accepted']
    assert summary['simulation_metrics']==metrics
    synth=(HERE/'synthesis/keyed.syn.rpt').read_text()
    assert 'Quartus Prime Synthesis was successful. 0 errors' in synth
    for cell in ('hosts[0].host','hosts[1].host','capcxl_keyed_endpoint','capcxl_cheri_check'):assert cell in synth
    assert int(re.search(r'Total registers\s*;\s*(\d+)',synth).group(1))==summary['synthesis']['registers']
    assert int(re.search(r'Logic utilization estimate \(in ALMs\)\s*;\s*([\d,]+)',synth).group(1).replace(',',''))==summary['synthesis']['estimated_alms']
    assert 'RES-10204' in (HERE/'synthesis/keyed.drc.partitioned.rpt').read_text()
    assert 'RES-30134' in (HERE/'synthesis/keyed.drc.synthesized.rpt').read_text()
    yosys=(HERE/'synthesis/yosys.log').read_text()
    assert 'Found and reported 0 problems.' in yosys and 'ERROR:' not in yosys
    lint=read('lint-review.json')
    for case,counts in lint['current_counts'].items():
        log=(HERE/'verilator'/case/'compile.log').read_text()
        assert counts=={c:len(re.findall('%Warning-'+c+':',log)) for c in lint['selected_categories']}
        if case in ('stress','adapter','host','endpoint'):assert not any(counts.values())
    gate=read('hardware-readiness.json')
    assert gate['ready_for_native_keyed_bringup'] is False and gate['hardware_mutated'] is False
    assert not gate['native_cpu_key_transport'] and not gate['board_top_integrated'] and not gate['new_fitted_timing_passed']
    board=ROOT/'rtl/capcxl_g5x8x2_top.sv'
    assert sha(board)==gate['board_top_sha256'] and 'capcxl_keyed_transport' not in board.read_text()
    timing=ROOT/gate['previous_board_timing_source']
    assert sha(timing)==gate['previous_board_timing_sha256']
    assert not json.loads(timing.read_text())['timing_passed']
    assert 'ia780i_eth' in (HERE/'host-readonly.log').read_text()
    diagnostic=read('diagnostics/host-before-fix/report.json')
    assert not diagnostic['passed'] and 'KEYED_HOST_TIMEOUT_HOLD' in (HERE/'diagnostics/host-before-fix/run.log').read_text()
    for p,h in diagnostic['source_sha256'].items():
        historical=HERE/'diagnostics/host-before-fix'/Path(p).name
        if historical.is_file():assert sha(historical)==h,str(historical)
        else:verify(p,h)
    print(json.dumps(dict(passed=True,artifacts_verified=len(manifest),source_dependencies_verified=len(checked),
        metrics=metrics,legacy_cases=105,legacy_negative_controls=9,
        quartus_synthesis_pass=True,physical_signoff_pass=False,hardware_accepted=False),indent=2,sort_keys=True))

if __name__=='__main__':main()
