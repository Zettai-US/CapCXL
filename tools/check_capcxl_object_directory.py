#!/usr/bin/env python3
"""Exercise demand-filled object CEU and the actual two-stripe mc_top path."""
import argparse
import hashlib
import json
from pathlib import Path
import re

from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top
from check_capcxl_mc_backend import generate_models

OBJECT_SOURCES = ['rtl/capcxl_object_'+n+'.sv' for n in ('pkg', 'ceu', 'axi', 'csr', 'pair')]
OBJECT_SOURCES += ['rtl/capcxl_mapping_windows.sv']
MC_MODULES = ['ddr_mc_top_common_pkg', 'hdm_axi_if_pkg', 'mc_ecc_pkg', 'mc_top',
 'mc_single_chan_ip2hdm_axi_req_chans', 'mc_single_chan_hdm2ip_axi_resp_chans',
 'mc_single_chan_cdc_reqfifo_ver2', 'mc_single_chan_ram_init_ver2',
 'mc_single_chan_rmw_block_ver2', 'mc_single_chan_ecc_req', 'mc_single_chan_ecc_rsp',
 'mc_single_chan_avmm_fsm', 'mc_single_chan_avmm_rsp', 'mc_single_chan_hdm_axi_fsm',
 'mc_single_chan_devmem_errors', 'mc_devmem_top']


