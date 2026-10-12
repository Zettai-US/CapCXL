`timescale 1ns/1ps

// Core-only HDM benchmark. MODE 0: SRAM baseline, 1: SAT + SRAM,
// 2: the board's exact 52-bit HDM + CEU + SRAM connection.
// No R-Tile, PCIe/CXL transport, DDR model, or synthetic capability bits.
interface capcxl_bench_axi;
  typedef struct packed {
    logic [7:0] id;
    logic [51:0] addr;
    logic [9:0] len;
    logic [3:0] region;
    logic user;
    logic [2:0] size;
    logic [1:0] burst;
    logic [2:0] prot;
    logic [3:0] qos, cache;
    logic [1:0] lock;
  } addr_t;
  typedef struct packed {
    logic [511:0] data;
    logic [63:0] strb;
    logic last, user;
  } write_t;
  typedef struct packed {
    logic [7:0] id;
    logic user;
    logic [1:0] resp;
  } response_t;
  typedef struct packed {
    logic [511:0] data;
    logic [7:0] id;
    logic last, user;
    logic [1:0] resp;
  } read_t;
  addr_t aw, ar;
  write_t w;
  response_t b;
  read_t r;
  logic awvalid, awready, wvalid, wready, bvalid, bready;
  logic arvalid, arready, rvalid, rready;
endinterface

`define CORE_BENCH_INTERCEPT_PORTS \
  .clk(clk), .rst_n(rst_n), \
  .ip_awvalid(ip.awvalid), .ip_awready(ip.awready), \
  .ip_awid(ip.aw.id), .ip_awaddr(ip.aw.addr), .ip_awlen(ip.aw.len), \
  .ip_awregion(ip.aw.region), .ip_awuser(ip.aw.user), .ip_awsize(ip.aw.size), \
  .ip_awburst(ip.aw.burst), .ip_awprot(ip.aw.prot), .ip_awqos(ip.aw.qos), \
  .ip_awcache(ip.aw.cache), .ip_awlock(ip.aw.lock), \
  .ip_wvalid(ip.wvalid), .ip_wready(ip.wready), .ip_wdata(ip.w.data), \
  .ip_wstrb(ip.w.strb), .ip_wlast(ip.w.last), .ip_wuser(ip.w.user), \
  .ip_bvalid(ip.bvalid), .ip_bready(ip.bready), .ip_bid(ip.b.id), \
  .ip_buser(ip.b.user), .ip_bresp(ip.b.resp), \
  .ip_arvalid(ip.arvalid), .ip_arready(ip.arready), \
  .ip_arid(ip.ar.id), .ip_araddr(ip.ar.addr), .ip_arlen(ip.ar.len), \
  .ip_arregion(ip.ar.region), .ip_aruser(ip.ar.user), .ip_arsize(ip.ar.size), \
  .ip_arburst(ip.ar.burst), .ip_arprot(ip.ar.prot), .ip_arqos(ip.ar.qos), \
  .ip_arcache(ip.ar.cache), .ip_arlock(ip.ar.lock), \
  .ip_rvalid(ip.rvalid), .ip_rready(ip.rready), .ip_rdata(ip.r.data), \
  .ip_rid(ip.r.id), .ip_rlast(ip.r.last), .ip_ruser(ip.r.user), .ip_rresp(ip.r.resp), \
  .mc_awvalid(mc.awvalid), .mc_awready(mc.awready), \
  .mc_awid(mc.aw.id), .mc_awaddr(mc.aw.addr), .mc_awlen(mc.aw.len), \
  .mc_awregion(mc.aw.region), .mc_awuser(mc.aw.user), .mc_awsize(mc.aw.size), \
  .mc_awburst(mc.aw.burst), .mc_awprot(mc.aw.prot), .mc_awqos(mc.aw.qos), \
  .mc_awcache(mc.aw.cache), .mc_awlock(mc.aw.lock), \
  .mc_wvalid(mc.wvalid), .mc_wready(mc.wready), .mc_wdata(mc.w.data), \
  .mc_wstrb(mc.w.strb), .mc_wlast(mc.w.last), .mc_wuser(mc.w.user), \
  .mc_bvalid(mc.bvalid), .mc_bready(mc.bready), .mc_bid(mc.b.id), \
  .mc_buser(mc.b.user), .mc_bresp(mc.b.resp), \
  .mc_arvalid(mc.arvalid), .mc_arready(mc.arready), \
  .mc_arid(mc.ar.id), .mc_araddr(mc.ar.addr), .mc_arlen(mc.ar.len), \
  .mc_arregion(mc.ar.region), .mc_aruser(mc.ar.user), .mc_arsize(mc.ar.size), \
  .mc_arburst(mc.ar.burst), .mc_arprot(mc.ar.prot), .mc_arqos(mc.ar.qos), \
  .mc_arcache(mc.ar.cache), .mc_arlock(mc.ar.lock), \
  .mc_rvalid(mc.rvalid), .mc_rready(mc.rready), .mc_rdata(mc.r.data), \
  .mc_rid(mc.r.id), .mc_rlast(mc.r.last), .mc_ruser(mc.r.user), .mc_rresp(mc.r.resp)

