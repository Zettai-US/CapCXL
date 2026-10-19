#!/usr/bin/env python3
"""Reproduce seeded keyed RTL tests, semantic mutation controls and optional legacy VCS regression."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from bench_capcxl_core import ROOT
from check_capcxl_keyed_stress import MUTATIONS


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir',type=Path,required=True)
    p.add_argument('--simulator',choices=['vcs','verilator'],default='vcs')
    p.add_argument('--seed-count',type=int,default=32)
    p.add_argument('--iterations',type=int,default=4096)
    p.add_argument('--legacy',action='store_true',help='Also rerun 21-suite existing VCS matrix')
    a=p.parse_args()
    if a.seed_count<1 or a.seed_count>256 or a.iterations<512:p.error('Need 1..256 seeds and >=512 iterations')
    if a.legacy and a.simulator!='vcs':p.error('--legacy requires VCS')
    out=a.build_dir.resolve();out.mkdir(parents=True,exist_ok=False)
    seeds=[1,17,20261019,0xdeadbeef,0xffffffff,0x80000000,0x9e3779b9,0x51ed270b]
    value=0x6d2b79f5
    while len(seeds)<a.seed_count:
        value=(1664525*value+1013904223)&0xffffffff
        if value and value not in seeds:seeds.append(value)
    seeds=seeds[:a.seed_count]
    matrix=[]
    for name in ('stress','adapter','host','endpoint'):
        matrix.append((name,'stress',['--case',name,'--iterations',str(a.iterations),'--seeds']+list(map(str,seeds))))
    matrix.extend([('backend','transport',['--case','backend']),
                   ('backend32g','transport',['--case','backend','--sparse-capacity'])])
    for mutation in sorted(MUTATIONS):
        matrix.append((mutation,'stress',['--case',MUTATIONS[mutation][4],'--mutation',mutation]))
    for mutation,case in [('drop-key','backend'),('short-key','backend'),('early-fence','backend'),
                          ('reuse-key','backend'),('ignore-epoch','endpoint'),('wrong-reply','host')]:
        matrix.append((mutation,'transport',['--case',case,'--mutation',mutation]))
    rows=[]
    report=dict(simulator=a.simulator,seeds=seeds,iterations=a.iterations,suites=rows,passed=False,
                started_utc=datetime.now(timezone.utc).isoformat(),hardware_accepted=False)
    for name,tool,args in matrix:
        command=[sys.executable,str(ROOT/('tools/check_capcxl_keyed_'+tool+'.py')),
                 '--simulator',a.simulator,'--build-dir',str(out/name)]+args
        print('RUN '+name,flush=True)
        log=out/(name+'.log')
        with log.open('w') as stream:
            stream.write('COMMAND_JSON: '+json.dumps(command)+'\n');stream.flush()
            try:rc=subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,timeout=1200).returncode
            except subprocess.TimeoutExpired:rc=124
        path=out/name/'report.json'
        data=json.loads(path.read_text()) if path.is_file() else {}
        rows.append(dict(name=name,passed=rc==0 and data.get('passed',False),exit_code=rc,
            negative_control=bool(data.get('negative_control')),report=str(path.relative_to(out)),log=log.name))
        (out/'matrix.json').write_text(json.dumps(report,indent=2)+'\n')
        print(('PASS ' if rows[-1]['passed'] else 'FAIL ')+name,flush=True)
    if a.legacy:
        command=[sys.executable,str(ROOT/'tools/check_capcxl_vcs_regression.py'),'--build-dir',str(out/'legacy')]
        with (out/'legacy.log').open('w') as stream:
            rc=subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,timeout=3600).returncode
        legacy=json.loads((out/'legacy/regression.json').read_text())
        report['legacy']=dict(passed=rc==0 and legacy['passed'],reported_cases=legacy['reported_cases'],
                              negative_controls=legacy['negative_controls'])
    report['passed']=all(r['passed'] for r in rows) and report.get('legacy',{}).get('passed',True)
    report['finished_utc']=datetime.now(timezone.utc).isoformat()
    (out/'matrix.json').write_text(json.dumps(report,indent=2)+'\n')
    print('MATRIX '+('PASS' if report['passed'] else 'FAIL'),flush=True)
    return int(not report['passed'])

if __name__=='__main__':raise SystemExit(main())
