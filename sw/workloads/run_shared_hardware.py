#!/usr/bin/env python3
"""Matched hardware experiment for the shared-object harness.
Requires same-boot native acceptance and the existing exclusive device guard.
Each DAX case overwrites its benchmark extent. Never reboot or program the FPGA.
--plan-only writes a plan without accessing a device. --resume requires unchanged
inputs, boot and raw evidence and never skips failed or incomplete cases.
"""
import argparse,hashlib,json,os,random,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def save(path,value):
    tmp=path.with_suffix(path.suffix+'.tmp');tmp.write_text(json.dumps(value,indent=2)+'\n');tmp.replace(path)
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--binary',type=Path,required=True);p.add_argument('--native-acceptance',type=Path)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--repeats',type=int,default=7)
    p.add_argument('--objects',type=int,default=262144);p.add_argument('--operations',type=int,default=200000)
    p.add_argument('--profile',type=Path)
    p.add_argument('--plan-only',action='store_true');p.add_argument('--resume',action='store_true')
    a=p.parse_args()
    if not (7<=a.repeats<=15 and 131072<=a.objects<=1048576 and 20000<=a.operations<=100000000):p.error('Unsupported matrix bounds')
    # The 1088-byte records must produce a 2 MiB-aligned device-DAX mapping.
    if (a.objects*1088)%(2**21):p.error('--objects must be a multiple of 32768 for device-DAX alignment')
    if a.plan_only and a.resume:p.error('Cannot resume a plan')
    if not a.plan_only and a.native_acceptance is None:p.error('--native-acceptance required for execution')
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=a.resume);binary=a.binary.resolve()
    groups=list(__import__('itertools').product([2,4,8],[100,95,50],[0,90],range(a.repeats)))
    random.Random(14027).shuffle(groups);rows=[]
    modes=[('dram','cache',0),('dax','cache',0),('dax','cache',25),('dax','cache',50),('dax','tier',25),('dax','tier',50)]
    frozen={str(f):sha(f) for f in (binary,Path(__file__).resolve(),ROOT/'sw/workloads/run_guarded.py',ROOT/'tools/capcxl_kernel_log.py',ROOT/'tools/capcxl_hardware_profile.py')}
    if a.profile:frozen[str(a.profile.resolve())]=sha(a.profile)
    profile_args=['--profile',str(a.profile.resolve())] if a.profile else []
    manifest=dict(hardware_experiment=True,plan_only=a.plan_only,binary_sha256=sha(binary),source_sha256=frozen,
        objects=a.objects,operations_per_process=a.operations,repeats=a.repeats,groups=groups,modes=modes,
        budget='aggregate explicit payload/index/control data plus 64 KiB scratch reserve per participant; excludes baseline runtime/OS RSS',
        metric='max worker time for equal work; slowdown paired with same-process-count pure DRAM control',
        timing='initial placement excluded in all modes; private caches start empty, timed fills included',
        target=dict(slowdown_strictly_below=1.2,aggregate_dram_fraction_at_most=.5),
        scope='same-host cooperative processes, not independent coherent hosts or hostile-process isolation')
    if not a.plan_only:
        acceptance=a.native_acceptance.resolve();accepted=json.loads(acceptance.read_text())
        manifest.update(boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),kernel=os.uname().release,acceptance_sha256=sha(acceptance))
        if not (accepted['passed'] and accepted['image']['boot_id']==manifest['boot_id']):raise RuntimeError('Same-boot native acceptance required')
    if a.resume:
        # JSON normalizes tuples to lists.
        if json.loads((out/'manifest.json').read_text())!=json.loads(json.dumps(manifest)):raise RuntimeError('Manifest changed; use a fresh output directory')
    else:save(out/'manifest.json',manifest)
    if a.plan_only:
        print('SHARED_HARDWARE_PLAN',len(groups)*len(modes),'cases; no device accessed');return
    for procs,read,hot,rep in groups:
        for i in range(len(modes)):
            backend,placement,dram=modes[(i+rep)%len(modes)]
            name=f'p{procs}-r{read}-h{hot}-rep{rep}-{backend}-{placement}-{dram}'
            dest=out/name
            if a.resume and (dest/'row.json').exists():
                row=json.loads((dest/'row.json').read_text())
                if not json.loads((dest/'result.json').read_text())['passed'] or row['name']!=name:raise RuntimeError('Failed or mismatched prior case')
                if any(sha(dest/n)!=s for n,s in row['evidence_sha256'].items()):raise RuntimeError('Saved raw evidence changed')
                rows.append(row);continue
            cmd=[str(binary),'--objects',str(a.objects),'--operations',str(a.operations),'--processes',str(procs),'--read-percent',str(read),'--hot-percent',str(hot),'--placement',placement,'--dram-percent',str(dram)]
            if backend=='dax':cmd+=['--dax','/dev/dax0.0','--offset','0']
            guard=[sys.executable,str(ROOT/'sw/workloads/run_guarded.py'),'--out',str(out/name),'--backend',backend,'--threads',str(procs),'--native-acceptance',str(a.native_acceptance.resolve()),*profile_args,*cmd]
            subprocess.run(guard,check=True)
            result=json.loads((out/name/'result.json').read_text());assert result['passed']
            row=json.loads((out/name/'stdout').read_text());assert row['passed'] and row['hardware']==(backend=='dax')
            assert row['objects']==a.objects and row['writes']==row['version_sum']
            assert row['operations_per_process']==a.operations and row['processes']==procs
            assert row['read_percent']==read and row['hot_percent']==hot and row['dram_percent']==dram and row['placement']==placement
            assert row['reads']+row['writes']==procs*a.operations and row['cross_process_oracle'] and row['independent_mappings']
            if backend=='dax':assert row['aggregate_dram_bytes']<=a.objects*1024//2
            if dram:assert row['aggregate_dram_bytes']<=row['dram_budget_bytes']
            row=dict(name=name,rep=rep,**row,evidence_sha256={n:sha(dest/n) for n in ('before.json','result.json','stdout','stderr','new-dmesg.log')})
            save(dest/'row.json',row);rows.append(row);save(out/'measurements.json',rows)
            save(out/'progress.json',dict(completed=len(rows),total=len(groups)*len(modes)))
    # Never declare the target from missing controls or mismatched work.
    controls={(r['processes'],r['read_percent'],r['hot_percent'],r['rep']):r for r in rows if not r['hardware']}
    for row in rows:
        c=controls[row['processes'],row['read_percent'],row['hot_percent'],row['rep']]
        assert (row['reads'],row['writes'])==(c['reads'],c['writes'])
        row['slowdown_vs_matched_dram']=row['max_worker_ns']/c['max_worker_ns']
    if any(sha(Path(n))!=s for n,s in frozen.items()) or sha(acceptance)!=manifest['acceptance_sha256']:raise RuntimeError('Inputs changed during execution')
    save(out/'measurements.json',rows)
    save(out/'DONE.json',dict(passed=True,cases=len(rows),target_assessment='Report each workload and all paired observations; no pooled target claim.'))
if __name__=='__main__':main()
