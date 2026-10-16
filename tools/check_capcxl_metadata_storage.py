#!/usr/bin/env python3
"""Destructive proposed-directory backing-store test on the old ABI-2 image.

This tool never runs against ABI 3, whose metadata region is not host-readable.
It checks storage patterns only, not execution of the new object CEU.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
from capcxl_hardware_profile import load_profile
from capcxl_kernel_log import kernel_log_delta


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--profile',type=Path,required=True)
    p.add_argument('--activation',type=Path,required=True)
    p.add_argument('--binary',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args()
    assert os.geteuid()==0 and os.uname().release=='7.0.0-38-generic'
    profile=load_profile(a.profile)
    assert profile.get('abi',2)==2 and profile['capacity_bytes']==2**35
    boot=Path('/proc/sys/kernel/random/boot_id').read_text().strip()
    active=json.loads((a.activation/'state.json').read_text())
    assert active['state']=='FIRST_CACHELINES_PASS' and active['boot_id']==boot
    assert active['image']['rbf_sha256']==profile['rbf_sha256']
    assert json.loads((a.activation/'hardware-profile.json').read_text())==profile
    modules=json.loads((a.activation/'modules.json').read_text())
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    lock=open('/run/lock/capcxl-0000:3b:00.0.lock','a')
    fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    pf=Path('/sys/bus/pci/devices/0000:3b:00.0');dax=Path('/sys/bus/dax/devices/dax0.0')

    def save(name,data):
        with (out/name).open('w') as f:
            json.dump(data,f,indent=2);f.write('\n');f.flush();os.fsync(f.fileno())

    def preflight():
        assert Path('/proc/sys/kernel/random/boot_id').read_text().strip()==boot
        assert (pf/'driver').resolve().name=='capcxl_memory'
        assert (dax/'driver').resolve().name=='device_dax' and int((dax/'size').read_text())==2**35
        assert int((dax/'resource').read_text(),0)==profile['hpa']
        assert int((dax/'align').read_text())==2**21 and (dax/'memmap_on_memory').read_text().strip()=='0'
        assert not Path('/sys/module/kmem').exists()
        assert subprocess.run(['fuser','/dev/dax0.0'],capture_output=True).returncode==1
        for name,evidence in modules.items():
            assert (Path('/sys/module')/name/'srcversion').read_text().strip()==evidence['srcversion']
            assert hashlib.sha256(Path(evidence['path']).read_bytes()).hexdigest()==evidence['sha256']
        state=json.loads((pf/'ceu_check').read_text())
        assert state['abi']==2 and state['scope']=='context_range' and state['state']=='ready'
        assert state['bytes']==2**35 and state['hpa']==profile['hpa'] and state['sat_live']==1
        for line in Path('/proc/iomem').read_text().splitlines():
            m=re.fullmatch(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM',line)
            if m:
                lo,hi=(int(v,16) for v in m.groups())
                assert not (lo<profile['hpa']+2**35 and hi>=profile['hpa'])
        return state

    def aer():
        values={str(f):f.read_text() for f in Path('/sys/bus/pci/devices').glob('*/aer_*')}
        assert all(str(pf/('aer_dev_'+k)) in values for k in ['correctable','nonfatal','fatal'])
        return values

    state=preflight();before=aer();log=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
    save('aer-before.json',before);(out/'dmesg-before.log').write_text(log)
    argv=list(map(str,['numactl','--membind=0','--physcpubind=2',a.binary.resolve(),'/dev/dax0.0',3,out/'journal.jsonl']))
    save('metadata.json',dict(boot_id=boot,profile=profile,image=active['image'],modules=modules,
        ceu=state,argv=argv,binary_sha256=hashlib.sha256(a.binary.read_bytes()).hexdigest(),
        source_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        begin=33317453824,end=34358624256,passes=3,
        scope='Old ABI-2 backing-store patterns only; no new object-CEU hardware execution'))
    start=time.monotonic()
    try:
        with (out/'stdout').open('w') as so,(out/'stderr').open('w') as se:
            r=subprocess.run(argv,stdout=so,stderr=se,timeout=1800)
        after=aer();save('aer-after.json',after)
        afterlog=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
        (out/'dmesg-after.log').write_text(afterlog)
        delta=kernel_log_delta(log,afterlog);(out/'new-dmesg.log').write_text(delta)
        assert before==after
        assert not re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|'
            r'AER:.*error|EDAC.*error|BUG:|Oops:|WARNING:|general protection fault',delta,re.I)
        preflight()
        assert r.returncode==0,'Metadata backing-store test failed'
        result=json.loads((out/'stdout').read_text())
        assert result['passed'] and result['hardware'] and result['passes']==3
        assert result['begin']==33317453824 and result['end']==34358624256
        assert result['replicas']==2 and result['records_per_replica']==32536576
        assert result['checked_bytes']==1041170432*3
        events=[json.loads(s) for s in (out/'journal.jsonl').read_text().splitlines()]
        assert events[-1]['event']=='METADATA_STORAGE_PASS'
        assert [e['iteration'] for e in events if e['event']=='METADATA_PATTERN_PASS']==[0,1,2]
        save('result.json',dict(result,boot_id=boot,profile=profile,aer_files_unchanged=len(before),
             seconds=time.monotonic()-start,exit_code=r.returncode))
        print('CAPCXL_METADATA_STORAGE_PASS',flush=True)
    except BaseException as e:
        save('failure.json',dict(passed=False,error=str(e),seconds=time.monotonic()-start))
        raise


if __name__=='__main__':
    main()
