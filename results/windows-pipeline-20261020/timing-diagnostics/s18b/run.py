from pathlib import Path
import os, subprocess, json, time
Path('/proc/self/oom_score_adj').write_text('1000')
out=Path(__file__).resolve().parent
env=dict(os.environ,LM_LICENSE_FILE='/opt/altera_pro/25.1/lic_qsim_24_any.dat',ALTERAD_LICENSE_FILE='/opt/altera_pro/25.1/lic_qsim_24_any.dat',QUARTUS_ROOTDIR='/opt/altera_pro/25.1/quartus')
report=dict(scope='Standalone internal timing diagnostic only',numa_node=1,cgroup_memory_max_gib=20,stages={})
for stage,tool in [('build','quartus_sh'),('report','quartus_sta')]:
 start=time.monotonic()
 with (out/(stage+'.log')).open('w') as log:
  rc=subprocess.run(['numactl','--membind=1','/opt/altera_pro/25.1/quartus/bin/'+tool,'-t',stage+'.tcl'],cwd=out,env=env,stdout=log,stderr=subprocess.STDOUT).returncode
 report['stages'][stage]=dict(exit_code=rc,seconds=time.monotonic()-start)
 (out/'status.json').write_text(json.dumps(report,indent=2)+'\n')
 if rc:break
print(report,flush=True)
