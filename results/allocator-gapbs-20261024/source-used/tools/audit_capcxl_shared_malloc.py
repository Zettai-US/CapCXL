#!/usr/bin/env python3
"""Audit native small-object and separate KVM LAM evidence without merging claims."""
import ast
import hashlib
import json
from pathlib import Path
import re
from capcxl_kernel_log import kernel_log_delta

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'results/shared-malloc-20261021'


def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()


def archived_constants(path):
    """Read literal test definitions without importing/executing archived code.

    The caller verifies the archive checksum first. Historical evidence must
    be checked against the implementation actually tested, not today's tree.
    """
    result={}
    for node in ast.parse(path.read_text()).body:
        if isinstance(node,ast.Assign):
            for target in node.targets:
                if isinstance(target,ast.Name) and target.id in ('SOURCES','MUTATIONS'):
                    assert target.id not in result
                    result[target.id]=ast.literal_eval(node.value)
    assert set(result)=={'SOURCES','MUTATIONS'}
    return result


def main():
    def load(name):return json.loads((OUT/name).read_text())
    listed={}
    for line in (OUT/'SHA256SUMS').read_text().splitlines():
        digest,name=line.split('  ',1);assert name not in listed
        assert (OUT/name).resolve().is_relative_to(OUT) and sha(OUT/name)==digest,name
        listed[name]=digest
    actual={str(p.relative_to(OUT)) for p in OUT.rglob('*') if p.is_file() and p.name not in ['audit.json','SHA256SUMS']}
    assert set(listed)==actual
    sources=load('source-used/source-sha256.json')
    for name,digest in sources.items():
        assert sha(OUT/'source-used'/Path(name).name)==digest,name
    definitions=archived_constants(OUT/'source-used/check_capcxl_shared_malloc.py')
    SOURCES,MUTATIONS=definitions['SOURCES'],definitions['MUTATIONS']

    def row(text,model,lam):
        rows=[json.loads(x[len('SHARED_MALLOC_RESULT '):]) for x in text.splitlines()
              if x.startswith('SHARED_MALLOC_RESULT ')]
        assert len(rows)==1
        r=rows[0]
        assert r['passed'] and r['model']==model and r['lam_enabled']==lam
        assert r['native_cxl_hardware']==(not model) and r['owner_pid']!=r['recipient_pid']
        assert r['size_cases']==16 and r['minimum_requested_bytes']==1 and r['maximum_requested_bytes']==8192
        assert r['hardware_granule_bytes']==4096 and r['grants']==32 and r['withdrawals']==16
        assert r['allocations']==115 and r['cross_tag_alias_checks']==(1024 if lam else 0)
        assert r['key_transport']=='grant_import_control_path'
        assert not r['per_load_tag_transport'] and not r['untrusted_os_enforcement']
        return r

    for cohort in ['native7','kvm-lam']+['mutant-'+n for n in MUTATIONS]:
        manifest=load(cohort+'/source-sha256.json')
        assert set(manifest['baseline'])==set(SOURCES)==set(manifest['tested'])
        mutation=cohort.removeprefix('mutant-') if cohort.startswith('mutant-') else None
        for name in SOURCES:
            assert manifest['baseline'][name]==sources[name]
            text=(OUT/'source-used'/Path(name).name).read_text()
            if mutation and name==SOURCES[0]:
                old,new,_=MUTATIONS[mutation];assert text.count(old)==1;text=text.replace(old,new)
            assert hashlib.sha256(text.encode()).hexdigest()==manifest['tested'][name]
        result=load(cohort+'/result.json');assert result['passed']
        if mutation:
            log=(OUT/cohort/'console.log').read_text()
            assert not result['native_cxl_hardware'] and result['mutation']==mutation
            assert result['oracle']==MUTATIONS[mutation][2]
            assert 'SHARED_MALLOC_FAIL ' in log and result['oracle'] in log
            assert 'SHARED_MALLOC_RESULT ' not in log
    native=load('native7/result.json');identity=load('native7/native-identity.json')
    assert native['native_cxl_hardware'] and not native['lam_enabled'] and len(native['runs'])==3
    assert native['boot_id']==identity['boot_id'] and identity['kernel']=='7.0.0-38-generic'
    for i,r in enumerate(native['runs']):
        assert row((OUT/'native7'/('native-%02d.log'%i)).read_text(),False,False)==r
    assert native['ceu']==identity['ceu'] and native['ceu']['state']=='ready' and native['ceu']['sat_live']==1
    assert load('native7/aer-before.json')==load('native7/aer-after.json')
    delta=kernel_log_delta((OUT/'native7/dmesg-before.log').read_text(),(OUT/'native7/dmesg-after.log').read_text())
    assert delta==(OUT/'native7/new-dmesg.log').read_text()
    assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I)
    kvm=load('kvm-lam/result.json');log=(OUT/'kvm-lam/console.log').read_text()
    assert kvm['kvm']==dict(enabled=True,present=True) and not kvm['native_cxl_hardware'] and kvm['lam_enabled']
    assert row(log,True,True)==kvm['test'] and 'SHARED_MALLOC_GUEST_EXIT 0' in log
    deployment=load('deployment/prepared.json')
    assert deployment['prepared'] and not any(deployment[n] for n in ['loaded','rebooted','flashed','combined_native_lam_cxl_accepted'])
    assert deployment['kvm_result_sha256']==sha(OUT/'kvm-lam/result.json')
    for name in ['activate.py','capture-image.py','profile.json']:
        assert sha(OUT/'deployment'/name)==deployment['files'][name]
    result=dict(passed=True,native_cxl_runs=3,native_lam_enabled=False,kvm_lam_model_passed=True,
                semantic_mutations_detected=3,object_sizes=16,minimum_requested_bytes=1,
                hardware_granule_bytes=4096,combined_native_lam_cxl_accepted=False,
                key_transport='grant/import control path',per_load_tag_transport=False,
                untrusted_os_enforcement=False,archive_files=len(listed))
    (OUT/'audit.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))


if __name__=='__main__':main()
