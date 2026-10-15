"""Replace only the reserved native image from an idle factory boot.

Read the shu sudo password from stdin. Program with priority -1, verify the
flash payload and unchanged neighboring entries, then select priority 0 for a
subsequent coldboot. Never reload a live FPGA or issue a host power operation.
An existing output directory is a partial operation to inspect, not to retry.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--package', type=Path, required=True)
parser.add_argument('--preflight', type=Path, required=True)
parser.add_argument('--container', required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
factory = 'ia780i_cardtest01_bbrev1_pwr_v1.0.rbf'
native_offset = 122093568
next_offset = 146305024

def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)

def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()

def read(path):
    return json.loads(path.read_text())

def stamp():
    return datetime.now(timezone.utc).isoformat()

require(re.fullmatch(r'capcxl-capacity-usb[0-9]+', args.container), 'Unexpected owned container')
package = args.package.resolve()
assembly = read(package/'assembly.json')
review = read(package/'acceptance-review.json')
require(assembly['state'] == 'PACKAGED' and assembly['physical_timing_passed'], 'Unfinished assembly')
require(review['approved_for_controlled_hardware_test'] and review['physical_capacity_bytes'] == 2**35, 'Missing 32 GiB candidate review')
require(assembly['review_sha256'] == sha(package/'acceptance-review.json'), 'Changed candidate review')
images = [a for a in assembly['artifacts'] if Path(a['file']).suffix == '.rbf']
require(len(images) == 1, 'Ambiguous image')
artifact = images[0]
image = Path(artifact['file']).resolve()
new = image.name
require(image.parent == package and re.fullmatch(r'capcxl_[a-zA-Z0-9_]+\.rbf', new), 'Unexpected image path')
require(image.stat().st_size == artifact['bytes'] and sha(image) == artifact['sha256'], 'Local payload changed')
reserved = ((artifact['bytes']+16383)//16384+1)*16384
require(native_offset+reserved <= next_offset, 'Payload plus guard exceeds native slot')
erase_end = ((native_offset+artifact['bytes']+65535)//65536)*65536
require(native_offset % 65536 == 0 and erase_end <= next_offset,
        'Flash erase span exceeds the reviewed slot')
preflight = read(args.preflight)
require(preflight['card_serial'] == '9100125' and preflight['current_image'] == factory,
        'Unexpected preflight card or running image')
old = preflight['native_image']
old_sha = preflight['native_sha256']
require(old != new and re.fullmatch(r'capcxl_[a-zA-Z0-9_]+\.rbf', old), 'Unexpected replacement target')
require(re.fullmatch(r'[a-f0-9]{64}', old_sha), 'Missing rollback hash')
expected = preflight['entries']
require(expected[old]['offset'] == native_offset and expected[old]['priority'] == -1,
        'Native image must be inactive before replacement')
require(expected[factory]['priority'] == 1, 'Factory fallback priority changed')
require(min(e['offset'] for e in expected.values() if e['offset'] > native_offset) == next_offset,
        'Unexpected next image boundary')
require(not any(e['priority'] == 0 for e in expected.values()), 'Another image is selected')
for name,entry in expected.items():
    if name != old:
        require(not (entry['offset'] < erase_end and entry['offset']+entry['size'] > native_offset),
                'Erase span overlaps another image: '+name)
require(re.fullmatch(r'[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]',preflight['factory_bdf']),
        'Invalid factory PCI identity')
password = sys.stdin.readline().rstrip('\n')
require(bool(password), 'Missing sudo credential on stdin')
args.output.mkdir(parents=False, exist_ok=False)
journal = (args.output/'actions.jsonl').open('x', buffering=1)

def event(**fields):
    journal.write(json.dumps({'utc': stamp(), **fields})+'\n')
    journal.flush()
    os.fsync(journal.fileno())

def run(label, argv, timeout=900):
    event(state='INTENT', label=label, argv=argv)
    command = "sudo -S -p '' " + shlex.join(['docker', 'exec', args.container, *argv])
    r = subprocess.run(['ssh', '-o', 'ConnectTimeout=10', 'shu', command],
                       input=password+'\n', text=True, capture_output=True, timeout=timeout)
    (args.output/(label+'.stdout')).write_text(r.stdout)
    (args.output/(label+'.stderr')).write_text(r.stderr)
    event(state='RETURNED', label=label, exit_code=r.returncode)
    require(r.returncode == 0, label+' failed; inspect partial operation')
    return r.stdout

def fpga(label, *argv, json_mode=True):
    raw = run(label, ['bw_bmc_fpga_load', *(['--json'] if json_mode else []), '-i', 'USB', *argv])
    if not json_mode:
        return raw
    data = json.JSONDecoder().raw_decode(raw[raw.index('{'):])[0]
    require(data['status'] is True, label+' returned failure')
    return data['data']

def flash_hash(label, name):
    words = fpga(label, 'hash', name, json_mode=False).split()
    require(len(words) >= 2 and re.fullmatch(r'[a-f0-9]{64}', words[0]) and words[1] == name,
            'Unexpected flash hash response')
    return words[0]

def entries(table):
    result = {e['name']: e for e in table if e['name'] != '<unused>'}
    require(len(result) == sum(e['name'] != '<unused>' for e in table), 'Duplicate flash names')
    return result

def idle_host(label):
    script = """from pathlib import Path
