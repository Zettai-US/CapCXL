#!/usr/bin/env python3
"""File/DRAM functional controls for the DAX comparison; never hardware evidence."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--suite',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();r=a.suite.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
    for name in ['source-sha256.json','binary-sha256.json']:
        for file,digest in json.loads((r/name).read_text()).items():assert sha(r/file)==digest,file
    fixture=out/'mmap-fixture.bin'
    with fixture.open('wb') as f:f.truncate(64<<20)
    conf=out/'node.conf';conf.write_text('local_node_id=0\nnum_nodes=1\nnode0=127.0.0.1:19712:0:1073741824\n')
    cpus=sorted(os.sched_getaffinity(0));assert len(cpus)>=2
    ar=r/'sources/damer/workloads/agent_sharing'
    env=dict(os.environ,CAPCXL_BENCH_LAM='off',CAPCXL_BENCH_CPU0=str(cpus[0]),
             CAPCXL_BENCH_CPU1=str(cpus[1]),CAPCXL_DAX_DEVICE=str(fixture),
             CAPCXL_BENCH_LIBRARY=str(r/'fixture-bin/liblam_arena.so'),
             LD_LIBRARY_PATH=str(r/'fixture-bin')+':'+str(r/'bin'),
             PYTHONPATH=str(ar),OMP_NUM_THREADS='1',CAPCXL_WORKLOAD_OPT='baseline',
             CAPCXL_GRAPH_MODE='baseline')
    configs=[]
    for n in [64,512,4096]:
        for op in ['get','put']:configs.append(('libpgas','pgas',[conf,64,n,512,op]))
    for f,b in [('memcached-pgas','memcached'),('tigon','tigon')]:
        for pct in [100,50,0]:configs.append((f,b,([conf] if b=='memcached' else [])+[32,pct,200]))
    for alg in ['bfs','sssp','cc','pr','tc']:configs.append(('gapbs','gapbs',[conf,256,alg]))
    for kind in ['read','search','append','mixed']:configs.append(('arvm',None,['--kind',kind,'--capacity',4096,'--steps',20]))
    results=[]
    def run(label,argv,e,expected=None):
        with (out/(label+'.log')).open('w') as log:
            proc=subprocess.run(list(map(str,argv)),env=e,stdout=log,stderr=subprocess.STDOUT,timeout=90)
        text=(out/(label+'.log')).read_text()
        if expected:
            assert proc.returncode!=0 and expected in text and 'LAM_WORKLOAD_RESULT ' not in text,(label,text)
            results.append(dict(name=label,negative=True,passed=True,oracle=expected));return
        rows=[json.loads(s.removeprefix('LAM_WORKLOAD_RESULT ')) for s in text.splitlines() if s.startswith('LAM_WORKLOAD_RESULT ')]
        assert proc.returncode==0 and len(rows)==1,(label,proc.returncode,text)
        row=rows[0];assert row['passed'] and row['backend']==e['CAPCXL_BENCH_BACKEND'],row
        assert row['file_fixture']==(row['backend']=='dax-file-fixture') and row['cache_type']=='WB'
        assert row['different_va'] and row['owner_pid']!=row['recipient_pid']
        assert not row['lam_enabled'] and not row['pregrant_denied'] and not row['revoked_fault']
        assert row['key_transport']=='none' and row['grant_ns']==row['withdraw_ns']==0
        assert row['operations']>0 and row['operations']==sum(w['operations'] for w in row['workers'])
        results.append(dict(name=label,passed=True,result=row))
    for index,(family,binary,args) in enumerate(configs):
        for backend in ['dram','dax-file-fixture']:
            for checks in [0,1]:
                directory='raw-bin' if not checks else 'bin'
                argv=[r/directory/binary] if binary else ['python3',ar/'lam_bench.py']
                fixture_dir='fixture-bin' if checks else 'fixture-raw-bin'
                e=dict(env,CAPCXL_BENCH_BACKEND=backend,CAPCXL_APP_CHECK=str(checks),
                       LD_LIBRARY_PATH=str(r/fixture_dir)+':'+str(r/directory),
                       CAPCXL_BENCH_LIBRARY=str(r/fixture_dir/'liblam_arena.so'))
                label=f'{index:02}-{family}-{backend}-checks{checks}'
                run(label,argv+args,e)
                if family=='gapbs' and not checks:
                    text=(out/(label+'.log')).read_text()
                    metrics=[json.loads(s.removeprefix('GAPBS_OPT_RESULT ')) for s in text.splitlines() if s.startswith('GAPBS_OPT_RESULT ')]
                    assert len(metrics)==2 and all(m['permission_checks']==0 and m['allocator_record_bytes']==0 for m in metrics)
        reference=results[-1]['result']
        for item in results[-4:]:
            for field in ['family','config','operations','arena_bytes','used_bytes','control_bytes']:
                assert item['result'][field]==reference[field],(index,field)
        print('FUNCTIONAL_PASS',index+1,len(configs),family,flush=True)
    argv=[r/'raw-bin/pgas',conf,64,64,512,'put']
    base=dict(env,CAPCXL_BENCH_BACKEND='dax-file-fixture',CAPCXL_APP_CHECK='0',
              LD_LIBRARY_PATH=str(r/'fixture-raw-bin')+':'+str(r/'raw-bin'),
              CAPCXL_BENCH_LIBRARY=str(r/'fixture-raw-bin/liblam_arena.so'))
    run('no-file-fallback',argv,dict(base,CAPCXL_BENCH_BACKEND='dax'),'DAX must be a character device')
    run('not-any-character-device',argv,dict(base,CAPCXL_BENCH_BACKEND='dax',CAPCXL_DAX_DEVICE='/dev/null'),'actual device DAX required')
    short=out/'short.bin';short.write_bytes(bytes(4096))
    run('undersized-file',argv,dict(base,CAPCXL_DAX_DEVICE=str(short)),'fixture file size')
    run('fixture-excluded-production',argv,dict(base,LD_LIBRARY_PATH=str(r/'raw-bin')),'file fixture excluded from hardware binary')
    run('raw-cannot-tag',argv,dict(base,CAPCXL_BENCH_LAM='on'),'unprotected DAX has no LAM handle')
    run('raw-cannot-protect',argv,dict(base,CAPCXL_BENCH_BACKEND='cxl'),'raw arena cannot enable CapCXL protection')
    # The standard trace oracle must detect a real omitted shared-memory write.
    h=r/'harness';source=(h/'pgas.c').read_text();old='bs_require(!pgas_put(&ctx,objects[k],buf,bytes),"put");'
    assert source.count(old)==1
    (out/'omitted-put.c').write_text(source.replace(old,'/* omitted timed write */;'))
    pg=r/'raw-pgas';exe=out/'omitted-put'
    subprocess.run(list(map(str,['cc','-O2','-std=gnu11','-I'+str(h),'-I'+str(pg/'include'),out/'omitted-put.c',r/'bin/pgas_adapter.o',
        *['-Wl,--wrap='+n for n in ['cxl_init','cxl_alloc','cxl_free','cxl_finalize']],r/'comparison-build/raw/libpgas.a',
        '-L'+str(r/'raw-bin'),'-llam_arena','-pthread','-lrt','-o',exe])),check=True)
    run('lost-put-detected',[exe,*argv[1:]],base,'shared payload bytes')
    fixture.unlink()
    report=dict(passed=True,hardware_measurement=False,native_cxl_hardware=False,
                scope='shared-file and DRAM correctness only; no DAX device, FPGA timing, or LAM-on validation',
                cases=results,source_manifest_sha256=sha(r/'source-sha256.json'),
                binary_manifest_sha256=sha(r/'binary-sha256.json'),checker_sha256=sha(Path(__file__)))
    (out/'result.json').write_text(json.dumps(report,indent=2)+'\n')
    print('DAX_WORKLOAD_FUNCTIONAL_PASS',len(results),flush=True)

if __name__=='__main__':main()
