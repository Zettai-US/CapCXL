"""Only read final identity and health, after the workload suite exits."""
import json, re, subprocess, sys
from pathlib import Path
root=Path('/root/capcxl-shared-hw-20261015');out=root/'evidence/workloads/postflight'
assert json.loads((out.parent/'DONE.json').read_text())['passed']
out.mkdir(exist_ok=False)
sys.path.insert(0,str(root/'tools'))
from capcxl_kernel_log import kernel_log_delta
subprocess.run(['python3',str(root/'tools/probe_capcxl_hardware.py'),'--output',str(out/'status.json')],check=True,stdout=(out/'probe.stdout').open('w'))
status=json.loads((out/'status.json').read_text());native=json.loads((root/'evidence/full-acceptance/result.json').read_text())
assert status['boot_id']==native['boot_id'] and status['identity_ready'] and status['dax_users']['dax0.0']['exit_code']==1
aer={str(p):p.read_text() for p in Path('/sys/bus/pci/devices').glob('*/aer_*')}
(out/'aer.json').write_text(json.dumps(aer,indent=2)+'\n')
assert aer==json.loads((root/'evidence/full-acceptance/aer-before.json').read_text())
after=subprocess.check_output(['dmesg','--time-format','raw'],text=True)
before=(root/'evidence/full-acceptance/dmesg-after.log').read_text()
delta=kernel_log_delta(before,after)
(out/'new-dmesg.log').write_text(delta)
errors=bool(re.search(r'Hardware Error|Machine check|Uncorrected|Uncorrectable|AER:.*error|EDAC.*error|CXL.*error|WARNING:|BUG:|Oops:',delta,re.I))
assert not errors and not Path('/sys/module/kmem').exists()
result=dict(passed=True,boot_id=status['boot_id'],aer_files_unchanged=len(aer),new_hardware_errors=errors,kmem_loaded=False,dax_users=0,scope='Read-only CXL/AER/MCE/EDAC and kernel warning/oops guard; background NVIDIA initialization diagnostics retained separately; no payload or driver/policy changes')
(out/'result.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result))
