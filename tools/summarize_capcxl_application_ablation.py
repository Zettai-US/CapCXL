#!/usr/bin/env python3
"""Audit same-boot protected application ablation; never report raw-DAX overhead."""
import argparse, collections, csv, gzip, hashlib, json, statistics, re
from capcxl_kernel_log import kernel_log_delta
from pathlib import Path

def require(ok, why):
    if not ok: raise ValueError(why)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p): return json.loads(p.read_text())
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--input',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    r=a.input;s=read(r/'result.json');i=read(r/'identity.json');rows=read(r/'results.json');plan=read(r/'plan.json')
    require(s['passed'] and s['application_ablation'] and s['native_cxl_hardware'] and s['hardware_protection_retained'],'Not accepted hardware ablation')
    require(not s['smoke'] and s['repetitions']>=7 and s['boot_id']==i['boot_id'],'Insufficient or mismatched run')
    require(i['application_ablation'] and i['mode']=='protected' and i['cache_type']=='UC','Wrong arm')
    require(i['image']['current_image_verified'] and i['image']['flash_sha256_verified'],'Image evidence missing')
    for n,k in [('source','source_manifest_sha256'),('binary','binary_manifest_sha256')]:
        require(sha(r/(n+'-sha256.json'))==i[k],'Manifest drift')
    require(len(rows)==s['jobs']==len(plan) and [x['job'] for x in rows]==plan,'Incomplete plan')
    require(read(r/'aer-before.json'),'Missing AER evidence')
    indexed={};groups=collections.defaultdict(list)
    for item in rows:
        j=item['job'];v=item['result'];key=(j['family'],j['label'],j['rep'],j['app_check'])
        require(key not in indexed,'Duplicate sample');indexed[key]=item
        log=r/item['log'];require(sha(log)==item['log_sha256'],'Log drift')
        logged=[json.loads(t.removeprefix('LAM_WORKLOAD_RESULT ')) for t in log.read_text().splitlines() if t.startswith('LAM_WORKLOAD_RESULT ')]
        require(logged==[v],'Log/result mismatch')
        require(v['passed'] and not v['file_fixture'] and v['backend']=='cxl' and v['lam_enabled'] and v['cache_type']=='UC','Wrong backend')
        require(v['pregrant_denied'] and v['revoked_fault'] and v['different_va'] and v['owner_pid']!=v['recipient_pid'],'Missing sharing oracle')
        require(item['before']==item['after']==i['initial_state'] and item['before']['state']=='ready','Protection changed')
        require(item['aer_unchanged'],'AER delta')
        require(not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',item['kernel_delta'],re.I),'Kernel/hardware error')
        snapshots=[]
        for field in ['before_kernel_log_sha256','after_kernel_log_sha256']:
            h=item[field];raw=gzip.decompress((r/'kernel-logs'/(h+'.gz')).read_bytes());require(hashlib.sha256(raw).hexdigest()==h,'Kernel log drift');snapshots.append(raw.decode())
        require(kernel_log_delta(*snapshots)==item['kernel_delta'],'Kernel delta mismatch')
        require(v['wall_ns']>0 and v['operations']==sum(w['operations'] for w in v['workers']),'Invalid work/timing')
        if j['family']=='arvm':require(v['config']['dsec']==j['app_check'],'DSec arm mismatch')
    for family,label,rep,check in indexed:
        if check!=1:continue
        on=indexed[(family,label,rep,1)];off=indexed[(family,label,rep,0)];x=on['result'];y=off['result']
        for n in ['family','operations','arena_bytes','used_bytes','control_bytes']:
            require(x[n]==y[n],'Unmatched '+n)
        xc=dict(x['config']);yc=dict(y['config'])
        if family=='arvm':xc.pop('dsec');yc.pop('dsec')
        require(xc==yc,'Unmatched configuration')
        groups[(family,label)].append(dict(rep=rep,on_ns=x['wall_ns'],off_ns=y['wall_ns'],paired_ratio=x['wall_ns']/y['wall_ns'],on_log=on['log'],off_log=off['log']))
    result=[]
    for (family,label),samples in sorted(groups.items()):
        require({x['rep'] for x in samples}==set(range(s['repetitions'])),'Missing repetitions')
        on=[x['on_ns'] for x in samples];off=[x['off_ns'] for x in samples];ratio=statistics.median(on)/statistics.median(off)
        scope='unchanged negative control' if family=='tigon' else 'DSec including permission and registry/pin synchronization' if family=='arvm' else 'runtime permission checks; call/counter/table allocation retained when disabled'
        result.append(dict(family=family,label=label,scope=scope,on_median_ms=statistics.median(on)/1e6,off_median_ms=statistics.median(off)/1e6,overhead_percent=100*(ratio-1),ratio=ratio,on_range_ms=[min(on)/1e6,max(on)/1e6],off_range_ms=[min(off)/1e6,max(off)/1e6],paired_ratio_range=[min(x['paired_ratio'] for x in samples),max(x['paired_ratio'] for x in samples)],samples=sorted(samples,key=lambda x:x['rep'])))
    a.output.mkdir(parents=True,exist_ok=False)
    report=dict(passed=True,scope='Same S21 image/boot, UC CXL, LAM on, hardware protection retained in both arms',full_capcxl_vs_unprotected_dax=False,metadata_correction='Initial runner emitted legacy app_native_locks_and_DSec_retained=true; per-job arVM config.dsec and explicit scope override it: DSec is disabled in off jobs, Store locks remain.',boot_id=i['boot_id'],image_sha256=i['image']['rbf_sha256'],jobs=len(rows),configurations=len(result),repetitions=s['repetitions'],formula='100*(median(on makespan)/median(off makespan)-1)',uncertainty='Descriptive ranges, seven randomized adjacent pairs per configuration; no confidence-interval or isolated CEU-cost claim',groups=result,inputs={n:sha(r/n) for n in ['result.json','identity.json','results.json','plan.json']})
    (a.output/'summary.json').write_text(json.dumps(report,indent=2)+'\n')
    fields=['family','label','scope','on_median_ms','off_median_ms','overhead_percent']
    with (a.output/'summary.csv').open('w') as f:
        w=csv.DictWriter(f,fields,extrasaction='ignore');w.writeheader();w.writerows(result)
    for g in result:print(g['family'],g['label'],round(g['overhead_percent'],2),'%')
    print('APPLICATION_ABLATION_AUDIT_PASS',len(rows))
if __name__=='__main__':main()
