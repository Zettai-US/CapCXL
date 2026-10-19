#!/usr/bin/env python3
"""Verify synthesizable keyed-host/endpoint RTL; no native x86/CXL claim."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top
from check_capcxl_mc_backend import generate_models
from check_capcxl_object_directory import MC_MODULES

KEY_SOURCES = ['rtl/capcxl_key_transport_pkg.sv','rtl/capcxl_cheri_check.sv',
    'rtl/capcxl_keyed_host.sv','rtl/capcxl_keyed_endpoint.sv','rtl/capcxl_keyed_transport.sv']


def backend_fixture(build):
    generate_models(build,sat=True,csr=True,native=True,capacity_bytes=2**35)
    text=(build/'mc_backend_ports.svh').read_text()
    ports=re.findall(r'^logic (.+) (\w+);$',text,re.M)
    axi=[(dims,name) for dims,name in ports if '_aximm_' in name and name.startswith(('ip2hdm_','hdm2ip_'))]
    assert len(axi)==44
    declarations='logic keyed_active=0;\n'+'\n'.join('logic '+dims+' keyed_'+name+';' for dims,name in axi if name.startswith('ip2hdm_'))+'\n'
    bridge=''
    bridge+='''capcxl_keyed_mem_adapter keyed_bridge (
 .clk(ipclk), .rst_n(ipresetn), .req_valid(kt_mem_valid), .req_ready(kt_mem_ready),
 .req_address(kt_mem_address), .req_write(kt_mem_write), .req_data(kt_mem_wdata),
 .rsp_valid(kt_mem_rsp_valid), .rsp_ready(kt_mem_rsp_ready), .rsp_data(kt_mem_rdata),
 .rsp_error(kt_mem_error), .fault(kt_bridge_fault),
'''
    bridge+=',\n'.join('.'+name+'('+('keyed_' if name.startswith('ip2hdm_') else '')+name+')' for _,name in axi)+'\n);\n'
    (build/'keyed_mc_bridge.svh').write_text(bridge)
    path=build/'mc_backend_dut.svh';s=path.read_text()
    for _,name in axi:
        if name.startswith('ip2hdm_'):
            for c in range(2):
                old='('+name+'['+str(c)+'])'
                replacement='(keyed_active ? keyed_'+name+'['+str(c)+'] : '+name+'['+str(c)+'])'
                assert s.count(old)==1,(name,c)
                s=s.replace(old,replacement)
    path.write_text(declarations+s)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir',type=Path,required=True)
    p.add_argument('--simulator',choices=['vcs','verilator'],default='vcs')
    p.add_argument('--case',choices=['backend','endpoint','host'],default='backend')
    p.add_argument('--sparse-capacity',action='store_true',help='Keyed path across sparse 32 GiB addresses and independent backend denials')
    p.add_argument('--mutation',choices=['drop-key','short-key','early-fence','reuse-key','ignore-epoch','wrong-reply'])
    a=p.parse_args();build=a.build_dir.resolve();build.mkdir(parents=True,exist_ok=False)
    if a.sparse_capacity and a.case!='backend':p.error('--sparse-capacity requires backend')
    sources=list(KEY_SOURCES);defines=[]
    if a.case=='backend':
        backend_fixture(build)
        top='tb_capcxl_mc_backend';marker='KEYED_BACKEND_PASS:'
        sources+=['rtl/capcxl_keyed_mem_adapter.sv','rtl/capcxl_pkg.sv',
                  'rtl/capcxl_access_control.sv','rtl/capcxl_sat_interceptor.sv','rtl/capcxl_cafu_avmm_router.sv']
        sources+=['rtl/mc_top/'+n+'.sv' for n in MC_MODULES]
        # The bridge's dimensions use the existing mc_top package.
        sources.remove('rtl/mc_top/ddr_mc_top_common_pkg.sv');sources.insert(0,'rtl/mc_top/ddr_mc_top_common_pkg.sv')
        sources+=['rtl/mc_top/emif_ip/emif/altera_emif_arch_fm_191/synth/altera_std_synchronizer_nocut.v',
                  str(build/'fifo_models.sv'),'rtl/tb/tb_capcxl_mc_backend.sv']
        defines=['+define+IA780I=1','+define+CAPCXL_TEST_CAPACITY_BITS=35',
          '+define+SIM_MC_RAM_INIT_W_ZERO_PARTIAL_ONLY=1','+define+CAPCXL_BOARD_BACKEND_MODE=1',
          '+define+CAPCXL_BACKEND_NATIVE=1','+define+CAPCXL_BACKEND_CSR=1','+define+CAPCXL_BACKEND_SAT=1',
          '+define+CAPCXL_BACKEND_KEY_TRANSPORT=1','+incdir+'+str(build),'+incdir+'+str(ROOT/'rtl/tb')]
        if a.sparse_capacity:defines+=['+define+CAPCXL_BACKEND_SPARSE_CAPACITY=1','+define+CAPCXL_KEYED_WIDE=1']
    else:
        top='tb_capcxl_keyed_'+a.case;marker='KEYED_'+a.case.upper()+'_PASS:'
        sources+=['rtl/tb/'+top+'.sv']
    mutations={
      'drop-key':('rtl/capcxl_keyed_host.sv','request_q.key<=cpu_key;',"request_q.key<={122'b0,cpu_key[5:0]};",'KEYED_CPU_ORACLE'),
      'short-key':('rtl/capcxl_keyed_endpoint.sv','keys[i]==request_q.key','keys[i][5:0]==request_q.key[5:0]','KEYED_CPU_ORACLE'),
      'early-fence':('rtl/capcxl_keyed_transport.sv','(&host_ack)','1\'b1','KEYED_EARLY_FENCE'),
      'reuse-key':('rtl/capcxl_keyed_endpoint.sv','!seen_key &&','1\'b1 &&','KEYED_MANAGEMENT_ORACLE'),
      'ignore-epoch':('rtl/capcxl_keyed_endpoint.sv','incoming.epoch==epoch &&','1\'b1 &&','KEYED_ENDPOINT_ORACLE'),
      'wrong-reply':('rtl/capcxl_keyed_host.sv','rx_header!=tx_header ||','1\'b0 ||','KEYED_HOST_ORACLE')}
    if a.mutation:
        name,old,new,oracle=mutations[a.mutation];original=(ROOT/name).read_text()
        assert original.count(old)==1
        candidate=build/Path(name).name;candidate.write_text(original.replace(old,new))
        sources[sources.index(name)]=str(candidate)
    paths=[ROOT/s for s in sources]
    paths+=[Path(__file__),ROOT/'tools/bench_capcxl_core.py',ROOT/'tools/check_capcxl_core_correctness.py',
            ROOT/'tools/check_capcxl_mc_backend.py',ROOT/'tools/check_capcxl_object_directory.py']
    if a.case=='backend':paths+=[ROOT/'rtl/tb/capcxl_keyed_transport_tests.svh']+list(build.glob('*.svh'))
    hashes={str(s):hashlib.sha256(s.read_bytes()).hexdigest() for s in paths}
    binary=compile_top(a.simulator,build,top,sources,defines)
    rc,output,seconds=execute([binary],build,build/'run.log',180)
    fatal='Fatal:' in output or '%Error' in output
    passed=(rc==0 and marker in output and not fatal)
    if a.mutation:passed=fatal and oracle in output and marker not in output
    assert hashes=={str(s):hashlib.sha256(s.read_bytes()).hexdigest() for s in paths}, 'Sources changed during verification'
    report=dict(passed=passed,simulator=a.simulator,case=a.case,mutation=a.mutation,
        negative_control=bool(a.mutation),exit_code=rc,seconds=seconds,
        source_sha256=hashes,
        evidence=[s for s in output.splitlines() if 'KEYED_' in s],
        scope='Synthesizable host-extension boundary, full-key endpoint and bridge RTL; '
              'CPU/MMU and RAM/FIFOs are test models. Uncached 64-byte profile. '
              'No x86 ISA modification, native CXL flit/link authentication or physical timing claim.')
    (build/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(output,flush=True)
    return int(not passed)

if __name__=='__main__':raise SystemExit(main())
