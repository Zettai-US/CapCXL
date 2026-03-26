//=====================================================================
// Port 1 SAT Interceptor
//=====================================================================
// Sits on the AXI-MM data path between CXL R-tile Port 1 and memory controller
// Routes all transactions through SAT (Source Address Table) for access control

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_sat_interceptor #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // From CXL R-tile Port 1 (AXI-MM Master)
  // Includes source ID in upper address bits (typically)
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

  // SAT Interface (access control)
  input  logic                          sat_access_allowed,
  output logic [AXI_ADDR_WIDTH-1:0]     sat_query_addr,
  output logic [capcxl_pkg::HOST_ID_WIDTH-1:0] sat_query_host_id,
  output logic                          sat_query_valid,

  // Violation signals
  output logic                          sat_violation_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     sat_violation_addr
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // Extract source host ID from transaction
  // (In CXL Type 3, host ID is typically encoded in the request)
  // For simplicity, map AXI ID to host ID
  //-------------------------------------------------------------------

  logic [HOST_ID_WIDTH-1:0] source_host_id;
  assign source_host_id = s_axi_awid[HOST_ID_WIDTH-1:0];

  //-------------------------------------------------------------------
  // Write Address Channel through SAT
  //-------------------------------------------------------------------

  logic aw_access_allowed;
  logic aw_violation;
  logic [AXI_ADDR_WIDTH-1:0] aw_addr;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aw_violation <= 1'b0;
    end else if (s_axi_awvalid && s_axi_awready) begin
      aw_violation <= !aw_access_allowed;
    end
  end

  // Query SAT for write address permission
  assign sat_query_addr = s_axi_awaddr;
  assign sat_query_host_id = source_host_id;
  assign sat_query_valid = s_axi_awvalid;
  assign aw_access_allowed = sat_access_allowed;

  // Only forward if access allowed
  assign s_axi_awready = m_axi_awready && sat_access_allowed;
  assign m_axi_awaddr = s_axi_awaddr;
  assign m_axi_awlen = s_axi_awlen;
  assign m_axi_awsize = s_axi_awsize;
  assign m_axi_awid = s_axi_awid;
  assign m_axi_awvalid = s_axi_awvalid && sat_access_allowed;

  //-------------------------------------------------------------------
  // Read Address Channel through SAT
  //-------------------------------------------------------------------

  logic ar_access_allowed;
  logic ar_violation;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_violation <= 1'b0;
    end else if (s_axi_arvalid && s_axi_arready) begin
      ar_violation <= !ar_access_allowed;
    end
  end

  assign ar_access_allowed = sat_access_allowed;

  assign s_axi_arready = m_axi_arready && sat_access_allowed;
  assign m_axi_araddr = s_axi_araddr;
  assign m_axi_arlen = s_axi_arlen;
  assign m_axi_arsize = s_axi_arsize;
  assign m_axi_arid = s_axi_arid;
  assign m_axi_arvalid = s_axi_arvalid && sat_access_allowed;

  //-------------------------------------------------------------------
  // Data Channels (write data, read data, responses) pass through
  //-------------------------------------------------------------------

  assign m_axi_wdata = s_axi_wdata;
  assign m_axi_wstrb = s_axi_wstrb;
  assign m_axi_wvalid = s_axi_wvalid;
  assign s_axi_wready = m_axi_wready;

  assign s_axi_rdata = m_axi_rdata;
  assign s_axi_rresp = m_axi_rresp;
  assign s_axi_rvalid = m_axi_rvalid;
  assign m_axi_rready = s_axi_rready;

  assign s_axi_bresp = m_axi_bresp;
  assign s_axi_bvalid = m_axi_bvalid;
  assign m_axi_bready = s_axi_bready;

  //-------------------------------------------------------------------
  // Violation Detection and Interrupt
  //-------------------------------------------------------------------

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sat_violation_irq <= 1'b0;
      sat_violation_addr <= 0;
    end else begin
      if (aw_violation || ar_violation) begin
        sat_violation_irq <= 1'b1;
        sat_violation_addr <= aw_violation ? s_axi_awaddr : s_axi_araddr;
      end else begin
        sat_violation_irq <= 1'b0;
      end
    end
  end

endmodule

