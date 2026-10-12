#!/usr/bin/env python3
from pathlib import Path
import subprocess, json, hashlib, argparse
parser = argparse.ArgumentParser(description='Prove MC FIFO input-stage payload retention across arbitrary stalls.')
parser.add_argument('--build-dir', type=Path, required=True)
args = parser.parse_args()
p = Path(__file__).resolve().parent.parent
b = args.build_dir.resolve()
b.mkdir(parents=True, exist_ok=True)
source = p / 'rtl/mc_top/mc_single_chan_cdc_reqfifo_ver2.sv'
s = source.read_text()
a = s.index('logic [ddr_mc_top_common_pkg::MCTOP_MEMCNTRL_ADDR_WIDTH:0]')
end = 'assign reqfifo_wen_ipclk = write_or_read_active & o_mem_cntrl_ready_post_ram_init_ipclk;'
body = s[a:s.index(end, a) + len(end)]
head = '''module stage_formal import ddr_mc_top_common_pkg::*; (
 input logic ipclk,ipresetn,o_mem_cntrl_ready_post_ram_init_ipclk,
 input logic [MCTOP_MC_HA_DP_ADDR_WIDTH-1:0] i_mc_baseaddr_cl,
 input t_reqfifo_data i_ip2reqfifo_new_req_ipclk);
 parameter REG_ON_REQFIFO_INPUT_EN=1, REQFIFO_DATA_WIDTH=675;
 t_reqfifo_data cdc_reqfifo_din_intf_ipclk, cdc_reqfifo_din_intf_comb;
 logic write_or_read_active,reqfifo_wen_ipclk;
 logic [REQFIFO_DATA_WIDTH-1:0] reqfifo_data_in_ipclk;
'''
tail = '''
 logic initialized=0;
 logic pending=0;
 t_reqfifo_data accepted;
 always @(posedge ipclk) begin
  initialized<=1;
  if(!initialized) assume(!ipresetn);
  if(!ipresetn) pending<=0;
  else begin
   if(o_mem_cntrl_ready_post_ram_init_ipclk) begin
    pending<=i_ip2reqfifo_new_req_ipclk.write || i_ip2reqfifo_new_req_ipclk.read;
    if(i_ip2reqfifo_new_req_ipclk.write || i_ip2reqfifo_new_req_ipclk.read) begin
     accepted<=i_ip2reqfifo_new_req_ipclk;
     accepted.address<=i_ip2reqfifo_new_req_ipclk.address-i_mc_baseaddr_cl;
    end
   end
   assert(write_or_read_active==pending);
   if(pending) assert(cdc_reqfifo_din_intf_ipclk==accepted);
   assert(reqfifo_wen_ipclk==(pending && o_mem_cntrl_ready_post_ram_init_ipclk));
  end
 end
endmodule
'''
results = []
for variant in ['fixed', 'unheld_payload']:
    text = body
    if variant == 'unheld_payload':
        text = text.replace('      if (o_mem_cntrl_ready_post_ram_init_ipclk)\n        cdc_reqfifo_din_intf_ipclk <= cdc_reqfifo_din_intf_comb;', '      cdc_reqfifo_din_intf_ipclk <= cdc_reqfifo_din_intf_comb;')
    assert variant == 'fixed' or text != body
    sv, v = b / (variant + '.sv'), b / (variant + '.v')
    sv.write_text(head + text + tail)
    r = subprocess.run(['sv2v', '--exclude=Assert', str(p / 'rtl/mc_top/ddr_mc_top_common_pkg.sv'), str(sv), '--write=' + str(v)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    assert r.returncode == 0, r.stdout
    setup = f'read_verilog -formal {v}; prep -top stage_formal; async2sync; chformal -lower; opt_clean; '
    if variant == 'fixed':
        proof = 'sat -seq 3 -tempinduct -maxsteps 8 -set-assumes -prove-asserts -verify -timeout 30'
        marker = 'Induction step proven: SUCCESS!'
    else:
        proof = 'sat -seq 6 -set-assumes -prove-asserts -falsify -timeout 30'
        marker = 'SAT proof finished - model found: FAIL!'
    r = subprocess.run(['yosys', '-Q', '-T', '-p', setup + proof], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (b / (variant + '.log')).write_text(r.stdout)
    passed = r.returncode == 0 and marker in r.stdout
    results.append({'variant': variant, 'expectation_met': passed})
    print(variant, passed, flush=True)
report = {'passed': all(x['expectation_met'] for x in results), 'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(), 'scope': 'Actual input-stage RTL extracted from CDC wrapper, arbitrary request payload/address/ready and synchronous reset; FIFO primitive and upstream ready logic excluded', 'assumptions': ['Reset sampled at first clock'], 'experiments': results}
(b / 'equivalence.json').write_text(json.dumps(report, indent=2) + '\n')
raise SystemExit(not report['passed'])