import json
assert Path('/proc/sys/kernel/random/boot_id').read_text().strip() == %r, 'Boot changed'
p = Path('/sys/bus/pci/devices') / %r
assert (p/'vendor').read_text().strip() == '0x12ba'
assert (p/'device').read_text().strip() == '0x0075'
assert not (p/'driver').exists() and (p/'enable').read_text().strip() == '0'
for directory, pattern in [('/sys/bus/cxl/devices','mem*'),('/sys/bus/cxl/devices','region*'),('/sys/bus/dax/devices','*')]:
    assert not list(Path(directory).glob(pattern)), (directory, pattern)
for module in ('cxl_type2_accel','ia780i_eth','capcxl_memory','kmem'):
    assert not Path('/sys/module',module).exists(), module
print('Verified expected factory boot, idle disabled PF, no native memory or DAX')
""" % (preflight['boot_id'],preflight['factory_bdf'])
    event(state='INTENT', label=label)
    r = subprocess.run(['ssh','-o','ConnectTimeout=10','6787p','python3 -'],
                       input=script, text=True, capture_output=True, timeout=30)
    (args.output/(label+'.txt')).write_text(r.stdout+r.stderr)
    event(state='RETURNED',label=label,exit_code=r.returncode)
    require(r.returncode == 0, 'Factory host is not idle or changed since preflight')

def check_other_entries(table, before):
    require(set(table) == (set(before)-{old})|{new}, 'Unexpected flash entries')
    for name in set(before)-{old}:
        require(table[name] == before[name], 'Unrelated flash metadata changed: '+name)
    require(table[new]['offset'] == native_offset and table[new]['size'] == artifact['bytes'],
            'New payload location/length differs')

event(state='START', package=str(package), package_sha256=sha(package/'assembly.json'),
      preflight_sha256=sha(args.preflight), reserved_bytes=reserved)
idle_host('host-before-flash')
cards = json.loads(run('card-identity', ['bw_card_list','--json','-i','USB']))
require(len(cards) == 1 and cards[0]['serial_number'] == '9100125', 'Wrong physical card')
require(fpga('running-before','current')['current_image'] == factory, 'Factory image is not running')
before = entries(fpga('table-before','table')['table'])
require(before == expected, 'Flash layout changed since reviewed preflight')
require(flash_hash('rollback-flash-hash', old) == old_sha, 'Unexpected old native payload')
require(run('rollback-file-hash',['sha256sum','/artifacts/rollback/'+old]).split()[0] == old_sha,
        'Rollback file is unavailable or incorrect')
require(run('candidate-file-hash',['sha256sum','/artifacts/image/'+new]).split()[0] == artifact['sha256'],
        'Staged candidate differs')
factory_sha = flash_hash('factory-flash-hash-before', factory)
idle_host('host-immediately-before-replace')
fpga('delete-native','delete',old)
fpga('program-inactive','program','/artifacts/image/'+new,hex(native_offset),'-p','-1','-d')
require(flash_hash('candidate-flash-hash',new) == artifact['sha256'], 'Programmed payload differs')
after = entries(fpga('table-inactive','table')['table'])
check_other_entries(after,before)
require(after[new]['priority'] == -1, 'Candidate must remain inactive during verification')
require(flash_hash('factory-flash-hash-after',factory) == factory_sha, 'Factory fallback hash changed')
idle_host('host-before-select')
require(fpga('running-before-select','current')['current_image'] == factory, 'Running image changed')
fpga('select-verified-candidate','priority','0',new)
selected = entries(fpga('table-selected','table')['table'])
check_other_entries(selected,before)
require(selected[new]['priority'] == 0, 'Candidate selection failed')
require(fpga('running-after-select','current')['current_image'] == factory, 'Unexpected live image change')
result = dict(utc=stamp(),image=new,sha256=artifact['sha256'],bytes=artifact['bytes'],
              offset=native_offset,card_serial='9100125',old_image=old,old_sha256=old_sha,
              factory_sha256=factory_sha,all_other_entries_unchanged=True,
              flash_sha256_verified=True,selected_for_next_boot=True,cold_booted=False,
              hardware_memory_passed=False)
(args.output/'flash-verified.json').write_text(json.dumps(result,indent=2)+'\n')
event(state='COMPLETE',**result)
journal.close()
print('Flash verified and selected; running factory image unchanged. Coldboot required.',flush=True)
