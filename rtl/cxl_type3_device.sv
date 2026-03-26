//=====================================================================
// CXL Type 3 Memory Expander Wrapper
//=====================================================================
// Wraps CXL R-tile Port 1 with SAT (Source Address Table) access control
// Provides CXL.mem with inter-host isolation and key distribution

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module cxl_type3_device #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // CXL Port 1 Interface (from Intel R-tile)
  // Write Address Channel
  input  logic [AXI_ADDR_WIDTH-1:0]     cxl_awaddr,
  input  logic [7:0]                    cxl_awlen,
  input  logic [2:0]                    cxl_awsize,
  input  logic [AXI_ID_WIDTH-1:0]       cxl_awid,
  input  logic                          cxl_awvalid,
  output logic                          cxl_awready,

  // Read Address Channel
  input  logic [AXI_ADDR_WIDTH-1:0]     cxl_araddr,
  input  logic [7:0]                    cxl_arlen,
  input  logic [2:0]                    cxl_arsize,
  input  logic [AXI_ID_WIDTH-1:0]       cxl_arid,
  input  logic                          cxl_arvalid,
  output logic                          cxl_arready,

  // Write Data Channel
  input  logic [AXI_DATA_WIDTH-1:0]     cxl_wdata,
  input  logic [AXI_DATA_WIDTH/8-1:0]   cxl_wstrb,
  input  logic                          cxl_wvalid,
  output logic                          cxl_wready,

  // Read Data Channel
  output logic [AXI_DATA_WIDTH-1:0]     cxl_rdata,
  output logic [1:0]                    cxl_rresp,
  output logic                          cxl_rvalid,
  input  logic                          cxl_rready,

  // Write Response Channel
  output logic [1:0]                    cxl_bresp,
  output logic                          cxl_bvalid,
  input  logic                          cxl_bready,

  // Memory Controller Interface (to mc_top)
  // Write Address Channel
  output logic [AXI_ADDR_WIDTH-1:0]     mc_awaddr,
  output logic [7:0]                    mc_awlen,
  output logic [2:0]                    mc_awsize,
  output logic [AXI_ID_WIDTH-1:0]       mc_awid,
  output logic                          mc_awvalid,
  input  logic                          mc_awready,

  // Read Address Channel
  output logic [AXI_ADDR_WIDTH-1:0]     mc_araddr,
  output logic [7:0]                    mc_arlen,
  output logic [2:0]                    mc_arsize,
  output logic [AXI_ID_WIDTH-1:0]       mc_arid,
  output logic                          mc_arvalid,
  input  logic                          mc_arready,

  // Write Data Channel
  output logic [AXI_DATA_WIDTH-1:0]     mc_wdata,
  output logic [AXI_DATA_WIDTH/8-1:0]   mc_wstrb,
  output logic                          mc_wvalid,
  input  logic                          mc_wready,

  // Read Data Channel
  input  logic [AXI_DATA_WIDTH-1:0]     mc_rdata,
  input  logic [1:0]                    mc_rresp,
  input  logic                          mc_rvalid,
  output logic                          mc_rready,

  // Write Response Channel
  input  logic [1:0]                    mc_bresp,
  input  logic                          mc_bvalid,
  output logic                          mc_bready,

  // SAT Management Interface (MMIO)
  input  logic [capcxl_pkg::SAT_ADDR_WIDTH-1:0] sat_mgmt_idx,
  input  capcxl_pkg::sat_entry_t               sat_mgmt_entry,
  input  capcxl_pkg::sat_cmd_t                 sat_mgmt_cmd,
  input  logic                          sat_mgmt_valid,
  output logic                          sat_mgmt_ready,

  // SAT Status/Violation Signals
  output logic                          sat_violation_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     sat_violation_addr,
  output logic [capcxl_pkg::SAT_ENTRIES-1:0] sat_valid_bitmap
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // Internal signals for SAT query
  //-------------------------------------------------------------------

  logic sat_query_valid;
  logic [AXI_ADDR_WIDTH-1:0] sat_query_addr;
  logic [HOST_ID_WIDTH-1:0] sat_query_host_id;
  logic sat_access_allowed;

  //-------------------------------------------------------------------
  // Instantiate SAT Interceptor
  //-------------------------------------------------------------------

  capcxl_sat_interceptor #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_ID_WIDTH(AXI_ID_WIDTH)
  ) sat_interceptor (
    .clk(clk),
    .rst_n(rst_n),

    // Slave side (from CXL R-tile Port 1)
    .s_axi_awaddr(cxl_awaddr),
    .s_axi_awlen(cxl_awlen),
    .s_axi_awsize(cxl_awsize),
    .s_axi_awid(cxl_awid),
    .s_axi_awvalid(cxl_awvalid),
    .s_axi_awready(cxl_awready),

    .s_axi_araddr(cxl_araddr),
    .s_axi_arlen(cxl_arlen),
    .s_axi_arsize(cxl_arsize),
    .s_axi_arid(cxl_arid),
    .s_axi_arvalid(cxl_arvalid),
    .s_axi_arready(cxl_arready),

    .s_axi_wdata(cxl_wdata),
    .s_axi_wstrb(cxl_wstrb),
    .s_axi_wvalid(cxl_wvalid),
    .s_axi_wready(cxl_wready),

    .s_axi_rdata(cxl_rdata),
    .s_axi_rresp(cxl_rresp),
    .s_axi_rvalid(cxl_rvalid),
    .s_axi_rready(cxl_rready),

    .s_axi_bresp(cxl_bresp),
    .s_axi_bvalid(cxl_bvalid),
    .s_axi_bready(cxl_bready),

    // Master side (to memory controller)
    .m_axi_awaddr(mc_awaddr),
    .m_axi_awlen(mc_awlen),
    .m_axi_awsize(mc_awsize),
    .m_axi_awid(mc_awid),
    .m_axi_awvalid(mc_awvalid),
    .m_axi_awready(mc_awready),

    .m_axi_araddr(mc_araddr),
    .m_axi_arlen(mc_arlen),
    .m_axi_arsize(mc_arsize),
    .m_axi_arid(mc_arid),
    .m_axi_arvalid(mc_arvalid),
    .m_axi_arready(mc_arready),

    .m_axi_wdata(mc_wdata),
    .m_axi_wstrb(mc_wstrb),
    .m_axi_wvalid(mc_wvalid),
    .m_axi_wready(mc_wready),

    .m_axi_rdata(mc_rdata),
    .m_axi_rresp(mc_rresp),
    .m_axi_rvalid(mc_rvalid),
    .m_axi_rready(mc_rready),

    .m_axi_bresp(mc_bresp),
    .m_axi_bvalid(mc_bvalid),
    .m_axi_bready(mc_bready),

    // SAT Interface
    .sat_access_allowed(sat_access_allowed),
    .sat_query_addr(sat_query_addr),
    .sat_query_host_id(sat_query_host_id),
    .sat_query_valid(sat_query_valid),
    .sat_violation_irq(sat_violation_irq),
    .sat_violation_addr(sat_violation_addr)
  );

  //-------------------------------------------------------------------
  // Instantiate SAT Access Control
  //-------------------------------------------------------------------

  capcxl_access_control #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH)
  ) sat_controller (
    .clk(clk),
    .rst_n(rst_n),
    .query_addr(sat_query_addr),
    .query_host_id(sat_query_host_id),
    .query_valid(sat_query_valid),
    .access_allowed(sat_access_allowed),
    .mgmt_sat_idx(sat_mgmt_idx),
    .mgmt_entry(sat_mgmt_entry),
    .mgmt_cmd(sat_mgmt_cmd),
    .mgmt_valid(sat_mgmt_valid),
    .mgmt_ready(sat_mgmt_ready),
    .sat_valid_bitmap(sat_valid_bitmap)
  );

endmodule

