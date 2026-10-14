#!/usr/bin/env python3
"""Matched hardware plan for the shared-object harness; NOT run in this revision.
Requires same-boot native acceptance and the existing exclusive device guard.
Each DAX case overwrites its benchmark extent. Never reboot or program the FPGA.
"""
import argparse,hashlib,json,os,random,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--binary',type=Path,required=True);p.add_argument('--native-acceptance',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--repeats',type=int,default=7)
    p.add_argument('--objects',type=int,default=262144);p.add_argument('--operations',type=int,default=200000)
    a=p.parse_args();assert a.repeats>=7 and 131072<=a.objects<=1048576 and a.operations>=20000
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=False);binary=a.binary.resolve()
    groups=list(__import__('itertools').product([2,4,8],[100,95,50],[0,90],range(a.repeats)))
    random.Random(14027).shuffle(groups);rows=[]
    modes=[('dram','cache',0),('dax','cache',0),('dax','cache',25),('dax','cache',50),('dax','tier',25),('dax','tier',50)]
    manifest=dict(hardware_experiment=True,binary_sha256=hashlib.sha256(binary.read_bytes()).hexdigest(),
        objects=a.objects,operations_per_process=a.operations,repeats=a.repeats,groups=groups,modes=modes,
        budget='aggregate explicit payload/index/control data plus 64 KiB scratch reserve per participant; excludes baseline runtime/OS RSS',
        metric='max worker time for equal work; slowdown paired with same-process-count pure DRAM control',
        timing='initial placement excluded in all modes; private caches start empty, timed fills included',
        target=dict(slowdown_strictly_below=1.2,aggregate_dram_fraction_at_most=.5),
        scope='same-host cooperative processes, not independent coherent hosts or hostile-process isolation')
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    for procs,read,hot,rep in groups:
        for i in range(len(modes)):
            backend,placement,dram=modes[(i+rep)%len(modes)]
            name=f'p{procs}-r{read}-h{hot}-rep{rep}-{backend}-{placement}-{dram}'
            cmd=[str(binary),'--objects',str(a.objects),'--operations',str(a.operations),'--processes',str(procs),'--read-percent',str(read),'--hot-percent',str(hot),'--placement',placement,'--dram-percent',str(dram)]
            if backend=='dax':cmd+=['--dax','/dev/dax0.0','--offset','0']
            guard=[sys.executable,str(ROOT/'sw/workloads/run_guarded.py'),'--out',str(out/name),'--backend',backend,'--threads',str(procs),'--native-acceptance',str(a.native_acceptance.resolve()),*cmd]
            subprocess.run(guard,check=True)
            result=json.loads((out/name/'result.json').read_text());assert result['passed']
            row=json.loads((out/name/'stdout').read_text());assert row['passed'] and row['hardware']==(backend=='dax')
            assert row['objects']==a.objects and row['writes']==row['version_sum']
            if backend=='dax':assert row['aggregate_dram_bytes']<=a.objects*1024/2
            rows.append(dict(name=name,rep=rep,**row));(out/'measurements.json').write_text(json.dumps(rows,indent=2)+'\n')
    # Never declare the target from missing controls or mismatched work.
    controls={(r['processes'],r['read_percent'],r['hot_percent'],r['rep']):r for r in rows if not r['hardware']}
    for row in rows:
        c=controls[row['processes'],row['read_percent'],row['hot_percent'],row['rep']]
        assert (row['reads'],row['writes'])==(c['reads'],c['writes'])
        row['slowdown_vs_matched_dram']=row['max_worker_ns']/c['max_worker_ns']
    (out/'measurements.json').write_text(json.dumps(rows,indent=2)+'\n')
    (out/'DONE.json').write_text(json.dumps(dict(passed=True,cases=len(rows),target_assessment='Report each workload and all paired observations; no pooled target claim.'))+'\n')
if __name__=='__main__':main()