def generate(build, mapping_windows=False):
    generate_models(build, sat=True, csr=True, native=True, capacity_bytes=2**35)
    p = build/'mc_backend_dut.svh'
    text = p.read_text()
    # SAT outputs keep the original dut_* wires. The object pair consumes
    # these and becomes the sole input to actual mc_top on both channels.
    decl = re.findall(r'^logic (.+) (dut_\w+);$', text, re.M)
    assert len(decl) == 44
    mc = re.search(r'mc_top #\(.*?;', text, re.S).group()
    text = text.replace(mc, mc.replace('(dut_', '(object_mc_'))
    text = '\n'.join('logic '+dims+' '+name.replace('dut_', 'object_mc_')+';' for dims,name in decl)+'\n'+text
    # Only the SAT ingress sees the extra hold, not the management pause bank.
    assert text.count('.memory_pause,\n.memory_hdm_enable') == 2
    text = text.replace('.memory_pause,\n.memory_hdm_enable', '.memory_pause(memory_pause || object_hold),\n.memory_hdm_enable')
    text = text.replace('.memory_idle(&memory_idle)', '.memory_idle((&memory_idle) && object_idle)')
    text = text.replace('.NATIVE_MEMORY(1), .MEMORY_BYTES', '.NATIVE_MEMORY(1), .OBJECT_DIRECTORY(1), .MEMORY_BYTES')
    text = text.replace(".ip_read(1'b0)", '.ip_read(native_cfg_read)')
    text = text.replace('.ip_readdata()', '.ip_readdata(native_cfg_readdata)')
    text = text.replace('.ip_readdatavalid()', '.ip_readdatavalid(native_cfg_readdatavalid)')
    # This harness serializes management operations, just as the board CSR
    # arbiter does. Keep a native read's address selected until its delayed
    # response arrives; dropping native_cfg_read is not transaction completion.
    # SAT accesses here are writes only, so they select their address while
    # asserted and otherwise leave the native master's stable address visible.
    old_address = '.ip_address(native_cfg_write ? native_cfg_address : {6\'h1c, sat_cfg_address})'
    assert old_address in text
    text = text.replace(old_address,
        '.ip_address(sat_cfg_write ? {6\'h1c, sat_cfg_address} : native_cfg_address)')
    for name in ('address','read','write','writedata','byteenable','readdata','readdatavalid'):
        if name in ('readdata','readdatavalid'):
            old = '.ceu_'+name+("(64'b0)" if name=='readdata' else "(1'b0)")
        else:
            old = '.ceu_'+name+'()'
        assert old in text, old
        text = text.replace(old, '.ceu_'+name+'(object_csr_'+name+')')
    pre = '''logic object_hold, object_idle;
logic [15:0] object_csr_address;
logic object_csr_read, object_csr_write, object_csr_readdatavalid;
logic [63:0] object_csr_writedata, object_csr_readdata;
logic [7:0] object_csr_byteenable;
'''
    instance = '''
capcxl_object_pair #(.PAYLOAD_BYTES(TEST_PAYLOAD), .CACHE_LINES(2), .RETIRED_PAGE(52'h20000)) objects (
 .clk(ipclk), .rst_n(ipresetn), .memory_pause, .upstream_idle(&memory_idle), .host_id(16'd1),
 .lab_dax_bypass(memory_cap[199]),
 .admission_hold(object_hold), .idle(object_idle),
 .csr_address(object_csr_address[8:0]), .csr_read(object_csr_read), .csr_write(object_csr_write),
 .csr_writedata(object_csr_writedata), .csr_byteenable(object_csr_byteenable),
 .csr_readdata(object_csr_readdata), .csr_readdatavalid(object_csr_readdatavalid),
'''
    if mapping_windows:
        instance = instance.replace('#(.PAYLOAD_BYTES', '#(.MAPPING_WINDOWS(1), .PAYLOAD_BYTES')
        text = text.replace('.OBJECT_DIRECTORY(1)', '.OBJECT_DIRECTORY(1), .MAPPING_WINDOWS(1)')
    conns = []
    for _, name in decl:
        suffix = name.split('_aximm_', 1)[1]
        conns += [f' .s_{suffix}({name})', f' .m_{suffix}({name.replace("dut_", "object_mc_")})']
    p.write_text(pre+text+instance+',\n'.join(conns)+'\n);\n')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir', type=Path, required=True)
    p.add_argument('--simulator', choices=['verilator','vcs'], default='verilator')
    p.add_argument('--case', choices=['all','control','backend'], default='all')
    p.add_argument('--mapping-windows', action='store_true')
    p.add_argument('--dax-ablation', action='store_true',
                   help='Lab-only full SAT/context/window/directory bypass with retained HDM/backend')
    a = p.parse_args()
    if a.dax_ablation and not a.mapping_windows:
        p.error('--dax-ablation requires --mapping-windows')
    build = a.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    reports=[]
    for top, source_names, defines in [
        ('tb_capcxl_object_control', [OBJECT_SOURCES[0],OBJECT_SOURCES[3],
                                    'rtl/tb/tb_capcxl_object_control.sv'], []),
        ('tb_capcxl_object_ceu', OBJECT_SOURCES[:2]+['rtl/tb/tb_capcxl_object_ceu.sv'], []),
        ('tb_capcxl_object_geometry', OBJECT_SOURCES[:2]+['rtl/tb/tb_capcxl_object_geometry.sv'], []),
        ('tb_capcxl_object_backend', OBJECT_SOURCES+
         ['rtl/capcxl_pkg.sv','rtl/capcxl_access_control.sv','rtl/capcxl_cheri_check.sv',
          'rtl/capcxl_sat_interceptor.sv','rtl/capcxl_cafu_avmm_router.sv']+
         ['rtl/mc_top/'+m+'.sv' for m in MC_MODULES]+
         ['rtl/mc_top/emif_ip/emif/altera_emif_arch_fm_191/synth/altera_std_synchronizer_nocut.v',
          str(build/'backend/fifo_models.sv'), 'rtl/tb/tb_capcxl_object_backend.sv'],
         ['+define+IA780I=1','+define+SIM_MC_RAM_INIT_W_ZERO_PARTIAL_ONLY=1',
          '+define+CAPCXL_BACKEND_SPARSE_CAPACITY=1','+define+CAPCXL_BACKEND_NATIVE=1',
          '+define+CAPCXL_BACKEND_CSR=1','+incdir+'+str(build/'backend')])]:
        if a.case == 'control' and not top.endswith('_control'):
            continue
        if a.case == 'backend' and not top.endswith('_backend'):
            continue
        directory=build/('core' if top.endswith('_ceu') else 'geometry' if top.endswith('_geometry')
                         else 'control' if top.endswith('_control') else 'backend')
        directory.mkdir(exist_ok=True)
        if top.endswith('_backend'):
            generate(directory, a.mapping_windows)
            if a.mapping_windows:
                defines += ['+define+CAPCXL_MAPPING_WINDOWS_TEST=1', '+incdir+'+str(ROOT/'rtl/tb')]
            if a.dax_ablation:
                defines += ['+define+CAPCXL_DAX_ABLATION=1']
        checked_sources = source_names + (['rtl/tb/capcxl_mapping_windows_tests.svh']
            if a.mapping_windows and top.endswith('_backend') else [])
        if a.mapping_windows and top.endswith('_backend'):
            checked_sources += ['rtl/tb/capcxl_dax_ablation_tests.svh']
        hashes = {str(s):hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in checked_sources}
        binary=compile_top(a.simulator,directory,top,source_names,defines)
        code, output, seconds=execute([binary],directory,directory/'run.log',180)
        if hashes != {str(s):hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in checked_sources}:
            raise RuntimeError('Sources changed during object-directory regression')
        passed=code==0 and top+': PASS' in output and 'Fatal:' not in output
        if a.mapping_windows and top.endswith('_backend'):
            passed &= ('DAX_ABLATION_PASS' if a.dax_ablation else 'DAX_PRODUCTION_LOCK_PASS') in output
            if a.dax_ablation:
                passed &= 'DAX_RESET_PASS' in output
        report=dict(top=top,passed=passed,seconds=seconds,simulator=a.simulator,
          mapping_windows=a.mapping_windows and top.endswith('_backend'), source_sha256=hashes,
          dax_ablation=a.dax_ablation and top.endswith('_backend'),
          evidence=[s for s in output.splitlines() if 'PASS' in s or 'Error' in s])
        reports.append(report)
        print(output,flush=True)
        if not passed: break
    result=dict(passed=len(reports)==(4 if a.case == 'all' else 1) and all(r['passed'] for r in reports),cases=reports,
      mapping_windows=a.mapping_windows,
      scope='Functional RTL with real mc_top/FIFO controls; modeled RAM/FIFOs, shortened DDR init, '
            '256 KiB payload for exhaustive management tests plus full 32 GiB geometry address sweep. '
            'No physical timing/CDC or SOF acceptance.')
    (build/'object-directory.json').write_text(json.dumps(result,indent=2)+'\n')
    return int(not result['passed'])


if __name__=='__main__':
    raise SystemExit(main())
