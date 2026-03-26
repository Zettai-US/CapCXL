//=====================================================================
// CXL Type 2 Accelerator Wrapper
//=====================================================================
// Wraps CXL R-tile Port 0 with CEU and cache coherency logic
// Provides CXL.cache + CXL.mem with capability-based security

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module cxl_type2_accelerator #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // CXL Port 0 Interface (from Intel R-tile)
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

  // CEU Secret Key (from SPDM)
  input  logic [capcxl_pkg::TOKEN_WIDTH-1:0] ceu_secret_key,
  input  logic                          ceu_key_valid,

  // CEU Status/Fault Signals
  output logic                          ceu_fault_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     ceu_fault_addr
);

  // The Type 2 accelerator simply routes all traffic through the HDM interceptor
  // (which contains the CEU). This wrapper exists for architectural clarity.

  capcxl_hdm_interceptor #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_ID_WIDTH(AXI_ID_WIDTH)
  ) hdm_interceptor (
    .clk(clk),
    .rst_n(rst_n),

    // Slave side (from CXL R-tile Port 0)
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

    // CEU Interface
    .ceu_secret_key(ceu_secret_key),
    .ceu_key_valid(ceu_key_valid),
    .ceu_fault_irq(ceu_fault_irq),
    .ceu_fault_addr(ceu_fault_addr)
  );

endmodule

