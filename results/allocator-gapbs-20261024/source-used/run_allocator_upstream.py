from pathlib import Path
import subprocess,json,os,time
root=Path('/root/CapCXL');repo=root/'build/allocator-gapbs-20261024/allocator';out=root/'results/allocator-gapbs-20261024/upstream';out.mkdir(exist_ok=True)
results=[]
for mode in ['release','asan-ubsan']:
 build=out/mode;build.mkdir(exist_ok=True)
 flags='-std=c11 -Wall -Wextra -g -D_POSIX_C_SOURCE=200809L -Iinclude -Isrc '+('-O2' if mode=='release' else '-O1 -fsanitize=address,undefined -fno-omit-frame-pointer')
 link='-pthread -lrt'+(' -fsanitize=address,undefined' if mode!='release' else '')
 cmd=['make','-j4','BUILD='+str(repo/('build-'+mode)),'CFLAGS='+flags,'LDFLAGS='+link,'all']
 with (build/'build.log').open('w') as log:r=subprocess.run(cmd,cwd=repo,stdout=log,stderr=subprocess.STDOUT)
 row={'mode':mode,'build_exit':r.returncode,'commands':[cmd],'tests':[]}
 if not r.returncode:
  for name in ['basic','resize','multihost','cap','hwcap','cap_side']:
   with (build/(name+'.log')).open('w') as log:
    try:
     r=subprocess.run([str(repo/('build-'+mode)/('test_'+name))],cwd=repo,stdout=log,stderr=subprocess.STDOUT,timeout=45,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=1:abort_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'})
     rc=r.returncode
    except subprocess.TimeoutExpired:rc=124
   row['tests'].append({'name':name,'returncode':rc});print(mode,name,rc,flush=True)
 results.append(row)
(out/'results.json').write_text(json.dumps(results,indent=2)+'\n')
