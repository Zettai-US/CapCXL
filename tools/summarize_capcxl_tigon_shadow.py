#!/usr/bin/env python3
"""Audit protected S21 Tigon row-shadow scan and its exact DRAM footprint."""
import argparse,hashlib,json,statistics
from pathlib import Path

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def need(x,m):
 if not x:raise ValueError(m)
def main():
 a=argparse.ArgumentParser(description=__doc__);a.add_argument('--input',type=Path,required=True);a.add_argument('--output',type=Path,required=True);x=a.parse_args();p=x.input
 status=json.loads((p/'result.json').read_text());identity=json.loads((p/'identity.json').read_text());rows=json.loads((p/'results.json').read_text());plan=json.loads((p/'plan.json').read_text())
 need(status['passed'] and status['native_cxl_hardware'] and status['tigon_shadow_scan'] and status['hardware_protection_retained'],'not accepted scan')
 need(status['jobs']==84 and status['repetitions']==7 and len(rows)==len(plan)==84,'incomplete scan')
 need(status['boot_id']==identity['boot_id'] and identity['image']['current_image_verified'] and identity['image']['flash_sha256_verified'],'identity mismatch')
 need(identity['mode']=='protected' and identity['cache_type']=='UC' and identity['tigon_shadow_scan'],'wrong arm')
 for name,key in [('source','source_manifest_sha256'),('binary','binary_manifest_sha256')]:need(sha(p/(name+'-sha256.json'))==identity[key],name+' manifest drift')
 need([r['job'] for r in rows]==plan,'plan drift')
 groups={};oracles={}
 for item in rows:
  j=item['job'];v=item['result'];c=v['config'];key=(j['label'],j['rep'],j['shadow_pct']);need(key not in oracles,'duplicate sample');oracles[key]=item
  need(sha(p/item['log'])==item['log_sha256'],'log drift')
  lines=[json.loads(t.removeprefix('LAM_WORKLOAD_RESULT ')) for t in (p/item['log']).read_text().splitlines() if t.startswith('LAM_WORKLOAD_RESULT ')]
  need(lines==[v],'raw result drift')
  need(j['app_check']==1 and j['family']==v['family']=='tigon' and v['passed'] and v['backend']=='cxl' and v['cache_type']=='UC' and v['lam_enabled'],'wrong protocol')
  need(v['pregrant_denied'] and v['revoked_fault'] and v['different_va'] and not v['file_fixture'] and item['aer_unchanged'],'hardware or sharing oracle')
  need(item['before']==item['after']==identity['initial_state'] and item['before']['state']=='ready','protection drift')
  need(c['shadow_pct']==j['shadow_pct'] and c['shadow_bytes']==c['keys']*c['value_bytes']*j['shadow_pct']//100,'capacity mismatch')
  need(v['operations']==sum(w['operations'] for w in v['workers']) and v['operations']==8192,'work mismatch')
  groups.setdefault(j['label'],{}).setdefault(j['shadow_pct'],[]).append(v['wall_ns'])
 result=[]
 for label,modes in sorted(groups.items(),key=lambda z:int(z[0])):
  need(set(modes)=={0,50,100} and all(len(x)==7 for x in modes.values()),'missing mode')
  base=statistics.median(modes[0]);entry=dict(read_pct=int(label),baseline_ms=base/1e6,variants=[])
  for pct in [50,100]:
   ms=statistics.median(modes[pct]);entry['variants'].append(dict(shadow_pct=pct,shadow_bytes=512*1010*pct//100,median_ms=ms/1e6,speedup=base/ms,range_ms=[min(modes[pct])/1e6,max(modes[pct])/1e6],baseline_range_ms=[min(modes[0])/1e6,max(modes[0])/1e6]))
  result.append(entry)
 report=dict(passed=True,native_cxl_hardware=True,jobs=84,configurations=4,repetitions=7,boot_id=status['boot_id'],image_sha256=identity['image']['rbf_sha256'],scope='Two-process trusted-kernel S21 Tigon fixture; shared DRAM shadow serves selected reads and CXL remains write-through source of truth',full_tigon_distribution=False,hostile_os_safe=False,revocation_contract='Shared DRAM shadow must be inaccessible or invalidated at withdrawal; benchmark only revokes after all work',capacity='50% shadow uses 258560 DRAM bytes, 44.8% of 577600 used CXL bytes; 100% is diagnostic and exceeds a 50%-of-CXL footprint budget',formula='median(baseline wall_ns)/median(shadow wall_ns)',uncertainty='Seven randomized same-boot repeats per mode, descriptive ranges only',results=result,inputs={n:sha(p/n) for n in ['result.json','identity.json','results.json','plan.json']})
 x.output.parent.mkdir(parents=True,exist_ok=True);x.output.write_text(json.dumps(report,indent=2)+'\n')
 for e in result:
  print(e['read_pct'],e['baseline_ms'],[(v['shadow_pct'],round(v['speedup'],3),v['shadow_bytes']) for v in e['variants']])
 print('TIGON_SHADOW_AUDIT_PASS')
if __name__=='__main__':main()
