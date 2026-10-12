`timescale 1ns/1ps
// Exercise the actual MC response register against independent show-ahead
// FIFO streams. READY may precede VALID or fall immediately after a FIFO pop.
module tb_capcxl_mc_response;
  import ddr_mc_top_common_pkg::*;
  logic clk=0, rst_n=0;
  always #2 clk=~clk;
  int bw=0, br=0, rw=0, rr=0, bc=0, rc=0;
  int delivered_b=0, delivered_r=0, stalled_b=0, stalled_r=0;
  int replacements_b=0, replacements_r=0, resets=0;
  logic bready=0, rready=0, bpop, rpop, bvalid, rvalid, rlast;
  logic [MCTOP_MC_AXI_WRC_ID_BW-1:0] bid;
  logic [MCTOP_MC_AXI_WRC_USER_BW-1:0] buser;
  logic [MCTOP_MC_AXI_RRC_ID_BW-1:0] rid;
  logic [MCTOP_MC_AXI_RRC_DATA_BW-1:0] rdata;
  logic [MCTOP_MC_AXI_RRC_USER_BW-1:0] ruser;
  logic [1:0] bresp,rresp;
  t_bchan_rspfifo_data bin;
  t_rchan_rspfifo_data rin;
  function automatic t_bchan_rspfifo_data bitem(input int n);
    t_bchan_rspfifo_data v;
    v='0; v.write_resp_valid=1; v.write_id=MCTOP_MC_AXI_WRC_ID_BW'(n);
    v.write_user=MCTOP_MC_AXI_WRC_USER_BW'(n>>3);
    v.write_axi_resp=t_mctop_axi4_resp_encoding'(n%4);
    return v;
  endfunction
  function automatic t_rchan_rspfifo_data ritem(input int n);
    t_rchan_rspfifo_data v;
    v='0; v.read_resp_valid=1; v.read_id=MCTOP_MC_AXI_RRC_ID_BW'(n);
    v.read_poison=1'(n>>2); v.read_axi_resp=t_mctop_axi4_resp_encoding'(n%4);
    for(int w=0;w<16;w++) v.read_data[w*32+:32]=32'(n*65537+w*7919);
    return v;
  endfunction
  assign bin=bitem(br);
  assign rin=ritem(rr);
  mc_single_chan_hdm2ip_axi_resp_chans #(.FIFO_VALID_BY_OCCUPANCY(1'b1)) dut (
    .ipclk(clk), .ipresetn(rst_n),
    .i_bchan_rspfifo_rdempty_ipclk(bw==br), .i_rchan_rspfifo_rdempty_ipclk(rw==rr),
    .i_rspfifo2ip_new_write_resp_ipclk(bin), .i_rspfifo2ip_new_read_resp_ipclk(rin),
    .o_toMC_hdm2ip_axi_bready(bpop), .o_toMC_hdm2ip_axi_rready(rpop),
    .hdm2ip_aximm_bvalid(bvalid), .hdm2ip_aximm_bid(bid),
    .hdm2ip_aximm_buser(buser), .hdm2ip_aximm_bresp(bresp), .ip2hdm_aximm_bready(bready),
    .hdm2ip_aximm_rvalid(rvalid), .hdm2ip_aximm_rlast(rlast), .hdm2ip_aximm_rid(rid),
    .hdm2ip_aximm_rdata(rdata), .hdm2ip_aximm_ruser(ruser),
    .hdm2ip_aximm_rresp(rresp), .ip2hdm_aximm_rready(rready));
  bit b_hold=0, r_hold=0;
  logic [$bits({bid,buser,bresp})-1:0] previous_b;
  logic [$bits({rid,rdata,ruser,rresp,rlast})-1:0] previous_r;
  always @(posedge clk) begin
    if (!rst_n) begin
      br<=0; rr<=0; bc=0; rc=0; b_hold=0; r_hold=0;
    end else begin
      if(b_hold) assert(bvalid && {bid,buser,bresp}===previous_b)
        else $fatal(1,"MC_RESPONSE_STALL: B response changed before acceptance");
      if(r_hold) assert(rvalid && {rid,rdata,ruser,rresp,rlast}===previous_r)
        else $fatal(1,"MC_RESPONSE_STALL: R response changed before acceptance");
      b_hold=bvalid&&!bready; r_hold=rvalid&&!rready;
      previous_b={bid,buser,bresp}; previous_r={rid,rdata,ruser,rresp,rlast};
      if(b_hold) stalled_b++;
      if(r_hold) stalled_r++;
      if(bvalid && bready) begin
        assert(bc<bw && {bid,buser,bresp}===
          {MCTOP_MC_AXI_WRC_ID_BW'(bitem(bc).write_id),bitem(bc).write_user,bitem(bc).write_axi_resp})
          else $fatal(1,"MC_RESPONSE_ORDER: B item %0d",bc);
        bc++; delivered_b++; if(bpop&&br<bw) replacements_b++;
      end
      if(rvalid && rready) begin
        assert(rc<rw && rlast && {rid,rdata,ruser,rresp}===
          {MCTOP_MC_AXI_RRC_ID_BW'(ritem(rc).read_id),ritem(rc).read_data,
           MCTOP_MC_AXI_RRC_USER_BW'(ritem(rc).read_poison),ritem(rc).read_axi_resp})
          else $fatal(1,"MC_RESPONSE_ORDER: R item %0d",rc);
        rc++; delivered_r++; if(rpop&&rr<rw) replacements_r++;
      end
      if(bpop&&br<bw) br<=br+1;
      if(rpop&&rr<rw) rr<=rr+1;
    end
  end
  task automatic tick(input bit add_b,add_r,ready_b,ready_r);
    @(negedge clk);
    if(add_b) bw++;
    if(add_r) rw++;
    bready=ready_b; rready=ready_r;
  endtask
  task automatic reset_streams;
    @(negedge clk); rst_n=0; bw=0; rw=0; bready=0; rready=0;
    repeat(3) @(negedge clk);
    rst_n=1; resets++;
  endtask
  logic [31:0] rng=32'h193af720;
  initial begin
    reset_streams();
    // Empty output accepts a FIFO item with READY high, then holds it when
    // READY falls before the first downstream transfer.
    tick(1,1,1,1);
    repeat(5) tick(0,0,0,0);
    repeat(4) tick(0,0,1,1);
    assert(bc==1&&rc==1) else $fatal(1,"MC_RESPONSE_LOST: directed");
    // Sustained traffic must replace the output every clock.
    repeat(300) tick(1,1,1,1);
    repeat(4) tick(0,0,1,1);
    assert(bc==bw&&rc==rw) else $fatal(1,"MC_RESPONSE_LOST: streaming");
    for(int epoch=0;epoch<8;epoch++) begin
      for(int n=0;n<2000;n++) begin
        rng=rng^(rng<<13); rng=rng^(rng>>17); rng=rng^(rng<<5);
        tick(rng[0]&&bw-br<64,rng[1]&&rw-rr<64,rng[2],rng[3]);
      end
      repeat(80) tick(0,0,1,1);
      assert(bc==bw&&rc==rw) else $fatal(1,"MC_RESPONSE_LOST: random");
      repeat(4) tick(1,1,0,0);
      reset_streams(); // Flush both a stalled output and queued responses.
      repeat(3) tick(0,0,1,1);
      assert(!bvalid&&!rvalid) else $fatal(1,"MC_RESPONSE_RESET: stale response");
    end
    assert(delivered_b>7000&&delivered_r>7000&&stalled_b>1000&&stalled_r>1000&&
           replacements_b>1000&&replacements_r>1000) else $fatal(1,"Missing response coverage");
    $display("MC_RESPONSE_PASS: b=%0d r=%0d b_stalls=%0d r_stalls=%0d b_replace=%0d r_replace=%0d resets=%0d",
      delivered_b,delivered_r,stalled_b,stalled_r,replacements_b,replacements_r,resets);
    $finish;
  end
endmodule
