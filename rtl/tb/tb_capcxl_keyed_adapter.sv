`timescale 1ns/1ps
// Independent AXI slave stimulus; exercise the real line adapter without mc_top.
module tb_capcxl_keyed_adapter;
  import ddr_mc_top_common_pkg::*;
  logic clk=0,rst_n=0;
  always #2 clk=~clk;
  logic req_valid=0,req_ready,req_write=0,rsp_valid,rsp_ready=0,rsp_error,fault;
  logic [63:0] req_address=0;
  logic [511:0] req_data=0,rsp_data;
  `include "keyed_adapter_ports.svh"
  capcxl_keyed_mem_adapter dut(.*);
  int unsigned random_state,seed=1;
  int iterations=512,operations=0,aw_first=0,w_first=0,together=0,reads=0,writes=0;
  int reset_cases=0,errors=0,wraps=0,expected_id=0;
  int stripe_ops[2]='{0,0};
  function automatic int unsigned rnd;
    random_state^=random_state<<13;random_state^=random_state>>17;random_state^=random_state<<5;
    return random_state;
  endfunction
  task automatic clear_slave;
    hdm2ip_aximm_awready=0;hdm2ip_aximm_wready=0;hdm2ip_aximm_arready=0;
    hdm2ip_aximm_bvalid=0;hdm2ip_aximm_bid=0;hdm2ip_aximm_bresp=0;hdm2ip_aximm_buser=0;
    hdm2ip_aximm_rvalid=0;hdm2ip_aximm_rid=0;hdm2ip_aximm_rresp=0;hdm2ip_aximm_ruser=0;
    hdm2ip_aximm_rlast=0;hdm2ip_aximm_rdata=0;
  endtask
  task automatic reset_all;
    @(negedge clk);rst_n=0;req_valid=0;rsp_ready=0;clear_slave();
    repeat(3) @(negedge clk);
    assert(!rsp_valid && ip2hdm_aximm_awvalid==0 && ip2hdm_aximm_wvalid==0 && ip2hdm_aximm_arvalid==0)
      else $fatal(1,"ADAPTER_RESET_ORACLE");
    rst_n=1;expected_id=0;
    @(negedge clk);
    assert(req_ready && !fault) else $fatal(1,"ADAPTER_RESET_ADMISSION");
  endtask
  task automatic issue(input bit wr,input logic [63:0] address,input logic [511:0] data);
    @(negedge clk);req_valid=1;req_write=wr;req_address=address;req_data=data;
    do @(posedge clk);while(!req_ready);
    @(negedge clk);req_valid=0;req_address='1;req_data=~data;req_write=!wr;
  endtask
  task automatic check_reply(input bit error_expected,locked,input logic [511:0] data);
    do @(negedge clk);while(!rsp_valid);
    repeat(1+int'(rnd()%16)) begin
      assert(rsp_valid && rsp_error==error_expected && rsp_data==data && fault==locked && !req_ready)
        else $fatal(1,"ADAPTER_RESPONSE_ORACLE: op=%0d error=%b locked=%b data=%h expected=%h",operations,rsp_error,fault,rsp_data,data);
      @(negedge clk);
    end
    rsp_ready=1;@(negedge clk);rsp_ready=0;
    assert(!rsp_valid && req_ready==!locked) else $fatal(1,"ADAPTER_RETIRE_ORACLE");
    operations++;if(error_expected)errors++;
  endtask
  // Mode 1/2 AXI slave/decode error, 3 poison, 4 wrong ID, 5 missing RLAST.
  task automatic transaction(input bit wr,input logic [63:0] address,input int mode=0);
    bit c,aw_done,w_done,ar_done;
    int aw_delay,w_delay,ar_delay,cyc;
    logic [511:0] data,read_data;
    logic [7:0] id;
    c=address[6];aw_done=0;w_done=0;ar_done=0;cyc=0;
    for(int i=0;i<16;i++) begin data[i*32+:32]=rnd();read_data[i*32+:32]=rnd();end
    aw_delay=int'(rnd()%20);w_delay=int'(rnd()%20);ar_delay=int'(rnd()%20);
    issue(wr,address,data);
    id=8'(expected_id);expected_id=(expected_id+1)%256;
    if(expected_id==0)wraps++;
    // Spurious VALID on the other stripe must never be accepted or mistaken
    // for this operation. Keep it asserted until the correct reply is drained.
    hdm2ip_aximm_bvalid[!c]=1;hdm2ip_aximm_bid[!c]=id;
    hdm2ip_aximm_rvalid[!c]=1;hdm2ip_aximm_rid[!c]=id;
    hdm2ip_aximm_rlast[!c]=1;hdm2ip_aximm_rdata[!c]=~read_data;
    while(wr ? !(aw_done && w_done) : !ar_done) begin
      hdm2ip_aximm_awready[c]=cyc>=aw_delay;hdm2ip_aximm_wready[c]=cyc>=w_delay;
      hdm2ip_aximm_arready[c]=cyc>=ar_delay;
      @(posedge clk);
      assert(ip2hdm_aximm_bready[!c]==0 && ip2hdm_aximm_rready[!c]==0)
        else $fatal(1,"ADAPTER_WRONG_STRIPE_ORACLE");
      if(wr) begin
        assert(ip2hdm_aximm_awvalid[c]==!aw_done && ip2hdm_aximm_wvalid[c]==!w_done &&
          ip2hdm_aximm_awvalid[!c]==0 && ip2hdm_aximm_wvalid[!c]==0 && ip2hdm_aximm_arvalid==0)
          else $fatal(1,"ADAPTER_SPLIT_HANDSHAKE_ORACLE");
        assert(64'(ip2hdm_aximm_awaddr[c])==address && ip2hdm_aximm_awid[c]==id &&
          ip2hdm_aximm_awlen[c]==0 && ip2hdm_aximm_awsize[c]==6 && ip2hdm_aximm_awburst[c]==1 &&
          {ip2hdm_aximm_awregion[c],ip2hdm_aximm_awuser[c],ip2hdm_aximm_awprot[c],ip2hdm_aximm_awqos[c],ip2hdm_aximm_awcache[c],ip2hdm_aximm_awlock[c],ip2hdm_aximm_wuser[c]}==0 &&
          ip2hdm_aximm_wdata[c]==data && (&ip2hdm_aximm_wstrb[c]) && ip2hdm_aximm_wlast[c])
          else $fatal(1,"ADAPTER_WRITE_CAPTURE_ORACLE");
        if(ip2hdm_aximm_awvalid[c] && hdm2ip_aximm_awready[c])aw_done=1;
        if(ip2hdm_aximm_wvalid[c] && hdm2ip_aximm_wready[c])w_done=1;
      end else begin
        assert(ip2hdm_aximm_arvalid[c] && !ip2hdm_aximm_arvalid[!c] && ip2hdm_aximm_awvalid==0 && ip2hdm_aximm_wvalid==0 &&
          64'(ip2hdm_aximm_araddr[c])==address && ip2hdm_aximm_arid[c]==id && ip2hdm_aximm_arlen[c]==0 &&
          {ip2hdm_aximm_arregion[c],ip2hdm_aximm_aruser[c],ip2hdm_aximm_arprot[c],ip2hdm_aximm_arqos[c],ip2hdm_aximm_arcache[c],ip2hdm_aximm_arlock[c]}==0 &&
          ip2hdm_aximm_arsize[c]==6 && ip2hdm_aximm_arburst[c]==1)
          else $fatal(1,"ADAPTER_READ_CAPTURE_ORACLE");
        if(hdm2ip_aximm_arready[c])ar_done=1;
      end
      @(negedge clk);cyc++;
    end
    hdm2ip_aximm_awready=0;hdm2ip_aximm_wready=0;hdm2ip_aximm_arready=0;
    if(wr) begin
      writes++;if(aw_delay<w_delay)aw_first++;else if(w_delay<aw_delay)w_first++;else together++;
    end else reads++;
    stripe_ops[int'(c)]++;
    repeat(int'(rnd()%24)) begin
      @(negedge clk);
      assert(!rsp_valid && ip2hdm_aximm_bready[!c]==0 && ip2hdm_aximm_rready[!c]==0)
        else $fatal(1,"ADAPTER_WRONG_STRIPE_ORACLE");
    end
    if(wr) begin
      hdm2ip_aximm_bvalid[c]=1;hdm2ip_aximm_bid[c]=id+8'(mode==4);
      hdm2ip_aximm_bresp[c]=mode==1 ? 2 : (mode==2 ? 3 : 0);hdm2ip_aximm_buser[c]=(mode==3);
      do @(posedge clk);while(!ip2hdm_aximm_bready[c]);
    end else begin
      hdm2ip_aximm_rvalid[c]=1;hdm2ip_aximm_rid[c]=id+8'(mode==4);hdm2ip_aximm_rlast[c]=(mode!=5);
      hdm2ip_aximm_rresp[c]=mode==1 ? 2 : (mode==2 ? 3 : 0);hdm2ip_aximm_ruser[c]=(mode==3);
      hdm2ip_aximm_rdata[c]=read_data;
      do @(posedge clk);while(!ip2hdm_aximm_rready[c]);
    end
    @(negedge clk);clear_slave();
    check_reply(mode!=0,mode>=4,(!wr && mode==0) ? read_data : 512'b0);
  endtask
  initial begin
    if($value$plusargs("SEED=%d",seed))begin end
    if($value$plusargs("ITERATIONS=%d",iterations))begin end
    assert(seed!=0 && iterations>=512) else $fatal(1,"ADAPTER_INVALID_ARGUMENTS");
    random_state=seed;reset_all();
    for(int i=0;i<iterations;i++) begin
      logic [63:0] address;
      address={12'b0,20'(rnd()),26'(rnd()),6'b0};
      case(i%16)
        0:address=0;
        1:address=64;
        2:address=64'h000f_ffff_ffff_ffc0;
        3:address=64'h000f_ffff_ffff_ff80;
        4:address=64'h4100000000+64'h53fac7200;
        5:address=64'h4100000000+64'h7ffffffc0;
      endcase
      transaction(bit'(rnd()),address);
    end
    for(int c=0;c<2;c++)begin
      // Recoverable slave errors/poison must not corrupt the next good request.
      for(int mode=1;mode<=3;mode++)for(int wr=0;wr<2;wr++)begin
        transaction(bit'(wr),64'h4100000000+64'(c*64),mode);
        transaction(bit'(wr),64'h4100000000+64'(c*64));
      end
      for(int mode=4;mode<=5;mode++)for(int wr=0;wr<2;wr++)if(!(mode==5 && wr==1))begin
        transaction(bit'(wr),64'h4100000000+64'(c*64),mode);
        repeat(4)begin @(negedge clk);assert(!req_ready && fault)else $fatal(1,"ADAPTER_FAULT_REOPEN");end
        reset_all();transaction(0,64'(c*64));
      end
    end
    for(int i=0;i<3;i++)begin
      issue(0,i==0 ? 64'h10000000000000 : (i==1 ? 64'h41 : 64'hffff_ffff_ffff_ffff),0);
      assert(ip2hdm_aximm_arvalid==0 && ip2hdm_aximm_awvalid==0 && ip2hdm_aximm_wvalid==0)
        else $fatal(1,"ADAPTER_INVALID_ADDRESS_REACHED_AXI");
      check_reply(1,0,0);expected_id=(expected_id+1)%256;
    end
    // Whole-domain reset at each externally distinct point, including split
    // writes. The slave is reset too; this does NOT prove isolated DUT reset.
    for(int stage=0;stage<7;stage++)begin
      reset_all();issue(stage!=3 && stage!=4,64'h4100000040,'1);
      case(stage)
        1:begin hdm2ip_aximm_awready[1]=1;@(negedge clk);hdm2ip_aximm_awready=0;end
        2:begin hdm2ip_aximm_wready[1]=1;@(negedge clk);hdm2ip_aximm_wready=0;end
        4:begin hdm2ip_aximm_arready[1]=1;@(negedge clk);hdm2ip_aximm_arready=0;end
        5,6:begin
          hdm2ip_aximm_awready[1]=1;hdm2ip_aximm_wready[1]=1;
          @(negedge clk);hdm2ip_aximm_awready=0;hdm2ip_aximm_wready=0;
          if(stage==6)begin hdm2ip_aximm_bvalid[1]=1;@(negedge clk);end
        end
      endcase
      reset_all();transaction(0,64'h4100000000);reset_cases++;
    end
    assert(aw_first>10 && w_first>10 && together>0 && reads>100 && writes>100 &&
      stripe_ops[0]>100 && stripe_ops[1]>100 && wraps>=2 && reset_cases==7 && errors==21)
      else $fatal(1,"ADAPTER_COVERAGE: aw=%0d w=%0d same=%0d read=%0d write=%0d wraps=%0d errors=%0d",aw_first,w_first,together,reads,writes,wraps,errors);
    $display("KEYED_ADAPTER_PASS: seed=%0d operations=%0d aw_first=%0d w_first=%0d together=%0d reads=%0d writes=%0d stripe0=%0d stripe1=%0d id_wraps=%0d reset_cases=%0d errors=%0d",seed,operations,aw_first,w_first,together,reads,writes,stripe_ops[0],stripe_ops[1],wraps,reset_cases,errors);
    $finish;
  end
  initial begin #100000000;$fatal(1,"ADAPTER_GLOBAL_TIMEOUT");end
endmodule
