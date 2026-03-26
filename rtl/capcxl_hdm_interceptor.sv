//=====================================================================
// Port 0 HDM Interceptor
//=====================================================================
// Sits on the AXI-MM data path between CXL R-tile Port 0 and memory controller
// Routes all transactions through CEU for capability token verification

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_hdm_interceptor #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // From CXL R-tile Port 0 (AXI-MM Master)
  input  logic [AXI_ADDR_WIDTH-1:0]     s_axi_awaddr,
  input  logic [7:0]                    s_axi_awlen,
  input  logic [2:0]                    s_axi_awsize,
  input  logic [AXI_ID_WIDTH-1:0]       s_axi_awid,
  input  logic                          s_axi_awvalid,
  output logic                          s_axi_awready,

  input  logic [AXI_ADDR_WIDTH-1:0]     s_axi_araddr,
  input  logic [7:0]                    s_axi_arlen,
  input  logic [2:0]                    s_axi_arsize,
  input  logic [AXI_ID_WIDTH-1:0]       s_axi_arid,
  input  logic                          s_axi_arvalid,
  output logic                          s_axi_arready,

  input  logic [AXI_DATA_WIDTH-1:0]     s_axi_wdata,
  input  logic [AXI_DATA_WIDTH/8-1:0]   s_axi_wstrb,
  input  logic                          s_axi_wvalid,
  output logic                          s_axi_wready,

  output logic [AXI_DATA_WIDTH-1:0]     s_axi_rdata,
  output logic [1:0]                    s_axi_rresp,
  output logic                          s_axi_rvalid,
  input  logic                          s_axi_rready,

  output logic [1:0]                    s_axi_bresp,
  output logic                          s_axi_bvalid,
  input  logic                          s_axi_bready,

  // To Memory Controller (AXI-MM Master)
  output logic [AXI_ADDR_WIDTH-1:0]     m_axi_awaddr,
  output logic [7:0]                    m_axi_awlen,
  output logic [2:0]                    m_axi_awsize,
  output logic [AXI_ID_WIDTH-1:0]       m_axi_awid,
  output logic                          m_axi_awvalid,
  input  logic                          m_axi_awready,

  output logic [AXI_ADDR_WIDTH-1:0]     m_axi_araddr,
  output logic [7:0]                    m_axi_arlen,
  output logic [2:0]                    m_axi_arsize,
  output logic [AXI_ID_WIDTH-1:0]       m_axi_arid,
  output logic                          m_axi_arvalid,
  input  logic                          m_axi_arready,

  output logic [AXI_DATA_WIDTH-1:0]     m_axi_wdata,
  output logic [AXI_DATA_WIDTH/8-1:0]   m_axi_wstrb,
  output logic                          m_axi_wvalid,
  input  logic                          m_axi_wready,

  input  logic [AXI_DATA_WIDTH-1:0]     m_axi_rdata,
  input  logic [1:0]                    m_axi_rresp,
  input  logic                          m_axi_rvalid,
  output logic                          m_axi_rready,

  input  logic [1:0]                    m_axi_bresp,
  input  logic                          m_axi_bvalid,
  output logic                          m_axi_bready,

  // CEU Interface
  input  logic [capcxl_pkg::TOKEN_WIDTH-1:0] ceu_secret_key,
  input  logic                          ceu_key_valid,

  // CEU Signals
  output logic                          ceu_fault_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     ceu_fault_addr
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // AXI-MM Command/Data Channel Buffering
  //-------------------------------------------------------------------

  // Write Address Channel through CEU
  logic ceu_aw_valid, ceu_aw_ready;
  logic [AXI_ADDR_WIDTH-1:0] ceu_aw_addr;

  // Read Address Channel through CEU
  logic ceu_ar_valid, ceu_ar_ready;
  logic [AXI_ADDR_WIDTH-1:0] ceu_ar_addr;

  // Fault signals from CEU - separated by path
  logic fault_detected_w, fault_detected_r;
  logic [AXI_ADDR_WIDTH-1:0] fault_addr_w, fault_addr_r;
  logic [1:0] fault_reason_w, fault_reason_r;

  // Muxed fault outputs (priority: write path first)
  logic fault_detected;
  logic [AXI_ADDR_WIDTH-1:0] fault_addr;
  logic [1:0] fault_reason;

  //-------------------------------------------------------------------
  // Instantiate CEU on write address path
  //-------------------------------------------------------------------

  capability_extension_unit #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(1),  // Dummy for address-only
    .AXI_ID_WIDTH(1)
  ) ceu_write (
    .clk(clk),
    .rst_n(rst_n),
    .secret_key(ceu_secret_key),
    .key_valid(ceu_key_valid),
    .axi_addr(s_axi_awaddr),
    .axi_write_data(0),
    .axi_valid(s_axi_awvalid),
    .axi_is_write(1'b1),
    .axi_ready(s_axi_awready),
    .out_addr(ceu_aw_addr),
    .out_write_data(),
    .out_valid(ceu_aw_valid),
    .out_is_write(),
    .out_ready(m_axi_awready),
    .fault_detected(fault_detected_w),
    .fault_addr(fault_addr_w),
    .fault_reason(fault_reason_w),
    .mmio_shadow_idx(4'b0),
    .mmio_token(0),
    .mmio_bound(0),
    .mmio_rwx(3'b0),
    .mmio_cmd(CEU_CMD_NOP),
    .mmio_valid(1'b0),
    .mmio_ready()
  );

  //-------------------------------------------------------------------
  // Instantiate CEU on read address path
  //-------------------------------------------------------------------

  capability_extension_unit #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(1),
    .AXI_ID_WIDTH(1)
  ) ceu_read (
    .clk(clk),
    .rst_n(rst_n),
    .secret_key(ceu_secret_key),
    .key_valid(ceu_key_valid),
    .axi_addr(s_axi_araddr),
    .axi_write_data(0),
    .axi_valid(s_axi_arvalid),
    .axi_is_write(1'b0),
    .axi_ready(s_axi_arready),
    .out_addr(ceu_ar_addr),
    .out_write_data(),
    .out_valid(ceu_ar_valid),
    .out_is_write(),
    .out_ready(m_axi_arready),
    .fault_detected(fault_detected_r),
    .fault_addr(fault_addr_r),
    .fault_reason(fault_reason_r),
    .mmio_shadow_idx(4'b0),
    .mmio_token(0),
    .mmio_bound(0),
    .mmio_rwx(3'b0),
    .mmio_cmd(CEU_CMD_NOP),
    .mmio_valid(1'b0),
    .mmio_ready()
  );

  //-------------------------------------------------------------------
  // Priority mux for fault signals (write path takes priority)
  //-------------------------------------------------------------------

  assign fault_detected = fault_detected_w | fault_detected_r;
  assign fault_addr = fault_detected_w ? fault_addr_w : fault_addr_r;
  assign fault_reason = fault_detected_w ? fault_reason_w : fault_reason_r;

  //-------------------------------------------------------------------
  // Write/Read Data Passthrough
  //-------------------------------------------------------------------

  // Write data channel: pass through directly (CEU only checks addresses)
  assign m_axi_wdata = s_axi_wdata;
  assign m_axi_wstrb = s_axi_wstrb;
  assign m_axi_wvalid = s_axi_wvalid;
  assign s_axi_wready = m_axi_wready;

  // Read data channel: pass through directly
  assign s_axi_rdata = m_axi_rdata;
  assign s_axi_rresp = m_axi_rresp;
  assign s_axi_rvalid = m_axi_rvalid;
  assign m_axi_rready = s_axi_rready;

  // Write response channel: pass through
  assign s_axi_bresp = m_axi_bresp;
  assign s_axi_bvalid = m_axi_bvalid;
  assign m_axi_bready = s_axi_bready;

  //-------------------------------------------------------------------
  // Route CEU outputs to master interface
  //-------------------------------------------------------------------

  assign m_axi_awaddr = ceu_aw_addr;
  assign m_axi_awlen = s_axi_awlen;
  assign m_axi_awsize = s_axi_awsize;
  assign m_axi_awid = s_axi_awid;
  assign m_axi_awvalid = ceu_aw_valid;

  assign m_axi_araddr = ceu_ar_addr;
  assign m_axi_arlen = s_axi_arlen;
  assign m_axi_arsize = s_axi_arsize;
  assign m_axi_arid = s_axi_arid;
  assign m_axi_arvalid = ceu_ar_valid;

  //-------------------------------------------------------------------
  // Fault Interrupt Generation
  //-------------------------------------------------------------------

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ceu_fault_irq <= 1'b0;
      ceu_fault_addr <= 0;
    end else begin
      if (fault_detected) begin
        ceu_fault_irq <= 1'b1;
        ceu_fault_addr <= fault_addr;
      end else begin
        ceu_fault_irq <= 1'b0;
      end
    end
  end

endmodule

