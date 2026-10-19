#!/usr/bin/env python3
"""Exercise actual mc_top with functional FIFO and Avalon memory models."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def generate_models(build, sat=False, csr=False, native=False, read_depth=1, read_window_test=False,lookup_cache_entries=0, capacity_bytes=2**32):
    text = '''`timescale 1ns/1ps
// Functional show-ahead FIFO model. No metastability or vendor timing claim.
module backend_fifo_model #(parameter W=16, D=256, A=$clog2(D)) (
 input wrclk, rdclk, aclr, wrreq, rdreq, input [W-1:0] data,
 output [W-1:0] q, output full, empty, output [A-1:0] usedw);
 logic [W-1:0] mem [D];
 integer unsigned wp=0, rp=0;
 assign full = wp-rp >= D;
 assign empty = wp == rp;
 assign usedw = A'(wp-rp);
 assign q = mem[rp % D];
 always @(posedge wrclk or posedge aclr)
   if (aclr) wp <= 0;
   else if (wrreq) begin
     assert (!full) else $fatal(1,"FIFO overflow");
     mem[wp % D] <= data; wp <= wp+1;
   end
 always @(posedge rdclk or posedge aclr)
   if (aclr) rp <= 0;
   else if (rdreq) begin
     assert (!empty) else $fatal(1,"FIFO underflow");
     rp <= rp+1;
   end
endmodule
// IA780I bypasses this encoder's output; ECC behavior is outside test scope.
module altecc_enc_latency0(input [63:0] data, output [71:0] q);
 assign q={8'b0,data};
endmodule
module reqfifo(input wrclk,rdclk,aclr,wrreq,rdreq,input [674:0] data,
 output [674:0] q,output [5:0] wrusedw,output wrfull,wrempty,rdempty);
 backend_fifo_model #(.W(675),.D(64)) f(.*,.full(wrfull),.empty(rdempty),.usedw(wrusedw));
 assign wrempty=rdempty;
endmodule
module fifo_12b_256w_show_ahead(input clock,aclr,wrreq,rdreq,input [11:0] data,
 output [11:0] q,output [7:0] usedw,output full,empty);
 backend_fifo_model #(.W(12)) f(.*,.wrclk(clock),.rdclk(clock));
endmodule
'''
    for width in (580, 16):
        text += f'''module rspfifo_{width}b_256w(input wrclk,rdclk,aclr,wrreq,rdreq,input [{width-1}:0] data,
 output [{width-1}:0] q,output [7:0] rdusedw,output wrfull,rdempty,rdfull);
 backend_fifo_model #(.W({width})) f(.*,.full(wrfull),.empty(rdempty),.usedw(rdusedw));
 assign rdfull=wrfull;
endmodule
'''
    (build / 'fifo_models.sv').write_text(text)
    header = (ROOT / 'rtl/mc_top/mc_top.sv').read_text().split(');', 1)[0]
    header = re.sub(r'//[^\n]*|/\*.*?\*/', '', header, flags=re.S)
    ports = re.findall(r'\b(input|output)\s+logic\s*((?:\[[^\]]+\]\s*)*)(\w+)', header)
    if len(ports) < 80:
        raise ValueError('MC port extraction failed')
    (build / 'mc_backend_ports.svh').write_text(''.join(f'logic {dims} {name};\n' for _, dims, name in ports))
    (build / 'mc_backend_init.svh').write_text(''.join(f"{name} = '0;\n" for direction, _, name in ports if direction == 'input'))
    instance = 'mc_top #(.REG_ON_REQFIFO_INPUT_EN(1)) dut (.*);\n'
    if sat:
        axi = [(d, dims, name) for d, dims, name in ports if '_aximm_' in name and name.startswith(('ip2hdm_', 'hdm2ip_'))]
        instance = ''.join(f'logic {dims} dut_{name};\n' for _, dims, name in axi)
        for direction, _, name in ([] if native else axi):
            lhs, rhs = (f'dut_{name}', name) if direction == 'input' else (name, f'dut_{name}')
            instance += f'assign {lhs}[0] = {rhs}[0];\n'
        connections = ', '.join(f'.{name}(dut_{name})' for _, _, name in axi)
        instance += f'mc_top #(.REG_ON_REQFIFO_INPUT_EN(1)) dut ({connections}, .*);\n'
        if csr:
            instance += '''logic [15:0] routed_sat_address;
logic routed_sat_read, routed_sat_write, routed_sat_readdatavalid, routed_sat_waitrequest;
logic [63:0] routed_sat_writedata, routed_sat_readdata;
capcxl_cafu_avmm_router csr_router (
 .clk(ipclk), .rst_n(ipresetn), .cafu2ip_csr0_cfg_if(), .ip2cafu_csr0_cfg_if(7'b0),
 .ip_address({6'h1c, sat_cfg_address}), .ip_read(1'b0), .ip_write(sat_cfg_write),
 .ip_writedata(sat_cfg_writedata), .ip_byteenable(8'hff),
 .ip_waitrequest(), .ip_readdata(), .ip_readdatavalid(),
 .ceu_address(), .ceu_read(), .ceu_write(), .ceu_writedata(), .ceu_byteenable(),
 .ceu_readdata(64'b0), .ceu_readdatavalid(1'b0), .ceu_waitrequest(1'b0),
 .sat_address(routed_sat_address), .sat_read(routed_sat_read),
 .sat_write(routed_sat_write), .sat_writedata(routed_sat_writedata),
 .sat_readdata(routed_sat_readdata), .sat_readdatavalid(routed_sat_readdatavalid),
 .sat_waitrequest(routed_sat_waitrequest));
'''
        connections = ['.clk(ipclk)', '.rst_n(ipresetn)', ".host_id(16'd1)",
                       '.sat_cfg_address(' + ('routed_sat_address' if csr else 'sat_cfg_address') + ')',
                       '.sat_cfg_write(' + ('routed_sat_write' if csr else 'sat_cfg_write') + ')',
                       '.sat_cfg_read(' + ('routed_sat_read' if csr else "1'b0") + ')',
                       '.sat_cfg_writedata(' + ('routed_sat_writedata' if csr else 'sat_cfg_writedata') + ')',
                       '.sat_cfg_readdata(' + ('routed_sat_readdata' if csr else '') + ')',
                       '.sat_cfg_readdatavalid(' + ('routed_sat_readdatavalid' if csr else '') + ')',
                       '.sat_cfg_waitrequest(' + ('routed_sat_waitrequest' if csr else '') + ')',
                       '.violation_irq(sat_violation)']
        for _, _, name in axi:
            suffix = name.split('_aximm_', 1)[1]
            connections += [f'.ip_{suffix}({name}[1])', f'.mc_{suffix}(dut_{name}[1])']
        if native:
            instance = instance.replace('capcxl_cafu_avmm_router csr_router (',
                f"capcxl_cafu_avmm_router #(.NATIVE_MEMORY(1), .MEMORY_BYTES(64'd{capacity_bytes})) csr_router (\n"
                " .memory_ready(mc_sr_status_ipclk[0] == 5'b11110 && mc_sr_status_ipclk[1] == 5'b11110),\n"
                ' .memory_idle(&memory_idle), .memory_pause(memory_pause), .memory_hdm_enable(memory_hdm_enable),\n'
                ' .memory_base(memory_base), .memory_size(memory_size), .memory_cap(memory_cap),')
            instance = instance.replace(".ip_address({6'h1c, sat_cfg_address})",
                ".ip_address(native_cfg_write ? native_cfg_address : {6'h1c, sat_cfg_address})")
            instance = instance.replace('.ip_write(sat_cfg_write)', '.ip_write(sat_cfg_write || native_cfg_write)')
            instance = instance.replace('.ip_writedata(sat_cfg_writedata)',
                '.ip_writedata(native_cfg_write ? native_cfg_writedata : sat_cfg_writedata)')
            instance = instance.replace(".ip_byteenable(8'hff)", ".ip_byteenable(native_cfg_write ? native_cfg_be : 8'hff)")
            for channel in (0,1):
                conns = list(connections)
                if channel == 0:
                    conns = [c.replace('[1]', '[0]') for c in conns]
                    conns = [c if not c.startswith(('.sat_cfg_readdata(', '.sat_cfg_readdatavalid(', '.sat_cfg_waitrequest(', '.violation_irq('))
                             else c.split('(')[0]+'()' for c in conns]
                conns += ['.memory_pause', '.memory_hdm_enable', '.memory_base', '.memory_size', '.memory_cap',
                          f'.memory_idle(memory_idle[{channel}])']
                if read_window_test:
                    conns = [c.replace(f'.mc_rid(dut_hdm2ip_aximm_rid[{channel}])',
                               f'.mc_rid(dut_hdm2ip_aximm_rid[{channel}] ^ (corrupt_read_id ? 8\'h80 : 8\'h00))')
                              .replace(f'.mc_rlast(dut_hdm2ip_aximm_rlast[{channel}])',
                               f'.mc_rlast(dut_hdm2ip_aximm_rlast[{channel}] && !corrupt_read_last)')
                             for c in conns]
                instance += f'capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1), .MEMORY_POLICY(1), .MC_READ_DEPTH({read_depth}), .SAT_LOOKUP_CACHE_ENTRIES({lookup_cache_entries})) sat{channel} (' + ',\n'.join(conns) + ');\n'
                if lookup_cache_entries:
                    instance += f'''// Observe integrated policy completion, not DDR latency.
integer cache_tick{channel}=0, cache_start{channel}=0;
integer cache_hits{channel}=0, cache_misses{channel}=0;
integer cache_hit_cycles{channel}=0, cache_miss_cycles{channel}=0;
bit cache_was_hit{channel}=0;
always @(posedge ipclk) begin
  cache_tick{channel} <= cache_tick{channel}+1;
  if (ipresetn && sat{channel}.sat_req_valid && sat{channel}.sat_req_ready) begin
    cache_start{channel} <= cache_tick{channel};
    cache_was_hit{channel} <= sat{channel}.u_sat.lookup_cache_hit;
  end
  if (ipresetn && sat{channel}.sat_busy && sat{channel}.sat_out_valid) begin
    if (cache_was_hit{channel}) begin
      cache_hits{channel} <= cache_hits{channel}+1;
      cache_hit_cycles{channel} <= cache_hit_cycles{channel}+cache_tick{channel}-cache_start{channel};
    end else begin
      cache_misses{channel} <= cache_misses{channel}+1;
      cache_miss_cycles{channel} <= cache_miss_cycles{channel}+cache_tick{channel}-cache_start{channel};
    end
  end
end
final $display("MC_BACKEND_CACHE: stripe={channel} allowed_hits=%0d allowed_misses=%0d hit_policy_cycles=%0d miss_policy_cycles=%0d",cache_hits{channel},cache_misses{channel},cache_hit_cycles{channel},cache_miss_cycles{channel});
'''
        else:
            instance += 'capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1)) sat (' + ',\n'.join(connections) + ');\n'
    (build / 'mc_backend_dut.svh').write_text(instance)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--simulator', choices=['vcs', 'verilator'], default='verilator')
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--lam-boundary', action='store_true', help='Modeled LAM translation followed by real SAT/CEU/mc_top')
    parser.add_argument('--lam-bad-reattach', action='store_true', help='Negative control for an invented physical tag channel')
    parser.add_argument('--negative-axi-mode', action='store_true')
    parser.add_argument('--sat', action='store_true', help='Include the board SAT interceptor on channel 1')
    parser.add_argument('--csr', action='store_true', help='Program SAT entry 255 through the actual board CSR router (requires --sat)')
    parser.add_argument('--native-memory', action='store_true', help='Both slices with real HDM control, SAT and CEU')
    parser.add_argument('--ceu-ablation', action='store_true', help='Exercise lab-only CEU switch while retaining SAT and HDM')
    parser.add_argument('--extended-policy', action='store_true', help='Both-stripe permission and full-line boundary matrix (requires native memory)')
    parser.add_argument('--sparse-capacity', action='store_true', help='Sparse address-bit and partial-write sweep across selected capacity (requires native memory)')
    parser.add_argument('--capacity-gib',type=int,choices=(4,8,16,32),default=4)
    parser.add_argument('--lookup-cache-entries',type=int,choices=(0,1,2,4,8,16,32,64),default=0)
    parser.add_argument('--read-depth',type=int,choices=(1,2,4,8,16,32),default=1)
    parser.add_argument('--read-window-test',action='store_true',help='Queued Avalon read/denial/pause/reset stress and throughput (requires native memory)')
    parser.add_argument('--rmw-source', type=Path, help='Alternate RMW RTL for regression negative controls')
    parser.add_argument('--response-source', type=Path, help='Alternate response RTL for regression negative controls')
    parser.add_argument('--request-source', type=Path, help='Alternate request RTL for timing candidates')
    parser.add_argument('--geometry-source',type=Path,help='Alternate MC geometry for address-truncation negative controls')
    args = parser.parse_args()
    if args.lam_boundary and not args.native_memory:
        parser.error('--lam-boundary requires --native-memory')
    if args.lam_bad_reattach and not args.lam_boundary:
        parser.error('--lam-bad-reattach requires --lam-boundary')
    if args.native_memory:
        args.csr = args.sat = True
    if (args.read_depth != 1 or args.read_window_test or args.lookup_cache_entries) and not args.native_memory:
        parser.error('Read-window options require --native-memory')
    if args.ceu_ablation and not args.native_memory:
        parser.error('--ceu-ablation requires --native-memory')
    if args.extended_policy and not args.native_memory:
        parser.error('--extended-policy requires --native-memory')
    if args.sparse_capacity and not args.native_memory:
        parser.error('--sparse-capacity requires --native-memory')
    if args.csr and not args.sat:
        parser.error('--csr requires --sat')
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    board = ROOT / 'rtl/capcxl_g5x8x2_top.sv'
    modes = re.findall(r"\.emif_avmm_1_axi_0\s*\(\s*1'b([01])\s*\)", board.read_text())
    if len(modes) != 1:
        raise ValueError('Cannot identify board backend selection')
    mode = '0' if args.negative_axi_mode else modes[0]
    generate_models(build, args.sat, args.csr, args.native_memory,args.read_depth,args.read_window_test,args.lookup_cache_entries,args.capacity_gib*2**30)
    modules = ['ddr_mc_top_common_pkg', 'hdm_axi_if_pkg', 'mc_ecc_pkg', 'mc_top',
               'mc_single_chan_ip2hdm_axi_req_chans', 'mc_single_chan_hdm2ip_axi_resp_chans',
               'mc_single_chan_cdc_reqfifo_ver2', 'mc_single_chan_ram_init_ver2',
               'mc_single_chan_rmw_block_ver2', 'mc_single_chan_ecc_req', 'mc_single_chan_ecc_rsp',
               'mc_single_chan_avmm_fsm', 'mc_single_chan_avmm_rsp', 'mc_single_chan_hdm_axi_fsm',
               'mc_single_chan_devmem_errors', 'mc_devmem_top']
    sources = ['rtl/mc_top/' + name + '.sv' for name in modules]
    if args.geometry_source:
        sources[sources.index('rtl/mc_top/ddr_mc_top_common_pkg.sv')] = str(args.geometry_source.resolve())
    if args.rmw_source:
        sources[sources.index('rtl/mc_top/mc_single_chan_rmw_block_ver2.sv')] = str(args.rmw_source.resolve())
    if args.response_source:
        sources[sources.index('rtl/mc_top/mc_single_chan_hdm2ip_axi_resp_chans.sv')] = str(args.response_source.resolve())
    if args.request_source:
        sources[sources.index('rtl/mc_top/mc_single_chan_ip2hdm_axi_req_chans.sv')] = str(args.request_source.resolve())
    sources += ['rtl/mc_top/emif_ip/emif/altera_emif_arch_fm_191/synth/altera_std_synchronizer_nocut.v',
                str(build / 'fifo_models.sv'), 'rtl/tb/tb_capcxl_mc_backend.sv']
    if args.sat:
        sources = ['rtl/capcxl_pkg.sv', 'rtl/capcxl_access_control.sv', 'rtl/capcxl_sat_interceptor.sv'] + sources
    if args.native_memory:
        sources = ['rtl/capcxl_cheri_check.sv'] + sources
    if args.csr:
        sources = ['rtl/capcxl_cafu_avmm_router.sv'] + sources
    if args.lam_boundary:
        sources += ['rtl/tb/capcxl_lam_boundary_tests.svh']
    binary = compile_top(args.simulator, build, 'tb_capcxl_mc_backend', [s for s in sources if not s.endswith('.svh')],
                         ['+define+IA780I=1', '+define+CAPCXL_TEST_CAPACITY_BITS='+str(30+args.capacity_gib.bit_length()-1), '+define+SIM_MC_RAM_INIT_W_ZERO_PARTIAL_ONLY=1',
                          '+define+CAPCXL_BOARD_BACKEND_MODE=' + mode, '+incdir+' + str(build)] +
                         (['+define+CAPCXL_BACKEND_SAT=1'] if args.sat else []) +
                         (['+define+CAPCXL_BACKEND_CSR=1'] if args.csr else []) +
                         (['+define+CAPCXL_BACKEND_NATIVE=1'] if args.native_memory else []) +
                         (['+define+CAPCXL_BACKEND_READ_WINDOW='+str(args.read_depth)] if args.read_window_test else []) +
                         (['+define+CAPCXL_CEU_ABLATION=1'] if args.ceu_ablation else []) +
                         (['+define+CAPCXL_BACKEND_EXTENDED_POLICY=1'] if args.extended_policy else []) +
                         (['+define+CAPCXL_BACKEND_SPARSE_CAPACITY=1'] if args.sparse_capacity else []) +
                         (['+define+CAPCXL_BACKEND_LAM_BOUNDARY=1', '+incdir+'+str(ROOT/'rtl/tb')] if args.lam_boundary else []) +
                         (['+define+CAPCXL_LAM_BAD_REATTACH=1'] if args.lam_bad_reattach else []))
    code, output, _ = execute([binary], build, build / 'run.log', 60)
    passed = (code == 0 and 'MC_BACKEND_PASS:' in output and 'Fatal:' not in output)
    if args.lam_boundary:
        passed &= 'LAM_BOUNDARY_PASS:' in output
    if args.read_window_test:
        passed &= 'MC_READ_WINDOW_PASS:' in output
    if args.ceu_ablation:
        passed = passed and 'MC_BACKEND_CEU_ABLATION_PASS:' in output
    elif args.native_memory:
        passed = passed and 'MC_BACKEND_PRODUCTION_CEU_LOCK_PASS:' in output
    if args.negative_axi_mode:
        # VCS can return zero for $fatal; the expected assertion is decisive.
        passed = 'MC_BACKEND_TIMEOUT:' in output and 'MC_BACKEND_PASS:' not in output
    if args.sparse_capacity:
        passed &= 'MC_BACKEND_CAPACITY_PASS:' in output
    if args.lam_bad_reattach:
        passed = ('LAM_BOUNDARY_WRONG_PA:' in output and
                  ('Fatal:' in output or '%Error' in output) and
                  'LAM_BOUNDARY_PASS:' not in output and 'MC_BACKEND_PASS:' not in output)
    paths = [ROOT / s for s in sources] + [board, build / 'mc_backend_ports.svh', build / 'mc_backend_init.svh', build / 'mc_backend_dut.svh']
    report = {'passed': passed, 'simulator': args.simulator, 'mode': int(mode),
              'negative_control': args.negative_axi_mode or args.lam_bad_reattach,
              'lam_boundary': args.lam_boundary, 'lam_bad_reattach': args.lam_bad_reattach,
              'host_translation_modeled': args.lam_boundary, 'pointer_key_transport_implemented': False, 'sat_interceptor': args.sat,
              'csr_router': args.csr, 'native_memory': args.native_memory,
              'extended_policy': args.extended_policy,
              'ceu_ablation': args.ceu_ablation,
              'sparse_capacity': args.sparse_capacity, 'capacity_bytes': args.capacity_gib*2**30,
              'lookup_cache_entries':args.lookup_cache_entries,'read_depth':args.read_depth,'read_window_test':args.read_window_test,
              'scope': 'Actual mc_top control/data RTL; functional FIFO/Avalon RAM models; shortened RAM init; no DDR PHY, CDC metastability, or ECC proof',
              'source_sha256': {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths},
              'evidence': [line for line in output.splitlines() if 'MC_BACKEND_' in line or 'MC_READ_WINDOW_' in line or 'LAM_BOUNDARY_' in line]}
    (build / 'backend.json').write_text(json.dumps(report, indent=2) + '\n')
    print(output)
    return int(not passed)


if __name__ == '__main__':
    raise SystemExit(main())
