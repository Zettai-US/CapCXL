#!/usr/bin/env python3
"""Reproduce shared-object software correctness and metadata/proxy experiments.
Never connects to a server or opens DAX. Allocator source must be the prepared
Kaustav snapshot; its content hashes are captured with the tested sources.
"""
import argparse,hashlib,itertools,json,os,resource,signal,subprocess,shutil,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def save(p,x):p.write_text(json.dumps(x,indent=2)+'\n')
def run(cmd,log,env=None,timeout=300,negative=False):
    def setup():resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    p=subprocess.Popen(list(map(str,cmd)),cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,start_new_session=True,preexec_fn=setup)
    timed_out=False
    try:text=p.communicate(timeout=timeout)[0]
    except subprocess.TimeoutExpired:
        timed_out=True;os.killpg(p.pid,signal.SIGKILL);text=p.communicate()[0]
    log.write_text('COMMAND '+repr(list(map(str,cmd)))+'\n'+text)
    if not negative:assert p.returncode==0 and not timed_out,(log,text[-3000:])
    return p.returncode,text,timed_out

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--allocator-source',type=Path,required=True);p.add_argument('--build',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--skip-tigon',action='store_true');a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=False);build=a.build.resolve();build.mkdir(parents=True,exist_ok=True);alloc=a.allocator_source.resolve()
    tested=['sw/workloads/tigon_cxlalloc.cpp','sw/workloads/tigon_fused_object_test.cpp','sw/workloads/tigon_permission_cache_test.cpp','sw/workloads/hybrid_shared.cpp','sw/workloads/run_shared_local.py','sw/workloads/tigon/CMakeLists.txt','sw/workloads/tigon/common/CXLMemory.h','sw/workloads/tigon/protocol/TwoPLPasha/TwoPLPashaHelper.h']
    frozen={s:sha(ROOT/s) for s in tested};source_dir=out/'sources';source_dir.mkdir()
    for s in tested:
        target=source_dir/s;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/s,target)
    afiles=sorted(list(alloc.glob('src/*'))+list(alloc.glob('include/*'))+[alloc/'LICENSE'])
    for f in afiles:
        if f.is_file():
            target=source_dir/'allocator'/f.relative_to(alloc);target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(f,target)
    bin_dir=build/'allocator';bin_dir.mkdir(exist_ok=True)
    objects=[]
    for name in ['shm_alloc','shm_cap','shm_ns']:
        obj=bin_dir/(name+'.o');objects.append(obj)
        run(['gcc','-std=c11','-D_GNU_SOURCE','-O2','-pthread','-I'+str(alloc/'include'),'-I'+str(alloc/'src'),'-c',alloc/f'src/{name}.c','-o',obj],out/(name+'-build.log'))
    include=['-I'+str(ROOT/'sw/workloads/tigon/dependencies/cxlalloc'),'-I'+str(alloc/'include')]
    adapter=(ROOT/'sw/workloads/tigon_cxlalloc.cpp').read_text();software=[]
    for test in ['tigon_fused_object_test','tigon_permission_cache_test']:
        binary=build/test
        run(['g++','-std=c++14','-O2','-pthread',*include,ROOT/f'sw/workloads/{test}.cpp',ROOT/'sw/workloads/tigon_cxlalloc.cpp',*objects,'-o',binary],out/(test+'-build.log'))
        for entries in [0,4,16384]:
            name=f'{test}-{entries}';shm=f'/capcxl-local-{os.getpid()}-{entries}'
            env=dict(os.environ,CAPCXL_BACKEND='dram',CAPCXL_APP_CHECK='1',CAPCXL_SHM_NAME=shm,CAPCXL_DIR_CAPACITY='4096',CAPCXL_PERM_CACHE_ENTRIES=str(entries))
            try:rc,text,_=run([binary],out/(name+'.log'),env)
            finally:Path('/dev/shm'+shm).unlink(missing_ok=True)
            assert 'PASS' in text
            software.append(dict(name=name,passed=True,negative_control=False,entries=entries,binary_sha256=sha(binary)))
    mutations=[('ignore-lifetime','if(!(state->live.load(std::memory_order_acquire)&(1u<<part)))return false;', ''),
               ('widen-subrange','lo=part?base+o.split:base;size=part?o.size-o.split:o.first_size;','lo=base;size=o.size;'),
               ('free-too-early','last=(old&~bit)==0;','last=true;')]
    for name,old,new in mutations:
        assert adapter.count(old)==1
        source=build/(name+'.cpp');source.write_text(adapter.replace(old,new));binary=build/name
        run(['g++','-std=c++14','-O2','-pthread',*include,ROOT/'sw/workloads/tigon_fused_object_test.cpp',source,*objects,'-o',binary],out/(name+'-build.log'))
        shm=f'/capcxl-mutant-{os.getpid()}'
        env=dict(os.environ,CAPCXL_BACKEND='dram',CAPCXL_APP_CHECK='1',CAPCXL_SHM_NAME=shm,CAPCXL_DIR_CAPACITY='4096',CAPCXL_PERM_CACHE_ENTRIES='4')
        try:rc,text,timed=run([binary],out/(name+'.log'),env,30,True)
        finally:Path('/dev/shm'+shm).unlink(missing_ok=True)
        assert rc==-signal.SIGABRT and not timed and 'TIGON_FUSED_OBJECT_PASS' not in text,(name,rc,text)
        software.append(dict(name=name,passed=True,negative_control=True,exit_code=rc,candidate_sha256=sha(source)))
        shutil.copy2(source,source_dir/(name+'.cpp'))
    save(out/'allocator-tests.json',dict(passed=True,cases=software))
    # ABI probes keep measured heap/directory costs separate from std::map lower bounds.
    probe=build/'layout.c';probe.write_text('#include "shm_internal.h"\n#include <stdio.h>\nint main(){printf("{\\"block_header_bytes\\":%zu,\\"directory_entry_bytes\\":%zu,\\"region_header_bytes\\":%zu}\\n",sizeof(shm_block_hdr_t),sizeof(shm_obj_entry_t),sizeof(shm_region_hdr_t));}\n')
    run(['gcc','-I'+str(alloc/'include'),'-I'+str(alloc/'src'),probe,'-o',build/'layout'],out/'layout-build.log')
    _,text,_=run([build/'layout'],out/'layout.log');save(out/'layout.json',json.loads(text))
    hybrid=build/'hybrid-shared'
    run(['g++','-std=c++17','-O2','-Wall','-Wextra','-Werror','-fstack-usage','-pthread',ROOT/'sw/workloads/hybrid_shared.cpp','-o',hybrid],out/'hybrid-build.log')
    shutil.copy2(build/'hybrid-shared-hybrid_shared.su',out/'hybrid-stack-usage.txt')
    rows=[];hd=out/'hybrid';hd.mkdir()
    for placement,procs,read,hot,dram in itertools.product(['cache','tier'],[1,2,4,8],[100,95,50],[0,90],[0,25,50]):
        name=f'{placement}-p{procs}-r{read}-h{hot}-d{dram}'
        cmd=[hybrid,'--placement',placement,'--objects','4096','--processes',str(procs),'--read-percent',str(read),'--hot-percent',str(hot),'--dram-percent',str(dram),'--operations','20000']
        _,text,_=run(cmd,hd/(name+'.log'),timeout=60);row=json.loads(text)
        assert row['passed'] and not row['hardware'] and row['version_sum']==row['writes']
        if dram:assert row['aggregate_dram_bytes']<=row['dram_budget_bytes']
        rows.append(dict(name=name,command=list(map(str,cmd)),**row))
    save(hd/'measurements.json',rows)
    mutant=build/'hybrid-stale'
    run(['g++','-std=c++17','-O2','-pthread','-DCAPCXL_TEST_STALE_VERSION',ROOT/'sw/workloads/hybrid_shared.cpp','-o',mutant],out/'hybrid-mutant-build.log')
    rc,text,timed=run([mutant,'--processes','2','--dram-percent','50'],out/'hybrid-mutant.log',timeout=3,negative=True)
    assert 'stale or torn payload' in text and rc!=0
    save(out/'hybrid-mutant.json',dict(detected=True,exit_code=rc,remaining_participants_killed=timed,oracle='stale or torn payload',binary_sha256=sha(mutant)))
    tigon=[]
    if not a.skip_tigon:
        stage=build/'allocator-stage';stage.mkdir(exist_ok=True)
        for name,target in [('upstream',alloc),('bin',bin_dir)]:
            link=stage/name
            if not link.exists():link.symlink_to(target,target_is_directory=True)
        run(['/usr/bin/cmake','-S',ROOT/'sw/workloads/tigon','-B',build/'tigon','-DCMAKE_POLICY_VERSION_MINIMUM=3.5','-DCMAKE_C_COMPILER=/usr/bin/clang-18','-DCMAKE_CXX_COMPILER=/usr/bin/clang++-18','-DCAPCXL_ALLOCATOR_ROOT='+str(stage)],out/'tigon-configure.log')
        run(['/usr/bin/cmake','--build',build/'tigon','--target','bench_ycsb','bench_tpcc','-j4'],out/'tigon-build.log',timeout=600)
        td=out/'tigon';td.mkdir();binary=build/'tigon/bench_ycsb'
        for keys,workers in [(4096,1),(65536,4)]:
            for compact,fused in itertools.product([0,1],[0,1]):
                name=f'k{keys}-w{workers}-f{fused}-d{compact}';shm=f'/capcxl-tigon-{os.getpid()}'
                opts=dict(CAPCXL_BACKEND='dram',CAPCXL_APP_CHECK='1',CAPCXL_PERM_CACHE_ENTRIES='16384',CAPCXL_TIGON_FUSE_OBJECTS=str(fused),CAPCXL_DIR_CAPACITY=str(keys*(1 if fused else 2)+4096 if compact else 1048576),CAPCXL_SHM_NAME=shm)
                cmd=[binary,'--logtostderr=1','--id=0','--servers=127.0.0.1:19824',f'--threads={workers}','--io=1','--partition_num=1','--protocol=TwoPLPasha','--query=rmw',f'--keys={keys}','--read_write_ratio=95','--read_only_ratio=0','--cross_ratio=0','--cxl_backend=dax','--cxl_memory_resource=/dev/dax0.0','--pre_migrate=All','--enable_scc=1','--scc_mechanism=NoOP','--migration_policy=Eagerly','--use_cxl_transport=1','--time_to_run=3','--time_to_warmup=1','--cpu_affinity=0']
                try:_,text,_=run(cmd,td/(name+'.log'),dict(os.environ,**opts),90)
                finally:Path('/dev/shm'+shm).unlink(missing_ok=True)
                assert 'CAPCXL_YCSB_CONTENT_PASS' in text
                storage=json.loads(re.findall(r'CAPCXL_TIGON_STORAGE (\{[^\n]+\})',text)[-1]);assert bool(storage['pairs'])==bool(fused)
                stats=json.loads(re.findall(r'CAPCXL_TIGON (\{[^\n]+\})',text)[-1])
                tigon.append(dict(name=name,keys=keys,workers=workers,fused=fused,compact_directory=compact,backend='local-posix-dram',hardware=False,content_verified=True,storage=storage,stats=stats,command=list(map(str,cmd)),environment=opts))
                print(name,'PASS',flush=True)
        save(td/'measurements.json',tigon)
    assert frozen=={s:sha(ROOT/s) for s in tested},'sources changed during run'
    save(out/'report.json',dict(passed=True,hardware=False,baseline_commit='a7822a8fc2c8714c0869c8da9e59d9c4472f5b52',source_sha256=frozen,allocator_source_sha256={str(f.relative_to(alloc)):sha(f) for f in afiles if f.is_file()},allocator_tests=len(software),hybrid_cases=len(rows),tigon_cases=len(tigon),hybrid_binary_sha256=sha(hybrid),scope='Source correctness, storage measurements and local DRAM proxy. CXL slowdown target unverified; no server touched.'))
    print('SHARED_LOCAL_PASS',len(software),len(rows),len(tigon),flush=True)
if __name__=='__main__':main()
