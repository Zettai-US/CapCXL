`timescale 1ns/1ps
// Shared management with two local directory replicas. All logic stays in the
// existing ip2hdm clock domain; mc_top owns the existing DDR CDC FIFOs.
module capcxl_object_pair #(
  parameter bit MAPPING_WINDOWS = 1'b0,
  parameter logic [63:0] RAW_BYTES = capcxl_object_pkg::OBJECT_RAW_BYTES,
  parameter logic [63:0] PAYLOAD_BYTES = capcxl_object_pkg::OBJECT_PAYLOAD_BYTES,
  parameter int CACHE_LINES = capcxl_object_pkg::OBJECT_CACHE_LINES,
  parameter logic [51:0] RETIRED_PAGE = capcxl_object_pkg::OBJECT_RETIRED_PAGE,
  parameter logic [51:0] SPARE_PAGE = capcxl_object_pkg::OBJECT_SPARE_PAGE,
  parameter int TIMEOUT_CYCLES = 65536
)(
  input logic clk, rst_n, memory_pause, upstream_idle,
  input logic lab_dax_bypass,
  input logic [15:0] host_id,
  output logic admission_hold, idle,
  input logic [8:0] csr_address,
  input logic csr_read, csr_write,
  input logic [63:0] csr_writedata,
  input logic [7:0] csr_byteenable,
  output logic [63:0] csr_readdata,
  output logic csr_readdatavalid,
  input logic [1:0] s_awvalid,
  input logic [1:0][8-1:0] s_awid,
  input logic [1:0][52-1:0] s_awaddr,
  input logic [1:0][10-1:0] s_awlen,
  input logic [1:0][3:0] s_awregion,
  input logic [1:0] s_awuser,
  input logic [1:0][2:0] s_awsize,
  input logic [1:0][1:0] s_awburst,
  input logic [1:0][2:0] s_awprot,
  input logic [1:0][3:0] s_awqos,
  input logic [1:0][3:0] s_awcache,
  input logic [1:0][1:0] s_awlock,
  output logic [1:0] s_awready,
  input logic [1:0] s_wvalid,
  input logic [1:0][512-1:0] s_wdata,
  input logic [1:0][64-1:0] s_wstrb,
  input logic [1:0] s_wlast,
  input logic [1:0] s_wuser,
  output logic [1:0] s_wready,
  output logic [1:0] s_bvalid,
  output logic [1:0][8-1:0] s_bid,
  output logic [1:0] s_buser,
  output logic [1:0][1:0] s_bresp,
  input logic [1:0] s_bready,
  input logic [1:0] s_arvalid,
  input logic [1:0][8-1:0] s_arid,
  input logic [1:0][52-1:0] s_araddr,
  input logic [1:0][10-1:0] s_arlen,
  input logic [1:0][3:0] s_arregion,
  input logic [1:0] s_aruser,
  input logic [1:0][2:0] s_arsize,
  input logic [1:0][1:0] s_arburst,
  input logic [1:0][2:0] s_arprot,
  input logic [1:0][3:0] s_arqos,
  input logic [1:0][3:0] s_arcache,
  input logic [1:0][1:0] s_arlock,
  output logic [1:0] s_arready,
  output logic [1:0] s_rvalid,
  output logic [1:0] s_rlast,
  output logic [1:0][8-1:0] s_rid,
  output logic [1:0][512-1:0] s_rdata,
  output logic [1:0] s_ruser,
  output logic [1:0][1:0] s_rresp,
  input logic [1:0] s_rready,
  output logic [1:0] m_awvalid,
  output logic [1:0][8-1:0] m_awid,
  output logic [1:0][52-1:0] m_awaddr,
  output logic [1:0][10-1:0] m_awlen,
  output logic [1:0][3:0] m_awregion,
  output logic [1:0] m_awuser,
  output logic [1:0][2:0] m_awsize,
  output logic [1:0][1:0] m_awburst,
  output logic [1:0][2:0] m_awprot,
  output logic [1:0][3:0] m_awqos,
  output logic [1:0][3:0] m_awcache,
  output logic [1:0][1:0] m_awlock,
  input logic [1:0] m_awready,
  output logic [1:0] m_wvalid,
  output logic [1:0][512-1:0] m_wdata,
  output logic [1:0][64-1:0] m_wstrb,
  output logic [1:0] m_wlast,
  output logic [1:0] m_wuser,
  input logic [1:0] m_wready,
  input logic [1:0] m_bvalid,
  input logic [1:0][8-1:0] m_bid,
  input logic [1:0] m_buser,
  input logic [1:0][1:0] m_bresp,
  output logic [1:0] m_bready,
  output logic [1:0] m_arvalid,
  output logic [1:0][8-1:0] m_arid,
  output logic [1:0][52-1:0] m_araddr,
  output logic [1:0][10-1:0] m_arlen,
  output logic [1:0][3:0] m_arregion,
  output logic [1:0] m_aruser,
  output logic [1:0][2:0] m_arsize,
  output logic [1:0][1:0] m_arburst,
  output logic [1:0][2:0] m_arprot,
  output logic [1:0][3:0] m_arqos,
  output logic [1:0][3:0] m_arcache,
  output logic [1:0][1:0] m_arlock,
  input logic [1:0] m_arready,
  input logic [1:0] m_rvalid,
  input logic [1:0] m_rlast,
  input logic [1:0][8-1:0] m_rid,
  input logic [1:0][512-1:0] m_rdata,
  input logic [1:0] m_ruser,
  input logic [1:0][1:0] m_rresp,
  output logic [1:0] m_rready
);

  logic [1:0] cfg_valid, cfg_ready, cfg_done, cfg_error, armed, fault, engine_idle;
  logic [2:0] cfg_command;
  logic [24:0] cfg_object;
  logic [127:0] cfg_record;
  logic [1:0][127:0] cfg_readback;
  logic [1:0][63:0] lookups, hits, misses, fills, denied, invalidations;
  logic [1:0] window_valid, window_write, window_ready, window_rsp_valid, window_allow, window_rsp_ready;
  logic [1:0][51:0] window_address, window_rsp_address;
  logic [63:0] object_readdata, window_readdata;
  logic object_readdatavalid, window_readdatavalid;
  logic window_idle;
  logic object_admission_hold;
`ifdef CAPCXL_DAX_ABLATION
  wire dax_bypass = lab_dax_bypass;
