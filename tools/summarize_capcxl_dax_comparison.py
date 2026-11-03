#!/usr/bin/env python3
"""Summarize accepted matching hardware arms; reject pilots and synthetic files."""
import argparse
import hashlib
import json
from pathlib import Path
import statistics

def require(ok,why):
    if not ok:raise ValueError(why)
def read(p):return json.loads(p.read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def load_arm(path,mode):
    status=read(path/'result.json');identity=read(path/'identity.json');rows=read(path/'results.json')
    require(status['passed'] and status['native_cxl_hardware'] and not status['pilot'] and not status['smoke'],'Pilot/synthetic/incomplete arm is not a comparison')
    require(status['mode']==identity['mode']==mode and status['boot_id']==identity['boot_id'],'Arm/boot mismatch')
    require(not identity['pilot'] and identity['controller_sha256'],'Missing laboratory attestation')
    require(len(rows)==status['jobs'] and status['repetitions']>=5,'Incomplete or insufficient repetitions')
    require(sha(path/'source-sha256.json')==identity['source_manifest_sha256'] and
            sha(path/'binary-sha256.json')==identity['binary_manifest_sha256'],'Manifest drift')
    indexed={}
    for item in rows:
        job=item['job'];r=item['result'];protected=mode=='protected'
        key=(job['family'],job['label'],job['rep'])
        require(key not in indexed,'Duplicate repetition');indexed[key]=item
        require(sha(path/item['log'])==item['log_sha256'],'Raw log drift')
        logged=[json.loads(s.removeprefix('LAM_WORKLOAD_RESULT ')) for s in (path/item['log']).read_text().splitlines() if s.startswith('LAM_WORKLOAD_RESULT ')]
        require(logged==[r],'Result differs from raw workload log')
        require(r['passed'] and not r['file_fixture'] and item['aer_unchanged'],'Not validated hardware data')
        require(r['backend']==('cxl' if protected else 'dax') and r['lam_enabled']==protected and
                r['pregrant_denied']==protected and r['revoked_fault']==protected,'Wrong enforcement arm')
        require(r['cache_type']==('UC' if protected else 'WB'),'Unexpected cache attributes')
        require(r['wall_ns']>0 and r['operations']>0,'Invalid timing')
        for state in [item['before'],item['after']]:
            require(state['laboratory_only'] and state['raw_dax']==(not protected) and not state['paused'],'Wrong hardware mode')
        if not protected:require(item['before']['object_counters']==item['after']['object_counters'],'DAX arm did directory lookups')
    return status,identity,indexed

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--protected',type=Path,required=True);p.add_argument('--dax',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    ps,pi,pr=load_arm(a.protected,'protected');ds,di,dr=load_arm(a.dax,'dax')
    for key in ['kernel','source_manifest_sha256','binary_manifest_sha256','cpus','numa_memory_node','governors','controller_sha256']:
        require(pi[key]==di[key],'Unmatched '+key)
    for key in ['current_image','rbf_sha256','card_serial']:
        require(pi['image'][key]==di['image'][key],'Unmatched FPGA '+key)
    common=set(pi['modules']) & set(di['modules'])
    require('capcxl_memory' in common and 'cxl_core' in common,'Missing common CXL stack identity')
    for name in common:
        require(pi['modules'][name]['sha256']==di['modules'][name]['sha256'] and
                pi['modules'][name]['srcversion']==di['modules'][name]['srcversion'],'Unmatched common module '+name)
    for key in ['hpa','hdm_bytes','payload_bytes']:
        require(pi['initial_state'][key]==di['initial_state'][key],'Unmatched '+key)
    require(pr.keys()==dr.keys() and ps['repetitions']==ds['repetitions'],'Unmatched workload repetitions')
    groups={}
    for key,pitem in pr.items():
        ditem=dr[key];x=pitem['result'];y=ditem['result']
        for field in ['family','config','operations','arena_bytes','used_bytes','control_bytes']:
            require(x[field]==y[field],'Unmatched workload '+field)
        group=groups.setdefault(key[:2],dict(family=key[0],label=key[1],config=x['config'],samples=[]))
        group['samples'].append(dict(rep=key[2],protected_ns=x['wall_ns'],dax_ns=y['wall_ns'],
            protected_log_sha256=pitem['log_sha256'],dax_log_sha256=ditem['log_sha256'],
            protected_lifecycle={n:x[n] for n in ['create_ns','grant_ns','import_ns','withdraw_ns','teardown_ns']},
            dax_lifecycle={n:y[n] for n in ['create_ns','grant_ns','import_ns','withdraw_ns','teardown_ns']}))
    for g in groups.values():
        require({s['rep'] for s in g['samples']}==set(range(ps['repetitions'])),'Missing repetition')
        g['samples'].sort(key=lambda s:s['rep'])
        pt=[s['protected_ns'] for s in g['samples']];dt=[s['dax_ns'] for s in g['samples']]
        g['protected_median_ns']=statistics.median(pt);g['dax_median_ns']=statistics.median(dt)
        g['slowdown']=g['protected_median_ns']/g['dax_median_ns']
        g['overhead_percent']=100*(g['slowdown']-1)
        g['protected_range_ns']=[min(pt),max(pt)];g['dax_range_ns']=[min(dt),max(dt)]
    out=dict(passed=True,full_protection_comparison=True,scope='Current trusted-kernel prototype steady-state total overhead, UC CapCXL versus WB unprotected DAX',
        isolated_ceu_cost=False,per_load_key_transport=False,untrusted_os_enforcement=False,
        formula='100 * (median(protected makespan) / median(unprotected DAX makespan) - 1)',
        lifecycle='Separate diagnostic components; not summed into an invented critical path',
        uncertainty='Descriptive medians/ranges. Sequential arms and possibly different boots; no causal CEU attribution or confidence-interval claim.',
        protected_boot=pi['boot_id'],dax_boot=di['boot_id'],image=pi['image']['rbf_sha256'],
        source_manifest_sha256=pi['source_manifest_sha256'],binary_manifest_sha256=pi['binary_manifest_sha256'],
        groups=sorted(groups.values(),key=lambda g:(g['family'],g['label'])),
        inputs={str(p.resolve()):sha(p) for directory in [a.protected,a.dax] for p in
                [directory/'result.json',directory/'identity.json',directory/'results.json']})
    with a.output.open('x') as f:json.dump(out,f,indent=2);f.write('\n')
    print('FULL_CAPCXL_DAX_SUMMARY_PASS',len(groups))

if __name__=='__main__':main()
