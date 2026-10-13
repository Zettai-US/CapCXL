`timescale 1ns/1ps
module tb_capcxl_permission_cache;
  import capcxl_pkg::*;
`ifndef SAT_CACHE_ENTRIES
`define SAT_CACHE_ENTRIES 4
`endif
  logic clk=0,rst_n=0;
  always #2 clk=~clk;
  logic valid=0,ready,out_valid,out_ready=0,violation;
  logic [63:0] addr=0,data=0,out_addr,out_data;
  logic [64:0] limit=0;
  logic [15:0] host_id=1,cfg_address=0;
  logic [2:0] kind=1,out_type;
  logic cfg_write=0;
  logic [63:0] cfg_writedata=0;
  integer cycles=0,transactions=0,hits=0,misses=0;
  integer hit_latency=0,miss_latency=0;
  always @(posedge clk) begin
    cycles<=cycles+1;
    if(valid&&ready)begin
      if(dut.lookup_cache_hit)hits<=hits+1;else misses<=misses+1;
    end
  end
  capcxl_access_control #(.PIPELINE_COMPARE(1),.PIPELINE_CFG_READ(1),
    .LOOKUP_CACHE_ENTRIES(`SAT_CACHE_ENTRIES)) dut (
    .clk,.rst_n,.mem_req_valid(valid),.mem_req_addr(addr),.mem_req_end(limit),
    .mem_req_host_id(host_id),.mem_req_type(kind),.mem_req_data(data),.mem_req_ready(ready),
    .mem_out_valid(out_valid),.mem_out_addr(out_addr),.mem_out_type(out_type),
    .mem_out_data(out_data),.mem_out_ready(out_ready),.access_violation(violation),
    .violation_host_id(),.violation_addr(),.cfg_address,.cfg_read(1'b0),.cfg_write,
    .cfg_writedata,.cfg_readdata(),.cfg_readdatavalid(),.cfg_waitrequest(),.violation_irq());

  task automatic write_cfg(input logic [15:0] a,input logic [63:0] d);
    @(negedge clk);cfg_address=a;cfg_writedata=d;cfg_write=1;
    @(negedge clk);cfg_write=0;
    repeat(7)@(negedge clk);
  endtask
  task automatic meta(input bit enabled,input logic [2:0] perms);
    write_cfg(16'h1000,{16'd1,16'd0,perms,enabled,28'b0});
  endtask
  task automatic request(input logic [63:0] a,input logic [64:0] e,
                         input logic [15:0] h,input logic [2:0] r,
                         input bit allowed,input bit cached);
    integer start_cycle,latency;
    @(negedge clk);
    while(!ready)@(negedge clk);
    addr=a;limit=e;host_id=h;kind=r;data=64'hface0000+64'(transactions);valid=1;
    #1;
    if(dut.lookup_cache_hit !== (cached && `SAT_CACHE_ENTRIES>0))
      $fatal(1,"SAT_CACHE_WRONG_HIT transaction=%0d",transactions);
    @(posedge clk);#1;start_cycle=cycles;
    @(negedge clk);valid=0;
    while(!out_valid&&!violation)begin
      @(negedge clk);
      if(cycles-start_cycle>12)$fatal(1,"SAT_CACHE_TIMEOUT");
    end
    latency=cycles-start_cycle+1;
    if(out_valid!==allowed || violation===allowed)
      $fatal(1,"SAT_CACHE_WRONG_DECISION transaction=%0d",transactions);
    if(allowed)begin
      if(out_addr!==a || out_type!==r || out_data!==data)$fatal(1,"SAT_CACHE_STALE_PAYLOAD");
      if(cached && `SAT_CACHE_ENTRIES>0)begin
        hit_latency=latency;
        if(latency!=1)$fatal(1,"SAT_CACHE_HIT_LATENCY %0d",latency);
      end else begin
        miss_latency=latency;
        if(latency!=4)$fatal(1,"SAT_CACHE_MISS_LATENCY %0d",latency);
      end
      repeat(3)begin
        @(negedge clk);
        if(!out_valid||ready||out_data!==data)$fatal(1,"SAT_CACHE_BACKPRESSURE");
      end
      out_ready=1;@(negedge clk);out_ready=0;
    end else @(negedge clk);
    transactions++;
  endtask
  initial begin
    repeat(5)@(negedge clk);rst_n=1;repeat(6)@(negedge clk);
    request(64'h4000,65'h4040,1,1,0,0);
    write_cfg(16'h1008,64'h4000);write_cfg(16'h1010,64'h1000);meta(1,1);
    request(64'h4000,65'h4040,1,1,1,0);
    request(64'h4000,65'h4040,1,1,1,1);
    request(64'h4000,65'h4040,2,1,0,0); // Host is part of the key.
    request(64'h4000,65'h4040,1,2,0,0); // Read never authorizes write.
    request(64'h4000,65'h5001,1,1,0,0); // Full footprint is part of the key.
    request(64'h4000,65'h4041,1,1,1,0);
    request(64'h4000,65'h4040,1,1,1,0);
    request(64'h4000,65'h4040,1,1,1,1);
    request(64'h4100,65'h4140,1,1,1,0); // Direct-map conflict at capacity four.
    request(64'h4000,65'h4040,1,1,1,0);
    meta(0,1);request(64'h4000,65'h4040,1,1,0,0);
    meta(1,3);request(64'h4000,65'h4040,1,2,1,0);
    request(64'h4000,65'h4040,1,2,1,1);
    // Hold an old authorized response across revocation. It may retire with
    // its old decision, but must not refill stale authority after drain.
    @(negedge clk);addr=64'h4080;limit=65'h40c0;kind=1;host_id=1;valid=1;data=64'hbeef;
    @(negedge clk);valid=0;
    while(!out_valid)@(negedge clk);
    meta(0,0);
    if(!out_valid||out_data!==64'hbeef)$fatal(1,"SAT_CACHE_OLD_OWNER_LOST");
    out_ready=1;@(negedge clk);out_ready=0;
    request(64'h4080,65'h40c0,1,1,0,0);
    meta(1,1);request(64'h4000,65'h4040,1,1,1,0);
    @(negedge clk);rst_n=0;repeat(5)@(negedge clk);rst_n=1;repeat(6)@(negedge clk);
    request(64'h4000,65'h4040,1,1,0,0);
    $display("SAT_PERMISSION_CACHE_PASS entries=%0d transactions=%0d hits=%0d misses=%0d hit_cycles=%0d miss_cycles=%0d",
      `SAT_CACHE_ENTRIES,transactions,hits,misses,hit_latency,miss_latency);
    $finish;
  end
  initial begin #200000;$fatal(1,"SAT_CACHE_GLOBAL_TIMEOUT");end
endmodule
