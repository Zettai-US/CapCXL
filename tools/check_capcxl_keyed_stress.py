#!/usr/bin/env python3
"""Seeded keyed RTL stress; compile once, execute independent reproducible seeds."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top
from check_capcxl_keyed_transport import KEY_SOURCES

MUTATIONS = {
    'withdraw-host': ('rtl/capcxl_keyed_host.sv', ' || drain_xlate', '', 'KEYED_HOST_TIMEOUT_HOLD', 'host'),
    'withdraw-endpoint': ('rtl/capcxl_keyed_endpoint.sv', ' || drain_mem', '', 'KEYED_ENDPOINT_TIMEOUT_HOLD', 'endpoint'),
    'local-fault-only': ('rtl/capcxl_keyed_transport.sv', 'freeze || sync_epoch[h] || fault',
                         'freeze || sync_epoch[h] || dev_fault', 'STRESS_GLOBAL_FAULT_ORACLE', 'stress'),
    'ignore-backend-fault': ('rtl/capcxl_keyed_transport.sv', ' || backend_fault', '', 'STRESS_BACKEND_FAULT_ORACLE', 'stress'),
    'join-aw-w': ('rtl/capcxl_keyed_mem_adapter.sv', '(aw_sent || hdm2ip_aximm_awready[channel_q]) &&',
                 '(aw_sent || hdm2ip_aximm_awready[channel_q]) ||', 'ADAPTER_SPLIT_HANDSHAKE_ORACLE', 'adapter'),
    'wrong-stripe': ('rtl/capcxl_keyed_mem_adapter.sv', 'channel_q<=req_address[6]',
                     'channel_q<=!req_address[6]', 'ADAPTER_SPLIT_HANDSHAKE_ORACLE', 'adapter'),
    'accept-bad-rid': ('rtl/capcxl_keyed_mem_adapter.sv', 'hdm2ip_aximm_rid[channel_q]!=id_q ||',
                       "1'b0 ||", 'ADAPTER_RESPONSE_ORACLE', 'adapter'),
    'leak-error-data': ('rtl/capcxl_keyed_mem_adapter.sv', 'rsp_error<=1; rsp_data<=0;',
                       'rsp_error<=1; rsp_data<=hdm2ip_aximm_rdata[channel_q];', 'ADAPTER_RESPONSE_ORACLE', 'adapter'),
}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir',type=Path,required=True)
    p.add_argument('--simulator',choices=['vcs','verilator'],default='vcs')
    p.add_argument('--case',choices=['adapter','stress','host','endpoint'],default='stress')
    p.add_argument('--seeds',type=lambda s:int(s,0),nargs='+',default=[1,17,20261019,0xdeadbeef])
    p.add_argument('--iterations',type=int,default=1024)
    p.add_argument('--mutation',choices=sorted(MUTATIONS))
    a=p.parse_args()
    if a.iterations<512 or any(s<=0 or s>0xffffffff for s in a.seeds) or len(set(a.seeds))!=len(a.seeds):
        p.error('Need >=512 iterations and unique, nonzero uint32 seeds')
    if a.mutation and MUTATIONS[a.mutation][4]!=a.case:p.error('Mutation belongs to case '+MUTATIONS[a.mutation][4])
    build=a.build_dir.resolve();build.mkdir(parents=True,exist_ok=False)
    sources=list(KEY_SOURCES);defines=[];generated=[]
    top='tb_capcxl_keyed_'+a.case
    if a.case=='adapter':
        sources=['rtl/mc_top/ddr_mc_top_common_pkg.sv','rtl/capcxl_keyed_mem_adapter.sv']
        source=(ROOT/sources[1]).read_text()
        ports=re.findall(r'^\s*(?:input|output) logic (\[ddr_mc_top_common_pkg::[^\n]*?)\s+(\w+)\s*[,\n]',source,re.M)
        assert len(ports)==44,len(ports)
        header=build/'keyed_adapter_ports.svh'
        header.write_text('\n'.join('logic '+dims+' '+name+';' for dims,name in ports)+'\n')
        generated=[header];defines=['+incdir+'+str(build)]
    sources+=['rtl/tb/'+top+'.sv']
    if a.mutation:
        name,old,new,oracle,_=MUTATIONS[a.mutation]
        original=(ROOT/name).read_text();assert original.count(old)>=1
        candidate=build/Path(name).name;candidate.write_text(original.replace(old,new))
        sources[sources.index(name)]=str(candidate)
    paths=[ROOT/s for s in sources]+generated+[Path(__file__),ROOT/'tools/bench_capcxl_core.py',
        ROOT/'tools/check_capcxl_core_correctness.py',ROOT/'tools/check_capcxl_keyed_transport.py']
    hashes={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    binary=compile_top(a.simulator,build,top,sources,defines)
    rows=[]
    seeds=a.seeds if a.case in ('adapter','stress') and not a.mutation else a.seeds[:1]
    for seed in seeds:
        log=build/('seed-'+str(seed)+'.log')
        rc,out,seconds=execute([binary,'+SEED='+str(seed),'+ITERATIONS='+str(a.iterations)],build,log,180)
        fatal=bool(re.search(r'Fatal:|%Error|%Fatal',out))
        marker='KEYED_'+a.case.upper()+'_PASS:'
        passed=rc==0 and marker in out and not fatal
        if a.mutation:passed=fatal and oracle in out and marker not in out
        rows.append(dict(seed=seed,passed=passed,exit_code=rc,seconds=seconds,log=log.name,
            evidence=[s for s in out.splitlines() if 'KEYED_' in s or 'ORACLE' in s]))
        print('{} seed={} {}'.format(a.case,seed,'PASS' if passed else 'FAIL'),flush=True)
        if not passed:print(out[-5000:],flush=True)
    unchanged=hashes=={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    report=dict(passed=all(r['passed'] for r in rows) and unchanged,simulator=a.simulator,
        case=a.case,mutation=a.mutation,negative_control=bool(a.mutation),iterations=a.iterations,
        runs=rows,sources_unchanged=unchanged,source_sha256=hashes,
        scope='Real keyed RTL with behavioral CPU/MMU/AXI or line-memory peers; uncached 64B profile; no native CPU/CXL/PHY/timing acceptance.')
    (build/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return int(not report['passed'])

if __name__=='__main__':raise SystemExit(main())
