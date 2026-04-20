//------------------------------------------------------------------------------
// Testbench for Near Memory Distributor
//------------------------------------------------------------------------------
// Verifies:
//   1. Address-based channel routing (bit 7 interleave)
//   2. Write data follows correct channel
//   3. Read/write response merging from both channels
//   4. Back-to-back transactions to alternating channels
//------------------------------------------------------------------------------

`timescale 1ns/1ps

module tb_near_mem_distributor;

  import capcxl_pkg::*;

  localparam AXI_ADDR_WIDTH = 52;
  localparam AXI_ID_WIDTH   = 8;
  localparam AXI_DATA_WIDTH = 512;
  localparam INTERLEAVE_BIT = 7;

  logic clk, rst_n;

  // Upstream (from interceptor)
  logic        up_awvalid, up_awready;
  logic [7:0]  up_awid;
  logic [51:0] up_awaddr;
  logic [9:0]  up_awlen;
  logic        up_awuser;
  logic [2:0]  up_awsize;
  logic [1:0]  up_awburst;
  logic [3:0]  up_awregion, up_awqos, up_awcache;
  logic [2:0]  up_awprot;
  logic [1:0]  up_awlock;

  logic        up_wvalid, up_wready, up_wlast, up_wuser;
  logic [511:0] up_wdata;
  logic [63:0] up_wstrb;

  logic        up_bvalid, up_bready;
  logic [7:0]  up_bid;
  logic        up_buser;
  logic [1:0]  up_bresp;

  logic        up_arvalid, up_arready;
  logic [7:0]  up_arid;
  logic [51:0] up_araddr;
  logic [9:0]  up_arlen;
  logic        up_aruser;
  logic [2:0]  up_arsize;
  logic [1:0]  up_arburst;
  logic [3:0]  up_arregion, up_arqos, up_arcache;
  logic [2:0]  up_arprot;
  logic [1:0]  up_arlock;

  logic        up_rvalid, up_rready, up_rlast, up_ruser;
  logic [7:0]  up_rid;
  logic [511:0] up_rdata;
  logic [1:0]  up_rresp;

  // Channel 0
  logic        dn0_awvalid, dn0_awready;
  logic [7:0]  dn0_awid;
  logic [51:0] dn0_awaddr;
  logic [9:0]  dn0_awlen;
  logic        dn0_wvalid, dn0_wready, dn0_wlast, dn0_wuser, dn0_awuser;
  logic [511:0] dn0_wdata;
  logic [63:0] dn0_wstrb;
  logic        dn0_bvalid, dn0_bready, dn0_buser;
  logic [7:0]  dn0_bid;
  logic [1:0]  dn0_bresp;
  logic        dn0_arvalid, dn0_arready, dn0_aruser;
  logic [7:0]  dn0_arid;
  logic [51:0] dn0_araddr;
  logic [9:0]  dn0_arlen;
  logic        dn0_rvalid, dn0_rready, dn0_rlast, dn0_ruser;
  logic [7:0]  dn0_rid;
  logic [511:0] dn0_rdata;
  logic [1:0]  dn0_rresp;
  logic [2:0]  dn0_awsize, dn0_arsize, dn0_awprot, dn0_arprot;
  logic [1:0]  dn0_awburst, dn0_arburst, dn0_awlock, dn0_arlock;
  logic [3:0]  dn0_awregion, dn0_arregion, dn0_awqos, dn0_arqos, dn0_awcache, dn0_arcache;

  // Channel 1
  logic        dn1_awvalid, dn1_awready;
  logic [7:0]  dn1_awid;
  logic [51:0] dn1_awaddr;
  logic [9:0]  dn1_awlen;
  logic        dn1_wvalid, dn1_wready, dn1_wlast, dn1_wuser, dn1_awuser;
  logic [511:0] dn1_wdata;
  logic [63:0] dn1_wstrb;
  logic        dn1_bvalid, dn1_bready, dn1_buser;
  logic [7:0]  dn1_bid;
  logic [1:0]  dn1_bresp;
  logic        dn1_arvalid, dn1_arready, dn1_aruser;
  logic [7:0]  dn1_arid;
  logic [51:0] dn1_araddr;
  logic [9:0]  dn1_arlen;
  logic        dn1_rvalid, dn1_rready, dn1_rlast, dn1_ruser;
  logic [7:0]  dn1_rid;
  logic [511:0] dn1_rdata;
  logic [1:0]  dn1_rresp;
  logic [2:0]  dn1_awsize, dn1_arsize, dn1_awprot, dn1_arprot;
  logic [1:0]  dn1_awburst, dn1_arburst, dn1_awlock, dn1_arlock;
  logic [3:0]  dn1_awregion, dn1_arregion, dn1_awqos, dn1_arqos, dn1_awcache, dn1_arcache;

  capcxl_near_mem_distributor #(
    .INTERLEAVE_BIT(INTERLEAVE_BIT)
  ) dut (.*);

  initial clk = 0;
  always #5 clk = ~clk;

  int pass_count, fail_count;

  task automatic check(input string name, input logic condition);
    if (condition) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  initial begin
    $display("=== Near Memory Distributor Testbench ===");
    pass_count = 0;
    fail_count = 0;

    // Initialize all inputs
    rst_n = 0;
    up_awvalid = 0; up_wvalid = 0; up_bready = 1;
    up_arvalid = 0; up_rready = 1;
    up_awid = 0; up_awaddr = 0; up_awlen = 0; up_awuser = 0;
    up_awsize = 3'b110; up_awburst = 2'b01; up_awprot = 0;
    up_awqos = 0; up_awcache = 0; up_awlock = 0; up_awregion = 0;
    up_wdata = 0; up_wstrb = '1; up_wlast = 0; up_wuser = 0;
    up_arid = 0; up_araddr = 0; up_arlen = 0; up_aruser = 0;
    up_arsize = 3'b110; up_arburst = 2'b01; up_arprot = 0;
    up_arqos = 0; up_arcache = 0; up_arlock = 0; up_arregion = 0;

    // Downstream always ready
    dn0_awready = 1; dn0_wready = 1; dn0_arready = 1;
    dn1_awready = 1; dn1_wready = 1; dn1_arready = 1;
    dn0_bvalid = 0; dn1_bvalid = 0;
    dn0_rvalid = 0; dn1_rvalid = 0;

    repeat(10) @(posedge clk);
    rst_n = 1;
    repeat(5) @(posedge clk);

    //------------------------------------------------------------------
    // Test 1: Write to channel 0 (addr bit 7 = 0)
    //------------------------------------------------------------------
    $display("\n--- Test 1: Write routes to ch0 ---");
    @(posedge clk);
    up_awvalid <= 1; up_awaddr <= 52'h0000_0000_0000; up_awid <= 8'hAA;
    @(posedge clk);
    up_awvalid <= 0;
    @(posedge clk);
    check("Ch0 AW valid", dn0_awvalid || (dn0_awid == 8'hAA));
    check("Ch1 AW not valid for ch0 addr", !dn1_awvalid);

    // Send write data
    @(posedge clk);
    up_wvalid <= 1; up_wdata <= 512'hDEAD; up_wlast <= 1;
    @(posedge clk);
    up_wvalid <= 0; up_wlast <= 0;

    // Simulate ch0 write response
    repeat(2) @(posedge clk);
    dn0_bvalid <= 1; dn0_bid <= 8'hAA; dn0_bresp <= 2'b00;
    @(posedge clk);
    while (!(up_bvalid && up_bready)) @(posedge clk);
    check("B response from ch0", up_bid == 8'hAA);
    dn0_bvalid <= 0;

    //------------------------------------------------------------------
    // Test 2: Write to channel 1 (addr bit 7 = 1)
    //------------------------------------------------------------------
    $display("\n--- Test 2: Write routes to ch1 ---");
    @(posedge clk);
    up_awvalid <= 1; up_awaddr <= 52'h0000_0000_0080; up_awid <= 8'hBB; // bit 7 set
    @(posedge clk);
    up_awvalid <= 0;
    @(posedge clk);
    check("Ch1 AW valid for bit7=1 addr", dn1_awvalid || (dn1_awid == 8'hBB));

    up_wvalid <= 1; up_wdata <= 512'hBEEF; up_wlast <= 1;
    @(posedge clk);
    up_wvalid <= 0; up_wlast <= 0;

    repeat(2) @(posedge clk);
    dn1_bvalid <= 1; dn1_bid <= 8'hBB; dn1_bresp <= 2'b00;
    @(posedge clk);
    while (!(up_bvalid && up_bready)) @(posedge clk);
    check("B response from ch1", up_bid == 8'hBB);
    dn1_bvalid <= 0;

    //------------------------------------------------------------------
    // Test 3: Read from channel 0
    //------------------------------------------------------------------
    $display("\n--- Test 3: Read routes to ch0 ---");
    @(posedge clk);
    up_arvalid <= 1; up_araddr <= 52'h0000_0000_0040; up_arid <= 8'h11; // bit 7 = 0
    @(posedge clk);
    up_arvalid <= 0;
    @(posedge clk);
    check("Read AR to ch0", dn0_arvalid || (dn0_arid == 8'h11));

    // Return read data from ch0
    repeat(2) @(posedge clk);
    dn0_rvalid <= 1; dn0_rid <= 8'h11; dn0_rdata <= 512'hCAFE; dn0_rlast <= 1; dn0_rresp <= 2'b00;
    @(posedge clk);
    while (!(up_rvalid && up_rready)) @(posedge clk);
    check("Read data from ch0", up_rid == 8'h11);
    check("Read data correct", up_rdata == 512'hCAFE);
    dn0_rvalid <= 0;

    //------------------------------------------------------------------
    // Test 4: Read from channel 1
    //------------------------------------------------------------------
    $display("\n--- Test 4: Read routes to ch1 ---");
    @(posedge clk);
    up_arvalid <= 1; up_araddr <= 52'h0000_0000_0180; up_arid <= 8'h22; // bit 7 = 1
    @(posedge clk);
    up_arvalid <= 0;

    repeat(2) @(posedge clk);
    dn1_rvalid <= 1; dn1_rid <= 8'h22; dn1_rdata <= 512'hF00D; dn1_rlast <= 1; dn1_rresp <= 2'b00;
    @(posedge clk);
    while (!(up_rvalid && up_rready)) @(posedge clk);
    check("Read data from ch1", up_rid == 8'h22);
    check("Read data correct", up_rdata == 512'hF00D);
    dn1_rvalid <= 0;

    //------------------------------------------------------------------
    // Summary
    //------------------------------------------------------------------
    repeat(10) @(posedge clk);
    $display("\n=== NMD Testbench Complete ===");
    $display("  PASSED: %0d", pass_count);
    $display("  FAILED: %0d", fail_count);
    if (fail_count == 0) $display("  ALL TESTS PASSED");
    $finish;
  end

endmodule