module tb_capcxl_core_bench;
  import capcxl_pkg::*;
`ifndef BENCH_MODE
  `define BENCH_MODE 0
`endif
  localparam int MODE = `BENCH_MODE;
`ifdef BENCH_MC_FRONTEND
  localparam bit MC_FRONTEND = 1;
`else
  localparam bit MC_FRONTEND = 0;
`endif
  localparam logic [51:0] BASE = 52'h10000000;
  localparam int MEMORY_BYTES = 4096 * 64;
  localparam logic [15:0] OWNER = 16'h0042;
  localparam logic [5:0] PROBE_TOKEN = 6'h02;
  bit clk = 0;
  bit rst_n = 0;
  real clock_ns = 4.0;
  int count = 256, beats = 1;
  int backend_delay = 0;
  bit stall, random_addr, block_backend, corrupt_read;
  string path_name;
  longint unsigned cycle = 0, request_cycle = 0;
  bit in_request = 0;
  bit bench_ready = 0;
  bit hold_responses = 0;
  longint unsigned backend_aw = 0, backend_ar = 0;
  longint unsigned backend_w_bytes = 0, backend_r_bytes = 0;
  longint unsigned verified_r_bytes = 0, check_requests = 0;
  longint unsigned r_stall_cycles = 0, b_stall_cycles = 0;
  real latencies[$];
  real accept_waits[$];
  capcxl_bench_axi ip();
  capcxl_bench_axi mc();
  capcxl_bench_axi mem();

  logic [15:0] cfg_address = 0, host_id = OWNER;
  logic cfg_write = 0;
  logic [63:0] cfg_writedata = 0;
  logic [63:0] cfg_readdata;
  logic cfg_readdatavalid, cfg_waitrequest;
  logic fault_irq;
  logic ceu_req_valid, ceu_req_ready, ceu_req_is_cxl;
  logic [63:0] ceu_req_addr, ceu_rsp_addr;
  logic [2:0] ceu_req_access_type;
  logic ceu_rsp_valid, ceu_rsp_ready, ceu_rsp_fault;
  ceu_status_t ceu_rsp_status;

  generate
    if (MODE == 0) begin : baseline
      assign mc.aw = ip.aw;
      assign mc.awvalid = ip.awvalid;
      assign ip.awready = mc.awready;
      assign mc.w = ip.w;
      assign mc.wvalid = ip.wvalid;
      assign ip.wready = mc.wready;
      assign ip.b = mc.b;
      assign ip.bvalid = mc.bvalid;
      assign mc.bready = ip.bready;
      assign mc.ar = ip.ar;
      assign mc.arvalid = ip.arvalid;
      assign ip.arready = mc.arready;
      assign ip.r = mc.r;
      assign ip.rvalid = mc.rvalid;
      assign mc.rready = ip.rready;
    end else if (MODE == 1) begin : sat_path
      capcxl_sat_interceptor #(.MC_SINGLE_BEAT(MC_FRONTEND)) dut (
        `CORE_BENCH_INTERCEPT_PORTS,
        .host_id(host_id), .sat_cfg_address(cfg_address), .sat_cfg_read(1'b0),
        .sat_cfg_write(cfg_write), .sat_cfg_writedata(cfg_writedata),
        .sat_cfg_readdata(cfg_readdata), .sat_cfg_readdatavalid(cfg_readdatavalid),
        .sat_cfg_waitrequest(cfg_waitrequest), .violation_irq(fault_irq)
      );
      always @(posedge clk)
        if (rst_n && dut.sat_req_valid && dut.sat_req_ready)
          check_requests <= check_requests + 1;
    end else begin : ceu_path
      capcxl_hdm_interceptor dut (
        `CORE_BENCH_INTERCEPT_PORTS,
        .ceu_req_valid(ceu_req_valid), .ceu_req_ready(ceu_req_ready),
        .ceu_req_addr(ceu_req_addr), .ceu_req_is_cxl(ceu_req_is_cxl),
        .ceu_req_access_type(ceu_req_access_type), .ceu_rsp_valid(ceu_rsp_valid),
        .ceu_rsp_ready(ceu_rsp_ready), .ceu_rsp_addr(ceu_rsp_addr),
        .ceu_rsp_fault(ceu_rsp_fault), .ceu_rsp_status(ceu_rsp_status), .fault_irq(fault_irq)
      );
      capability_extension_unit ceu (
        .clk(clk), .rst_n(rst_n), .req_valid(ceu_req_valid), .req_ready(ceu_req_ready),
        .req_addr(ceu_req_addr), .req_is_cxl(ceu_req_is_cxl),
        .req_access_type(ceu_req_access_type), .rsp_valid(ceu_rsp_valid),
        .rsp_ready(ceu_rsp_ready), .rsp_addr(ceu_rsp_addr), .rsp_fault(ceu_rsp_fault),
        .rsp_status(ceu_rsp_status), .shadow_regs(), .avmm_address(cfg_address),
        .avmm_read(1'b0), .avmm_write(cfg_write), .avmm_writedata(cfg_writedata),
        .avmm_byteenable(8'hff), .avmm_readdata(cfg_readdata),
        .avmm_readdatavalid(cfg_readdatavalid), .avmm_waitrequest(cfg_waitrequest),
        .spdm_derived_key(6'b0), .spdm_key_valid(1'b0), .fault_irq()
      );
      always @(posedge clk)
        if (rst_n && ceu_req_valid && ceu_req_ready) begin
          check_requests <= check_requests + 1;
          if (ceu_req_addr[63:52] !== 12'b0 || !ceu_req_is_cxl)
            $fatal(1, "BENCH_CONTRACT: altered board address contract");
          if (!ceu.key_valid || !ceu.shadow_regs[PROBE_TOKEN].valid)
            $fatal(1, "BENCH_CONTRACT: CEU was not provisioned before the probe");
        end
    end
  endgenerate

  // The negative control closes the receiving boundary for the entire run.
  assign mem.aw = mc.aw;
  assign mem.awvalid = mc.awvalid && !block_backend;
  assign mc.awready = mem.awready && !block_backend;
  assign mem.w = mc.w;
  assign mem.wvalid = mc.wvalid && !block_backend;
  assign mc.wready = mem.wready && !block_backend;
  assign mc.b = mem.b;
  assign mc.bvalid = mem.bvalid;
  assign mem.bready = mc.bready;
  assign mem.ar = mc.ar;
  assign mem.arvalid = mc.arvalid && !block_backend;
  assign mc.arready = mem.arready && !block_backend;
  assign mc.r.id = mem.r.id;
  assign mc.r.last = mem.r.last;
  assign mc.r.user = mem.r.user;
  assign mc.r.resp = mem.r.resp;
  assign mc.r.data = mem.r.data ^ (corrupt_read ? 512'b1 : 512'b0);
  assign mc.rvalid = mem.rvalid;
  assign mem.rready = mc.rready;

`ifdef BENCH_MC_FRONTEND
  // Exercise the actual board request frontend. The response/storage model
  // below replaces the CDC/ECC/DDR backend; it is not a DDR timing model.
  ddr_mc_top_common_pkg::t_reqfifo_data mc_request;
  logic [511:0] frontend_memory [4096];
  int response_countdown = 0;
  bit pending_read = 0, pending_write = 0;
  mc_single_chan_ip2hdm_axi_req_chans frontend (
    .ipclk(clk), .ipresetn(rst_n),
    .i_mem_cntrl_ready_post_ram_init_ipclk(rst_n),
    .i_cdc_reqfifo_full_ipclk(1'b0), .i_cdc_reqfifo_empty_ipclk(1'b1),
    .i_cdc_reqfifo_fill_level_ipclk(6'b0), .o_ip2reqfifo_new_req_ipclk(mc_request),
    .ip2hdm_aximm_awvalid(mem.awvalid), .hdm2ip_aximm_awready(mem.awready),
    .ip2hdm_aximm_awid(mem.aw.id), .ip2hdm_aximm_awaddr(mem.aw.addr),
    .ip2hdm_aximm_awlen(mem.aw.len), .ip2hdm_aximm_awregion(mem.aw.region),
    .ip2hdm_aximm_awuser(mem.aw.user), .ip2hdm_aximm_awsize(mem.aw.size),
    .ip2hdm_aximm_awburst(mem.aw.burst), .ip2hdm_aximm_awprot(mem.aw.prot),
    .ip2hdm_aximm_awqos(mem.aw.qos), .ip2hdm_aximm_awcache(mem.aw.cache),
    .ip2hdm_aximm_awlock(mem.aw.lock),
    .ip2hdm_aximm_wvalid(mem.wvalid), .hdm2ip_aximm_wready(mem.wready),
    .ip2hdm_aximm_wdata(mem.w.data), .ip2hdm_aximm_wstrb(mem.w.strb),
    .ip2hdm_aximm_wlast(mem.w.last), .ip2hdm_aximm_wuser(mem.w.user),
    .ip2hdm_aximm_arvalid(mem.arvalid), .hdm2ip_aximm_arready(mem.arready),
    .ip2hdm_aximm_arid(mem.ar.id), .ip2hdm_aximm_araddr(mem.ar.addr),
    .ip2hdm_aximm_arlen(mem.ar.len), .ip2hdm_aximm_arregion(mem.ar.region),
    .ip2hdm_aximm_aruser(mem.ar.user), .ip2hdm_aximm_arsize(mem.ar.size),
    .ip2hdm_aximm_arburst(mem.ar.burst), .ip2hdm_aximm_arprot(mem.ar.prot),
    .ip2hdm_aximm_arqos(mem.ar.qos), .ip2hdm_aximm_arcache(mem.ar.cache),
    .ip2hdm_aximm_arlock(mem.ar.lock)
  );
  always @(posedge clk) begin
    if (!rst_n) begin
      mem.bvalid <= 0;
      mem.rvalid <= 0;
      mem.b <= '0;
      mem.r <= '0;
      pending_read <= 0;
      pending_write <= 0;
      response_countdown <= 0;
    end else begin
      if (mem.bready) mem.bvalid <= 0;
      if (mem.rready) mem.rvalid <= 0;
      if (pending_read || pending_write) begin
        if (response_countdown == 1) begin
          mem.rvalid <= pending_read;
          mem.bvalid <= pending_write;
          pending_read <= 0;
          pending_write <= 0;
        end else response_countdown <= response_countdown - 1;
      end
      if ((mc_request.read || mc_request.write) &&
          (pending_read || pending_write || mem.rvalid || mem.bvalid))
        $fatal(1, "BENCH_PROTOCOL: board backend has more than one outstanding request");
      if (mc_request.write) begin
        if (!mem.wvalid || !mem.awvalid || !mem.w.last || mem.aw.len != 0 ||
            mc_request.writedata !== mem.w.data || mc_request.byteenable !== mem.w.strb ||
            mc_request.wr_id !== {1'b1, mem.aw.id} || mem.arvalid)
          $fatal(1, "BENCH_PROTOCOL: mc_top write address/data contract violated");
        for (int lane = 0; lane < 64; lane++)
          if (mc_request.byteenable[lane])
            frontend_memory[mc_request.address[11:0]][lane*8 +: 8] <= mc_request.writedata[lane*8 +: 8];
        mem.bvalid <= backend_delay == 0;
        pending_write <= backend_delay != 0;
        response_countdown <= backend_delay;
        mem.b.id <= mc_request.wr_id[7:0];
        mem.b.resp <= 0;
      end
      if (mc_request.read) begin
        if (!mem.arvalid || mem.ar.len != 0 || mc_request.rd_id !== {1'b0, mem.ar.id})
          $fatal(1, "BENCH_PROTOCOL: mc_top read request contract violated");
        mem.rvalid <= backend_delay == 0;
        pending_read <= backend_delay != 0;
        response_countdown <= backend_delay;
        mem.r.id <= mc_request.rd_id[7:0];
        mem.r.data <= frontend_memory[mc_request.address[11:0]];
        mem.r.resp <= 0;
        mem.r.last <= 1;
      end
    end
  end
`else
  capcxl_axi_sram memory (
    .clk(clk), .rst_n(rst_n),
    .awvalid(mem.awvalid), .awready(mem.awready), .awid(mem.aw.id),
    .awaddr(mem.aw.addr), .awlen(mem.aw.len), .awregion(mem.aw.region),
    .awuser(mem.aw.user), .awsize(mem.aw.size), .awburst(mem.aw.burst),
    .awprot(mem.aw.prot), .awqos(mem.aw.qos), .awcache(mem.aw.cache), .awlock(mem.aw.lock),
    .wvalid(mem.wvalid), .wready(mem.wready), .wdata(mem.w.data),
    .wstrb(mem.w.strb), .wlast(mem.w.last), .wuser(mem.w.user),
    .bvalid(mem.bvalid), .bready(mem.bready), .bid(mem.b.id), .buser(mem.b.user), .bresp(mem.b.resp),
    .arvalid(mem.arvalid), .arready(mem.arready), .arid(mem.ar.id),
    .araddr(mem.ar.addr), .arlen(mem.ar.len), .arregion(mem.ar.region),
    .aruser(mem.ar.user), .arsize(mem.ar.size), .arburst(mem.ar.burst),
    .arprot(mem.ar.prot), .arqos(mem.ar.qos), .arcache(mem.ar.cache), .arlock(mem.ar.lock),
    .rvalid(mem.rvalid), .rready(mem.rready), .rdata(mem.r.data),
    .rid(mem.r.id), .rlast(mem.r.last), .ruser(mem.r.user), .rresp(mem.r.resp)
  );
`endif

  initial begin
    void'($value$plusargs("CLOCK_NS=%f", clock_ns));
    if (clock_ns < 0.01) $fatal(1, "Invalid CLOCK_NS");
    forever #(clock_ns / 2.0) clk = ~clk;
  end

  // Receiver backpressure is applied with normal AXI READY semantics.
  always @(negedge clk) begin
    ip.rready = rst_n && !hold_responses && (!stall || cycle % 7 >= 3);
    ip.bready = rst_n && !hold_responses && (!stall || cycle % 7 >= 3);
  end

  bit held_r = 0, held_b = 0;
  logic [51:0] write_cursor;
  int write_remaining = 0;
  logic [$bits(ip.r)-1:0] previous_r;
  logic [$bits(ip.b)-1:0] previous_b;
  always @(posedge clk) begin
    cycle <= cycle + 1;
    if (rst_n) begin
      if (in_request && cycle - request_cycle > 2048)
        $fatal(1, "BENCH_TIMEOUT: no transaction completion; block_backend=%0d", block_backend);
      if (held_r && (!ip.rvalid || ip.r !== previous_r))
        $fatal(1, "BENCH_PROTOCOL: read response changed under backpressure");
      if (held_b && (!ip.bvalid || ip.b !== previous_b))
        $fatal(1, "BENCH_PROTOCOL: write response changed under backpressure");
      held_r <= ip.rvalid && !ip.rready;
      held_b <= ip.bvalid && !ip.bready;
      previous_r <= ip.r;
      previous_b <= ip.b;
      if (ip.rvalid && !ip.rready) r_stall_cycles <= r_stall_cycles + 1;
      if (ip.bvalid && !ip.bready) b_stall_cycles <= b_stall_cycles + 1;
      if (mem.awvalid && mem.awready) begin
        backend_aw <= backend_aw + 1;
        write_cursor <= mem.aw.addr;
        write_remaining <= int'(mem.aw.len) + 1;
      end
      if (mem.arvalid && mem.arready) backend_ar <= backend_ar + 1;
      if (mem.wvalid && mem.wready) begin
        if (MC_FRONTEND ? (!mem.awvalid || !mem.awready || mem.aw.len != 0 ||
                          mem.w.data !== pattern(mem.aw.addr) || !mem.w.last) :
            (write_remaining <= 0 || mem.w.data !== pattern(write_cursor) ||
             mem.w.strb !== 64'hffffffffffffffff || mem.w.last !== (write_remaining == 1)))
          $fatal(1, "BENCH_DATA: incorrect payload at SRAM write boundary");
        backend_w_bytes <= backend_w_bytes + 64;
        write_cursor <= write_cursor + 52'd64;
        write_remaining <= write_remaining - 1;
      end
      if (mem.rvalid && mem.rready) backend_r_bytes <= backend_r_bytes + 64;
    end
  end

  function automatic logic [511:0] pattern(input logic [51:0] addr);
    for (int lane = 0; lane < 16; lane++)
      pattern[lane*32 +: 32] = 32'hcafe1234 ^ addr[31:0] ^ (32'(lane) * 32'h01020304);
  endfunction

  function automatic logic [51:0] address_for(input int transaction);
    int slot;
    slot = transaction % (4096 / beats);
    if (random_addr) slot = (slot * 109 + 17) % (4096 / beats);
    return BASE + 52'(slot * beats * 64);
  endfunction

  task automatic cfg_write64(input logic [15:0] addr, input logic [63:0] data);
    @(negedge clk);
    cfg_address = addr;
    cfg_writedata = data;
    cfg_write = 1;
    @(negedge clk);
    cfg_write = 0;
    repeat (3) @(negedge clk);
  endtask

  task automatic write_transaction(input int transaction, output real latency, output real admission);
    real presented, accepted, completed;
    bit data_done;
    logic [51:0] addr;
    addr = address_for(transaction);
    data_done = 0;
    @(negedge clk);
    in_request = 1;
    request_cycle = cycle;
    presented = $realtime;
    ip.aw = '0;
    ip.aw.addr = addr;
    ip.aw.id = 8'(transaction);
    ip.aw.len = 10'(beats - 1);
    ip.aw.size = 6;
    ip.aw.burst = 1;
    ip.awvalid = 1;
    fork
      begin
        do @(posedge clk); while (!ip.awready);
        accepted = $realtime;
        @(negedge clk);
        ip.awvalid = 0;
      end
      begin
        for (int beat = 0; beat < beats; beat++) begin
          ip.wvalid = 1;
          ip.w.data = pattern(addr + 52'(beat * 64));
          ip.w.strb = '1;
          ip.w.last = (beat == beats - 1);
          ip.w.user = 0;
          do @(posedge clk); while (!ip.wready);
          @(negedge clk);
        end
        ip.wvalid = 0;
        data_done = 1;
      end
      begin
        do @(posedge clk); while (!(ip.bvalid && ip.bready));
        if (ip.b.resp !== 0 || ip.b.id !== 8'(transaction) || !data_done)
          $fatal(1, "BENCH_WRITE: bad/early completion id=%0d resp=%0d", ip.b.id, ip.b.resp);
        completed = $realtime;
        @(negedge clk);
      end
    join
    in_request = 0;
    latency = completed - accepted;
    admission = accepted - presented;
  endtask

  task automatic read_transaction(input int transaction, input bit deny,
                                  output real latency, output real admission);
    real presented, accepted, completed;
    logic [51:0] addr;
    addr = address_for(transaction);
    @(negedge clk);
    in_request = 1;
    request_cycle = cycle;
    presented = $realtime;
    ip.ar = '0;
    ip.ar.addr = addr;
    ip.ar.id = 8'(transaction);
    ip.ar.len = deny ? 10'b0 : 10'(beats - 1);
    ip.ar.size = 6;
    ip.ar.burst = 1;
    ip.arvalid = 1;
    fork
      begin
        do @(posedge clk); while (!ip.arready);
        accepted = $realtime;
        @(negedge clk);
        ip.arvalid = 0;
      end
      begin
        for (int beat = 0; beat < (deny ? 1 : beats); beat++) begin
          do @(posedge clk); while (!(ip.rvalid && ip.rready));
          if (MODE == 2 && ip.r.resp !== 0) begin
            if (ip.r.resp !== 2'b10 || check_requests == 0 || backend_ar != 0 || backend_r_bytes != 0)
              $fatal(1, "BENCH_CONTRACT: invalid PF0 probe evidence");
            $display("BENCH_BLOCKED {\"path\":\"ceu_sram_52\",\"reason\":\"missing_token_bits_62_57\",\"check_requests\":%0d,\"backend_bytes\":%0d}", check_requests, backend_r_bytes);
            $fatal(1, "PF0_ADDRESS_CONTRACT: 52-bit HDM request rejected by CEU, resp=%0d", ip.r.resp);
          end
          if (ip.r.id !== 8'(transaction) || ip.r.last !== (deny || beat == beats - 1) ||
              ip.r.resp !== (deny ? 2'b10 : 2'b00))
            $fatal(1, "BENCH_READ: incorrect id/last/response");
          if (!deny && ip.r.data !== pattern(addr + 52'(beat * 64)))
            $fatal(1, "BENCH_DATA: readback mismatch address=%h beat=%0d", addr, beat);
          if (!deny) verified_r_bytes += 64;
          completed = $realtime;
        end
        @(negedge clk);
      end
    join
    in_request = 0;
    latency = completed - accepted;
    admission = accepted - presented;
  endtask

  task automatic report_phase(input string direction, input real duration,
                              input longint unsigned payload_bytes,
                              input longint unsigned stalled_cycles);
    real total, admission_total;
    total = 0;
    admission_total = 0;
    foreach (latencies[i]) total += latencies[i];
    foreach (accept_waits[i]) admission_total += accept_waits[i];
    latencies.sort();
    $display("BENCH_RESULT {\"path\":\"%s\",\"direction\":\"%s\",\"clock_ns\":%0.6f,\"count\":%0d,\"burst_beats\":%0d,\"outstanding\":1,\"random_addr\":%0d,\"backpressure\":%0d,\"payload_bytes\":%0d,\"duration_ns\":%0.3f,\"gb_s\":%0.6f,\"latency_mean_ns\":%0.3f,\"latency_p50_ns\":%0.3f,\"latency_p99_ns\":%0.3f,\"admission_mean_ns\":%0.3f,\"response_stall_cycles\":%0d}",
      path_name, direction, clock_ns, count, beats, random_addr, stall, payload_bytes,
      duration, real'(payload_bytes) / duration, total / count,
      latencies[(count-1)/2], latencies[((99*count+99)/100)-1], admission_total / count, stalled_cycles);
  endtask

  initial begin : run
    real latency, admission, phase_start;
    longint unsigned old_w, old_r, old_verified, old_aw, old_ar, old_stalls;
    void'($value$plusargs("COUNT=%d", count));
    void'($value$plusargs("BEATS=%d", beats));
    void'($value$plusargs("BACKEND_DELAY=%d", backend_delay));
    if (backend_delay < 0 || backend_delay > 1000 || (!MC_FRONTEND && backend_delay != 0))
      $fatal(1, "Invalid BACKEND_DELAY: extra cycles apply only to board responder");
    stall = $test$plusargs("STALL");
    random_addr = $test$plusargs("RANDOM_ADDR");
    block_backend = $test$plusargs("BLOCK_BACKEND");
    corrupt_read = $test$plusargs("CORRUPT_READ");
    if (count < 1 || !(beats == 1 || beats == 16 || beats == 64))
      $fatal(1, "COUNT must be positive; BEATS must be 1, 16 or 64");
    path_name = MODE == 0 ? "sram_baseline" : MODE == 1 ? "sat_sram" : "ceu_sram_52";
    ip.aw = '0; ip.ar = '0; ip.w = '0;
    ip.awvalid = 0; ip.wvalid = 0; ip.arvalid = 0;
    repeat (8) @(negedge clk);
    rst_n = 1;
    repeat (4) @(negedge clk);

    if (MODE == 1) begin
      cfg_write64(16'h1008, {12'b0, BASE});
      cfg_write64(16'h1010, 64'(MEMORY_BYTES));
      cfg_write64(16'h1000, {OWNER, 16'b0, 3'b011, 1'b1, 28'b0});
    end
    // A separate correctness top can reuse the exact wiring and monitors.
    if ($test$plusargs("EXTERNAL_DRIVER")) begin
      bench_ready = 1;
      disable run;
    end
    if (MODE == 2) begin
      cfg_write64(MMIO_CEU_TOKEN_IN[15:0], 64'h3f);
      cfg_write64(MMIO_CEU_CMD[15:0], 64'(CEU_CMD_SET_KEY));
      cfg_write64(MMIO_CEU_ADDR_IN[15:0], {12'b0, BASE});
      cfg_write64(MMIO_CEU_ADDR_OUT[15:0], 64'(BASE) + 64'(MEMORY_BYTES));
      cfg_write64(MMIO_CEU_TOKEN_IN[15:0],
                  (64'(PROBE_TOKEN) << 16) | 64'h30c0 | 64'(PROBE_TOKEN));
      cfg_write64(MMIO_CEU_CMD[15:0], 64'(CEU_CMD_SET_SHADOW));
      read_transaction(0, 0, latency, admission);
      $fatal(1, "BENCH_CONTRACT: PF0 probe unexpectedly completed");
    end

    // Warm-up is excluded. Every measured write is subsequently read back.
    for (int i = 0; i < 8; i++) begin
      write_transaction(i, latency, admission);
      read_transaction(i, 0, latency, admission);
    end

    old_w = backend_w_bytes; old_aw = backend_aw; old_stalls = b_stall_cycles;
    phase_start = $realtime;
    for (int i = 0; i < count; i++) begin
      write_transaction(i, latency, admission);
      latencies.push_back(latency);
      accept_waits.push_back(admission);
    end
    if (backend_w_bytes - old_w != 64'(count * beats * 64) || backend_aw - old_aw != 64'(count))
      $fatal(1, "BENCH_COUNTER: missing or duplicated backend writes");
    report_phase("write", $realtime - phase_start, backend_w_bytes - old_w, b_stall_cycles - old_stalls);
    latencies.delete(); accept_waits.delete();

    old_r = backend_r_bytes; old_ar = backend_ar; old_verified = verified_r_bytes;
    old_stalls = r_stall_cycles;
    phase_start = $realtime;
    for (int i = 0; i < count; i++) begin
      read_transaction(i, 0, latency, admission);
      latencies.push_back(latency);
      accept_waits.push_back(admission);
    end
    if (backend_r_bytes - old_r != 64'(count * beats * 64) || backend_ar - old_ar != 64'(count) ||
        verified_r_bytes - old_verified != backend_r_bytes - old_r)
      $fatal(1, "BENCH_COUNTER: missing, duplicated or unchecked reads");
    report_phase("read", $realtime - phase_start, backend_r_bytes - old_r, r_stall_cycles - old_stalls);

    if (MODE == 1) begin
      old_ar = backend_ar;
      host_id = OWNER + 1'b1;
      read_transaction(0, 1, latency, admission);
      if (backend_ar != old_ar) $fatal(1, "BENCH_ISOLATION: denied read reached SRAM");
      host_id = OWNER;
      read_transaction(0, 0, latency, admission);
      if (check_requests != 64'(2 * count + 18))
        $fatal(1, "BENCH_COUNTER: missing or duplicated SAT checks");
      $display("BENCH_CHECK: denied host blocked; allowed host recovers; checks=%0d", check_requests);
    end
    $display("BENCH_PASS: %s data, IDs, last beats, byte counts and response stability checked", path_name);
    $finish;
  end
endmodule

`undef CORE_BENCH_INTERCEPT_PORTS