`else
  wire dax_bypass = 1'b0;
`endif
  assign admission_hold = object_admission_hold && !dax_bypass;
  logic quiesced_q;
  wire quiesced = memory_pause && quiesced_q;
  wire window_select = MAPPING_WINDOWS && csr_address[8];
  assign csr_readdata = window_select ? window_readdata : object_readdata;
  assign csr_readdatavalid = window_select ? window_readdatavalid : object_readdatavalid;
  if (MAPPING_WINDOWS) begin : g_windows
    capcxl_mapping_windows #(.PAYLOAD_BYTES(PAYLOAD_BYTES)) u_windows (
      .clk, .rst_n, .quiesced,
      .address(csr_address[7:0]), .read(csr_read && window_select), .write(csr_write && window_select),
      .writedata(csr_writedata), .byteenable(csr_byteenable),
      .readdata(window_readdata), .readdatavalid(window_readdatavalid),
      .req_valid(window_valid), .req_write(window_write), .req_ready(window_ready), .req_address(window_address),
      .rsp_valid(window_rsp_valid), .rsp_allow(window_allow), .rsp_ready(window_rsp_ready),
      .rsp_address(window_rsp_address), .idle(window_idle));
  end else begin : g_no_windows
    assign window_readdata = 0;
    assign window_readdatavalid = 0;
    assign window_ready = 0;
    assign window_rsp_valid = 0;
    assign window_allow = 0;
    assign window_rsp_address = 0;
    assign window_idle = 1;
  end
  // Qualify a complete paused-and-idle cycle before accepting management.
  // While paused no new upstream owner can appear. The direct pause term
  // prevents stale qualification from accepting a command after resume.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) quiesced_q <= 0;
    else quiesced_q <= memory_pause && upstream_idle && (&engine_idle) && window_idle;
  end
  assign idle = (&engine_idle) && window_idle;
  capcxl_object_csr #(.RAW_BYTES(RAW_BYTES), .PAYLOAD_BYTES(PAYLOAD_BYTES),
    .RETIRED_PAGE(RETIRED_PAGE), .SPARE_PAGE(SPARE_PAGE)) u_control (
    .clk, .rst_n, .quiesced, .address(csr_address[7:0]),
    .read(csr_read && !window_select), .write(csr_write && !window_select),
    .writedata(csr_writedata), .byteenable(csr_byteenable),
    .readdata(object_readdata), .readdatavalid(object_readdatavalid), .admission_hold(object_admission_hold),
    .cfg_valid, .cfg_ready, .cfg_done, .cfg_error, .armed, .fault,
    .cfg_command, .cfg_object, .cfg_record, .cfg_readback,
    .lookups, .hits, .misses, .fills, .denied, .invalidations
  );
  for(genvar c=0;c<2;c++) begin : g_stripe
    capcxl_object_axi #(.MAPPING_WINDOWS(MAPPING_WINDOWS), .RAW_BYTES(RAW_BYTES), .PAYLOAD_BYTES(PAYLOAD_BYTES),
      .SLICE(c), .CACHE_LINES(CACHE_LINES), .TIMEOUT_CYCLES(TIMEOUT_CYCLES),
      .RETIRED_PAGE(RETIRED_PAGE), .SPARE_PAGE(SPARE_PAGE)) u_filter (
      .clk, .rst_n, .host_id, .lab_dax_bypass(dax_bypass),
      // cfg_valid is issued only after qualification; the registered global
      // hold is already asserted on that edge and covers both engines.
      .cfg_valid(cfg_valid[c]), .cfg_ready(cfg_ready[c]), .cfg_quiesced(quiesced_q),
      .cfg_command, .cfg_object, .cfg_record, .cfg_done(cfg_done[c]), .cfg_error(cfg_error[c]),
      .cfg_readback(cfg_readback[c]), .idle(engine_idle[c]), .armed(armed[c]), .fault(fault[c]),
      .lookups(lookups[c]), .hits(hits[c]), .misses(misses[c]), .fills(fills[c]),
      .denied(denied[c]), .invalidations(invalidations[c]),
      .window_valid(window_valid[c]), .window_write(window_write[c]), .window_address(window_address[c]),
      .window_ready(window_ready[c]), .window_rsp_valid(window_rsp_valid[c]), .window_allow(window_allow[c]),
      .window_rsp_address(window_rsp_address[c]), .window_rsp_ready(window_rsp_ready[c]),
      .s_awvalid(s_awvalid[c]),
      .s_awid(s_awid[c]),
      .s_awaddr(s_awaddr[c]),
      .s_awlen(s_awlen[c]),
      .s_awregion(s_awregion[c]),
      .s_awuser(s_awuser[c]),
      .s_awsize(s_awsize[c]),
      .s_awburst(s_awburst[c]),
      .s_awprot(s_awprot[c]),
      .s_awqos(s_awqos[c]),
      .s_awcache(s_awcache[c]),
      .s_awlock(s_awlock[c]),
      .s_awready(s_awready[c]),
      .s_wvalid(s_wvalid[c]),
      .s_wdata(s_wdata[c]),
      .s_wstrb(s_wstrb[c]),
      .s_wlast(s_wlast[c]),
      .s_wuser(s_wuser[c]),
      .s_wready(s_wready[c]),
      .s_bvalid(s_bvalid[c]),
      .s_bid(s_bid[c]),
      .s_buser(s_buser[c]),
      .s_bresp(s_bresp[c]),
      .s_bready(s_bready[c]),
      .s_arvalid(s_arvalid[c]),
      .s_arid(s_arid[c]),
      .s_araddr(s_araddr[c]),
      .s_arlen(s_arlen[c]),
      .s_arregion(s_arregion[c]),
      .s_aruser(s_aruser[c]),
      .s_arsize(s_arsize[c]),
      .s_arburst(s_arburst[c]),
      .s_arprot(s_arprot[c]),
      .s_arqos(s_arqos[c]),
      .s_arcache(s_arcache[c]),
      .s_arlock(s_arlock[c]),
      .s_arready(s_arready[c]),
      .s_rvalid(s_rvalid[c]),
      .s_rlast(s_rlast[c]),
      .s_rid(s_rid[c]),
      .s_rdata(s_rdata[c]),
      .s_ruser(s_ruser[c]),
      .s_rresp(s_rresp[c]),
      .s_rready(s_rready[c]),
      .m_awvalid(m_awvalid[c]),
      .m_awid(m_awid[c]),
      .m_awaddr(m_awaddr[c]),
      .m_awlen(m_awlen[c]),
      .m_awregion(m_awregion[c]),
      .m_awuser(m_awuser[c]),
      .m_awsize(m_awsize[c]),
      .m_awburst(m_awburst[c]),
      .m_awprot(m_awprot[c]),
      .m_awqos(m_awqos[c]),
      .m_awcache(m_awcache[c]),
      .m_awlock(m_awlock[c]),
      .m_awready(m_awready[c]),
      .m_wvalid(m_wvalid[c]),
      .m_wdata(m_wdata[c]),
      .m_wstrb(m_wstrb[c]),
      .m_wlast(m_wlast[c]),
      .m_wuser(m_wuser[c]),
      .m_wready(m_wready[c]),
      .m_bvalid(m_bvalid[c]),
      .m_bid(m_bid[c]),
      .m_buser(m_buser[c]),
      .m_bresp(m_bresp[c]),
      .m_bready(m_bready[c]),
      .m_arvalid(m_arvalid[c]),
      .m_arid(m_arid[c]),
      .m_araddr(m_araddr[c]),
      .m_arlen(m_arlen[c]),
      .m_arregion(m_arregion[c]),
      .m_aruser(m_aruser[c]),
      .m_arsize(m_arsize[c]),
      .m_arburst(m_arburst[c]),
      .m_arprot(m_arprot[c]),
      .m_arqos(m_arqos[c]),
      .m_arcache(m_arcache[c]),
      .m_arlock(m_arlock[c]),
      .m_arready(m_arready[c]),
      .m_rvalid(m_rvalid[c]),
      .m_rlast(m_rlast[c]),
      .m_rid(m_rid[c]),
      .m_rdata(m_rdata[c]),
      .m_ruser(m_ruser[c]),
      .m_rresp(m_rresp[c]),
      .m_rready(m_rready[c])
    );
  end
endmodule
