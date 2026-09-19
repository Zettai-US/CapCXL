`timescale 1ns/1ps

module tb_capcxl_hdm_interceptor;
  import capcxl_pkg::*;

  logic clk, rst_n;
  logic ip_awvalid, ip_awready, ip_awuser;
  logic [7:0] ip_awid;
  logic [51:0] ip_awaddr;
  logic [9:0] ip_awlen;
  logic [3:0] ip_awregion, ip_awqos, ip_awcache;
  logic [2:0] ip_awsize, ip_awprot;
  logic [1:0] ip_awburst, ip_awlock;
  logic ip_wvalid, ip_wlast, ip_wuser, ip_wready;
  logic [511:0] ip_wdata;
  logic [63:0] ip_wstrb;
  logic ip_bvalid, ip_buser, ip_bready;
  logic [7:0] ip_bid;
  logic [1:0] ip_bresp;
  logic ip_arvalid, ip_arready, ip_aruser;
  logic [7:0] ip_arid;
  logic [51:0] ip_araddr;
  logic [9:0] ip_arlen;
  logic [3:0] ip_arregion, ip_arqos, ip_arcache;
  logic [2:0] ip_arsize, ip_arprot;
  logic [1:0] ip_arburst, ip_arlock;
  logic ip_rvalid, ip_rlast, ip_ruser, ip_rready;
  logic [7:0] ip_rid;
  logic [511:0] ip_rdata;
  logic [1:0] ip_rresp;

  logic mc_awvalid, mc_awready, mc_awuser;
  logic [7:0] mc_awid;
  logic [51:0] mc_awaddr;
  logic [9:0] mc_awlen;
  logic [3:0] mc_awregion, mc_awqos, mc_awcache;
  logic [2:0] mc_awsize, mc_awprot;
  logic [1:0] mc_awburst, mc_awlock;
  logic mc_wvalid, mc_wlast, mc_wuser, mc_wready;
  logic [511:0] mc_wdata;
  logic [63:0] mc_wstrb;
  logic mc_bvalid, mc_buser, mc_bready;
  logic [7:0] mc_bid;
  logic [1:0] mc_bresp;
  logic mc_arvalid, mc_arready, mc_aruser;
  logic [7:0] mc_arid;
  logic [51:0] mc_araddr;
  logic [9:0] mc_arlen;
  logic [3:0] mc_arregion, mc_arqos, mc_arcache;
  logic [2:0] mc_arsize, mc_arprot;
  logic [1:0] mc_arburst, mc_arlock;
  logic mc_rvalid, mc_rlast, mc_ruser, mc_rready;
  logic [7:0] mc_rid;
  logic [511:0] mc_rdata;
  logic [1:0] mc_rresp;

  logic ceu_req_valid, ceu_req_is_cxl, ceu_req_ready;
  logic [PHYS_ADDR_WIDTH-1:0] ceu_req_addr, ceu_req_end_addr;
  logic [2:0] ceu_req_access_type;
  logic ceu_rsp_valid, ceu_rsp_fault, ceu_rsp_ready;
  logic [PHYS_ADDR_WIDTH-1:0] ceu_rsp_addr;
  ceu_status_t ceu_rsp_status;
  logic fault_irq;
  int failures;
  int ceu_accepts;

  capcxl_hdm_interceptor dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  always @(posedge clk) begin
    if (rst_n && ceu_req_valid && ceu_req_ready)
      ceu_accepts <= ceu_accepts + 1;
  end

  task automatic check(input string name, input logic cond);
    if (!cond) begin
      $display("[FAIL] %s", name);
      failures++;
    end else begin
      $display("[PASS] %s", name);
    end
  endtask

  task automatic ceu_reply(input logic fault);
    wait (ceu_req_valid && ceu_req_ready);
    @(posedge clk);
    @(negedge clk);
    ceu_rsp_addr = ceu_req_addr;
    ceu_rsp_fault = fault;
    ceu_rsp_status = fault ? CEU_STS_BOUNDS : CEU_STS_OK;
    ceu_rsp_valid = 1'b1;
    @(posedge clk);
    @(negedge clk);
    ceu_rsp_valid = 1'b0;
  endtask

  initial begin
    {ip_awvalid, ip_awuser, ip_wvalid, ip_wlast, ip_wuser, ip_bready,
     ip_arvalid, ip_aruser, ip_rready} = '0;
    {mc_awready, mc_wready, mc_bvalid, mc_buser, mc_arready,
     mc_rvalid, mc_rlast, mc_ruser} = '0;
    {ceu_req_ready, ceu_rsp_valid, ceu_rsp_fault} = '0;
    ip_awid = '0; ip_awaddr = '0; ip_awlen = '0; ip_awregion = '0;
    ip_awsize = '0; ip_awburst = 2'b01; ip_awprot = '0;
    ip_awqos = '0; ip_awcache = '0; ip_awlock = '0;
    ip_wdata = '0; ip_wstrb = '1;
    ip_arid = '0; ip_araddr = '0; ip_arlen = '0; ip_arregion = '0;
    ip_arsize = '0; ip_arburst = 2'b01; ip_arprot = '0;
    ip_arqos = '0; ip_arcache = '0; ip_arlock = '0;
    mc_bid = '0; mc_bresp = '0; mc_rid = '0; mc_rdata = '0;
    mc_rresp = '0; ceu_rsp_addr = '0; ceu_rsp_status = CEU_STS_OK;
    ceu_accepts = 0;
    rst_n = 1'b0;
    repeat (4) @(posedge clk);
    rst_n = 1'b1;
    ceu_req_ready = 1'b1;
    repeat (2) @(posedge clk);

    // Four 64-byte write beats: CEU must see the inclusive burst end.
    @(negedge clk);
    ip_awvalid = 1'b1; ip_awid = 8'h31; ip_awaddr = 52'h1000;
    ip_awlen = 10'd3; ip_awsize = 3'd6;
    ip_wvalid = 1'b1; ip_wlast = 1'b0;
    @(posedge clk);
    @(negedge clk);
    ip_awvalid = 1'b0;
    check("W is held while CEU verifies AW", !ip_wready && !mc_wvalid);
    wait (ceu_req_valid);
    check("write CEU start address", ceu_req_addr == 64'h1000);
    check("write CEU inclusive burst end", ceu_req_end_addr == 64'h10ff);
    ceu_reply(1'b0);
    check("verified AW is forwarded", mc_awvalid);

    mc_awready = 1'b1; mc_wready = 1'b1;
    @(posedge clk);
    @(negedge clk);
    mc_awready = 1'b0;
    check("W remains enabled after AW handshake", ip_wready && mc_wvalid);
    repeat (2) @(posedge clk);
    @(negedge clk);
    ip_wlast = 1'b1;
    @(posedge clk);
    @(negedge clk);
    ip_wvalid = 1'b0; ip_wlast = 1'b0;
    check("W closes after WLAST", !mc_wvalid);
    mc_bvalid = 1'b1; mc_bid = 8'h31; ip_bready = 1'b1;
    @(posedge clk);
    @(negedge clk);
    mc_bvalid = 1'b0; ip_bready = 1'b0;
    check("write FSM accepts next AW after B", ip_awready);

    // A denied write drains W locally and never exposes it to DDR.
    ip_awvalid = 1'b1; ip_awaddr = 52'h2000; ip_awlen = 0;
    ip_awsize = 3'd6; ip_wvalid = 1'b1; ip_wlast = 1'b1;
    @(posedge clk);
    @(negedge clk);
    ip_awvalid = 1'b0;
    ceu_reply(1'b1);
    check("faulted W is discarded, not sent to DDR", ip_wready && !mc_wvalid);
    @(posedge clk);
    @(negedge clk);
    ip_wvalid = 1'b0; ip_wlast = 1'b0;
    check("faulted write returns SLVERR", ip_bvalid && ip_bresp == 2'b10);
    ip_bready = 1'b1;
    @(posedge clk);
    @(negedge clk);
    ip_bready = 1'b0;

    // Two 64-byte read beats use the same full-burst bounds contract.
    ip_arvalid = 1'b1; ip_araddr = 52'h3000; ip_arlen = 1;
    ip_arsize = 3'd6;
    @(posedge clk);
    @(negedge clk);
    ip_arvalid = 1'b0;
    wait (ceu_req_valid);
    check("read CEU inclusive burst end", ceu_req_end_addr == 64'h307f);
    ceu_reply(1'b0);
    check("verified AR is forwarded", mc_arvalid);
    mc_arready = 1'b1;
    @(posedge clk);
    @(negedge clk);
    mc_arready = 1'b0;

    // AW and AR may arrive together.  CEU must accept exactly one write
    // request first, retain its owner through the response, then accept the
    // read once.  Holding either channel in WAIT must not duplicate submits.
    begin
      automatic int accepts_before = ceu_accepts;
      ip_awvalid = 1'b1; ip_awid = 8'h41; ip_awaddr = 52'h4000;
      ip_awlen = 0; ip_awsize = 3'd6;
      ip_wvalid = 1'b1; ip_wlast = 1'b1;
      ip_arvalid = 1'b1; ip_arid = 8'h42; ip_araddr = 52'h5000;
      ip_arlen = 0; ip_arsize = 3'd6;
      @(posedge clk);
      @(negedge clk);
      ip_awvalid = 1'b0;
      ip_arvalid = 1'b0;

      wait (ceu_req_valid);
      check("simultaneous AW/AR gives write priority",
            ceu_req_access_type == 3'b010 && ceu_req_addr == 64'h4000);
      ceu_reply(1'b1);

      wait (ceu_req_valid);
      check("read follows the completed write CEU transaction",
            ceu_req_access_type == 3'b001 && ceu_req_addr == 64'h5000);
      ceu_reply(1'b1);
      check("one CEU submit per simultaneous address",
            ceu_accepts == accepts_before + 2);

      // The faulted W beat is drained locally while the read returns SLVERR.
      @(posedge clk);
      @(negedge clk);
      ip_wvalid = 1'b0; ip_wlast = 1'b0;
      check("simultaneous faulted write returns matching B",
            ip_bvalid && ip_bid == 8'h41 && ip_bresp == 2'b10);
      check("simultaneous faulted read returns matching R",
            ip_rvalid && ip_rid == 8'h42 && ip_rresp == 2'b10 && ip_rlast);
      ip_bready = 1'b1;
      ip_rready = 1'b1;
      @(posedge clk);
      @(negedge clk);
      ip_bready = 1'b0;
      ip_rready = 1'b0;
      repeat (3) @(posedge clk);
      check("no CEU replay after both responses", ceu_accepts == accepts_before + 2);
    end

    // A denied burst still owes the AXI master every requested R beat.
    @(negedge clk);
    ip_arvalid = 1'b1; ip_arid = 8'h51; ip_araddr = 52'h6000;
    ip_arlen = 3; ip_arsize = 3'd6;
    @(posedge clk);
    @(negedge clk);
    ip_arvalid = 1'b0;
    wait (ceu_req_valid);
    check("faulted read keeps full inclusive burst contract",
          ceu_req_end_addr == 64'h60ff);
    ceu_reply(1'b1);
    ip_rready = 1'b1;
    for (int beat = 0; beat < 4; beat++) begin
      check($sformatf("faulted read beat %0d is returned", beat),
            ip_rvalid && ip_rid == 8'h51 && ip_rresp == 2'b10);
      check($sformatf("faulted read beat %0d RLAST", beat),
            ip_rlast == (beat == 3));
      @(posedge clk);
      @(negedge clk);
    end
    ip_rready = 1'b0;
    check("faulted burst retires after ARLEN+1 beats", ip_arready);

    if (failures == 0)
      $display("PASS: capcxl_hdm_interceptor");
    else
      $display("FAIL: capcxl_hdm_interceptor (%0d)", failures);
    $finish;
  end
endmodule
