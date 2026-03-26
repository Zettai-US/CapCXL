//=====================================================================
// CapCXL Top-Level Integration
//=====================================================================
// Integrates Intel CXL R-tile IP with CapCXL security extensions
// Bifurcates CXL Gen5 x16 into:
//   Port 0 (x8): CXL Type 2 Accelerator with CEU (capability tokens)
//   Port 1 (x8): CXL Type 3 Memory Expander with SAT (access control)

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_g5x8x2_top #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // CXL R-tile clocks and reset
  input  logic                          refclk0,
  input  logic                          refclk1,
  input  logic                          refclk4,
  input  logic                          pin_perst_n,
  input  logic                          nInit_done,

  input  logic [15:0]                   cxl_rx_p,
  input  logic [15:0]                   cxl_rx_n,
  output logic [15:0]                   cxl_tx_p,
  output logic [15:0]                   cxl_tx_n,

  // DDR4 Memory Interface (to mc_top)
  output logic [AXI_ADDR_WIDTH-1:0]     mc_awaddr,
  output logic [7:0]                    mc_awlen,
  output logic [2:0]                    mc_awsize,
  output logic [AXI_ID_WIDTH-1:0]       mc_awid,
  output logic                          mc_awvalid,
  input  logic                          mc_awready,

  output logic [AXI_ADDR_WIDTH-1:0]     mc_araddr,
  output logic [7:0]                    mc_arlen,
  output logic [2:0]                    mc_arsize,
  output logic [AXI_ID_WIDTH-1:0]       mc_arid,
  output logic                          mc_arvalid,
  input  logic                          mc_arready,

  output logic [AXI_DATA_WIDTH-1:0]     mc_wdata,
  output logic [AXI_DATA_WIDTH/8-1:0]   mc_wstrb,
  output logic                          mc_wvalid,
  input  logic                          mc_wready,

  input  logic [AXI_DATA_WIDTH-1:0]     mc_rdata,
  input  logic [1:0]                    mc_rresp,
  input  logic                          mc_rvalid,
  output logic                          mc_rready,

  input  logic [1:0]                    mc_bresp,
  input  logic                          mc_bvalid,
  output logic                          mc_bready,

  // PIPE mode PHY interface for simulation (16 lanes)
`ifdef CXL_SIM
  output wire  [15:0]                   pipe_reset_l,
  // Per-lane TX outputs (from PHY to BFM)
  output wire  [15:0]                   pipe_tx_data_valid,
  output wire  [16*40-1:0]             pipe_tx_data,
  output wire  [15:0]                   pipe_tx_det_rx_lpbk,
  output wire  [16*4-1:0]              pipe_tx_elec_idle,
  output wire  [16*4-1:0]              pipe_power_down,
  output wire  [16*3-1:0]              pipe_rate,
  output wire  [15:0]                   pipe_pclk_change_ack,
  output wire  [16*3-1:0]              pipe_pclk_rate,
  output wire  [16*2-1:0]              pipe_width,
  output wire  [15:0]                   pipe_pclk,
  output wire  [15:0]                   pipe_rxelecidle_disable,
  output wire  [15:0]                   pipe_txcmnmode_disable,
  output wire  [15:0]                   pipe_srisenable,
  output wire  [15:0]                   pipe_rx_standby,
  output wire  [15:0]                   pipe_rx_termination,
  output wire  [16*2-1:0]              pipe_rx_width,
  output wire  [16*8-1:0]              pipe_m2p_msg_bus,
  output wire  [15:0]                   pipe_rxbitslip_req,
  output wire  [16*5-1:0]              pipe_rxbitslip_va,
  // Per-lane RX inputs (from BFM to PHY)
  input  wire  [15:0]                   pipe_rx_clk,
  input  wire  [15:0]                   pipe_rx_valid,
  input  wire  [16*40-1:0]             pipe_rx_data,
  input  wire  [15:0]                   pipe_rx_elec_idle,
  input  wire  [16*3-1:0]              pipe_rx_status,
  input  wire  [15:0]                   pipe_rx_standby_status,
  input  wire  [15:0]                   pipe_phy_status,
  input  wire  [15:0]                   pipe_pclk_change_ok,
  input  wire  [16*8-1:0]              pipe_p2m_msg_bus,
  input  wire  [15:0]                   pipe_rx_bitslip_ack,
`endif

  // Status/Interrupt Outputs
  output logic                          p0_fault_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     p0_fault_addr,

  output logic                          p1_violation_irq,
  output logic [AXI_ADDR_WIDTH-1:0]     p1_violation_addr,

  output logic [3:0]                    spdm_state_out,
  output logic                          spdm_session_active
);

  import capcxl_pkg::*;

  //==========================================================================
  // Internal wires for ports not exposed at module boundary
  //==========================================================================
  // refclk4 and nInit_done are now module ports (from ia780i_golden_top wrapper)

  //==========================================================================
  // CXL IP output signals
  //==========================================================================
  logic ip2hdm_clk, ip2hdm_reset_n;
  logic cxl_warm_rst_n, cxl_cold_rst_n;
  logic pll_lock;

  // HDM AXI-MM Channel 0 (CXL IP -> DDR, Port 0)
  logic                 ip2hdm0_awvalid;
  logic [7:0]           ip2hdm0_awid;
  logic [51:0]          ip2hdm0_awaddr;
  logic [9:0]           ip2hdm0_awlen;
  logic [3:0]           ip2hdm0_awregion;
  logic                 ip2hdm0_awuser;
  logic [2:0]           ip2hdm0_awsize;
  logic [1:0]           ip2hdm0_awburst;
  logic [2:0]           ip2hdm0_awprot;
  logic [3:0]           ip2hdm0_awqos;
  logic [3:0]           ip2hdm0_awcache;
  logic [1:0]           ip2hdm0_awlock;
  logic                 hdm2ip0_awready;
  logic                 ip2hdm0_wvalid;
  logic [511:0]         ip2hdm0_wdata;
  logic [63:0]          ip2hdm0_wstrb;
  logic                 ip2hdm0_wlast;
  logic                 ip2hdm0_wuser;
  logic                 hdm2ip0_wready;
  logic                 hdm2ip0_bvalid;
  logic [7:0]           hdm2ip0_bid;
  logic                 hdm2ip0_buser;
  logic [1:0]           hdm2ip0_bresp;
  logic                 ip2hdm0_bready;
  logic                 ip2hdm0_arvalid;
  logic [7:0]           ip2hdm0_arid;
  logic [51:0]          ip2hdm0_araddr;
  logic [9:0]           ip2hdm0_arlen;
  logic [3:0]           ip2hdm0_arregion;
  logic                 ip2hdm0_aruser;
  logic [2:0]           ip2hdm0_arsize;
  logic [1:0]           ip2hdm0_arburst;
  logic [2:0]           ip2hdm0_arprot;
  logic [3:0]           ip2hdm0_arqos;
  logic [3:0]           ip2hdm0_arcache;
  logic [1:0]           ip2hdm0_arlock;
  logic                 hdm2ip0_arready;
  logic                 hdm2ip0_rvalid;
  logic                 hdm2ip0_rlast;
  logic [7:0]           hdm2ip0_rid;
  logic [511:0]         hdm2ip0_rdata;
  logic                 hdm2ip0_ruser;
  logic [1:0]           hdm2ip0_rresp;
  logic                 ip2hdm0_rready;

  // HDM AXI-MM Channel 1 (CXL IP -> DDR, Port 1)
  logic                 ip2hdm1_awvalid;
  logic [7:0]           ip2hdm1_awid;
  logic [51:0]          ip2hdm1_awaddr;
  logic [9:0]           ip2hdm1_awlen;
  logic [3:0]           ip2hdm1_awregion;
  logic                 ip2hdm1_awuser;
  logic [2:0]           ip2hdm1_awsize;
  logic [1:0]           ip2hdm1_awburst;
  logic [2:0]           ip2hdm1_awprot;
  logic [3:0]           ip2hdm1_awqos;
  logic [3:0]           ip2hdm1_awcache;
  logic [1:0]           ip2hdm1_awlock;
  logic                 hdm2ip1_awready;
  logic                 ip2hdm1_wvalid;
  logic [511:0]         ip2hdm1_wdata;
  logic [63:0]          ip2hdm1_wstrb;
  logic                 ip2hdm1_wlast;
  logic                 ip2hdm1_wuser;
  logic                 hdm2ip1_wready;
  logic                 hdm2ip1_bvalid;
  logic [7:0]           hdm2ip1_bid;
  logic                 hdm2ip1_buser;
  logic [1:0]           hdm2ip1_bresp;
  logic                 ip2hdm1_bready;
  logic                 ip2hdm1_arvalid;
  logic [7:0]           ip2hdm1_arid;
  logic [51:0]          ip2hdm1_araddr;
  logic [9:0]           ip2hdm1_arlen;
  logic [3:0]           ip2hdm1_arregion;
  logic                 ip2hdm1_aruser;
  logic [2:0]           ip2hdm1_arsize;
  logic [1:0]           ip2hdm1_arburst;
  logic [2:0]           ip2hdm1_arprot;
  logic [3:0]           ip2hdm1_arqos;
  logic [3:0]           ip2hdm1_arcache;
  logic [1:0]           ip2hdm1_arlock;
  logic                 hdm2ip1_arready;
  logic                 hdm2ip1_rvalid;
  logic                 hdm2ip1_rlast;
  logic [7:0]           hdm2ip1_rid;
  logic [511:0]         hdm2ip1_rdata;
  logic                 hdm2ip1_ruser;
  logic [1:0]           hdm2ip1_rresp;
  logic                 ip2hdm1_rready;

  // CSR AVMM (CXL IP -> SPDM Engine)
  logic                 ip2csr_avmm_clk, ip2csr_avmm_rstn;
  logic [21:0]          ip2csr_avmm_address;
  logic                 ip2csr_avmm_read, ip2csr_avmm_write;
  logic [63:0]          ip2csr_avmm_writedata;
  logic                 ip2csr_avmm_poison;
  logic [7:0]           ip2csr_avmm_byteenable;
  logic [63:0]          csr2ip_avmm_readdata;
  logic                 csr2ip_avmm_readdatavalid;
  logic                 csr2ip_avmm_waitrequest;

  // CAFU AVMM (CXL IP -> CEU MMIO doorbell)
  logic                 ip2cafu_avmm_clk, ip2cafu_avmm_rstn;
  logic [21:0]          ip2cafu_avmm_address;
  logic                 ip2cafu_avmm_read, ip2cafu_avmm_write;
  logic [63:0]          ip2cafu_avmm_writedata;
  logic                 ip2cafu_avmm_poison;
  logic [7:0]           ip2cafu_avmm_byteenable;
  logic                 ip2cafu_avmm_burstcount;
  logic [63:0]          cafu2ip_avmm_readdata;
  logic                 cafu2ip_avmm_readdatavalid;
  logic                 cafu2ip_avmm_waitrequest;

  // Configuration interface
  logic [95:0]          cafu2ip_csr0_cfg_if;
  logic [5:0]           ip2cafu_csr0_cfg_if;

  // PF status
  logic [2:0]           pf0_max_payload_size, pf1_max_payload_size;
  logic                 pf0_bus_master_en, pf1_bus_master_en;
  logic                 pf0_msix_enable, pf1_msix_enable;

  // Quiesce
  logic                 ip2cafu_quiesce_req;
  logic                 cafu2ip_quiesce_ack;

  // Device serial number
  logic [63:0]          dev_serial_num;
  logic                 dev_serial_num_valid;

  // Memory size reporting to CXL IP
  logic [63:0]          mc2ip_memsize;
  logic [4:0]           mc2ip_0_sr_status, mc2ip_1_sr_status;

  //==========================================================================
  // Port 0/1 AXI-MM signals (width-adapted from CXL IP HDM outputs)
  //==========================================================================

  // Port 0 (x8) - Type 2 Accelerator
  logic [AXI_ADDR_WIDTH-1:0]  port0_awaddr;
  logic [7:0]                 port0_awlen;
  logic [2:0]                 port0_awsize;
  logic [AXI_ID_WIDTH-1:0]    port0_awid;
  logic                       port0_awvalid;
  logic                       port0_awready;

  logic [AXI_ADDR_WIDTH-1:0]  port0_araddr;
  logic [7:0]                 port0_arlen;
  logic [2:0]                 port0_arsize;
  logic [AXI_ID_WIDTH-1:0]    port0_arid;
  logic                       port0_arvalid;
  logic                       port0_arready;

  logic [AXI_DATA_WIDTH-1:0]  port0_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] port0_wstrb;
  logic                       port0_wvalid;
  logic                       port0_wready;

  logic [AXI_DATA_WIDTH-1:0]  port0_rdata;
  logic [1:0]                 port0_rresp;
  logic                       port0_rvalid;
  logic                       port0_rready;

  logic [1:0]                 port0_bresp;
  logic                       port0_bvalid;
  logic                       port0_bready;

  // Port 1 (x8) - Type 3 Memory Expander
  logic [AXI_ADDR_WIDTH-1:0]  port1_awaddr;
  logic [7:0]                 port1_awlen;
  logic [2:0]                 port1_awsize;
  logic [AXI_ID_WIDTH-1:0]    port1_awid;
  logic                       port1_awvalid;
  logic                       port1_awready;

  logic [AXI_ADDR_WIDTH-1:0]  port1_araddr;
  logic [7:0]                 port1_arlen;
  logic [2:0]                 port1_arsize;
  logic [AXI_ID_WIDTH-1:0]    port1_arid;
  logic                       port1_arvalid;
  logic                       port1_arready;

  logic [AXI_DATA_WIDTH-1:0]  port1_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] port1_wstrb;
  logic                       port1_wvalid;
  logic                       port1_wready;

  logic [AXI_DATA_WIDTH-1:0]  port1_rdata;
  logic [1:0]                 port1_rresp;
  logic                       port1_rvalid;
  logic                       port1_rready;

  logic [1:0]                 port1_bresp;
  logic                       port1_bvalid;
  logic                       port1_bready;

  //==========================================================================
  // Tie-off defaults
  //==========================================================================
  assign dev_serial_num       = 64'hCAFC_CA10_0001_0001;
  assign dev_serial_num_valid = 1'b1;
  assign mc2ip_memsize        = 64'h0000_0002_0000_0000; // 8 GB (2 x 4 GB DDR)
  assign mc2ip_0_sr_status    = 5'b11110;                // Memory ready
  assign mc2ip_1_sr_status    = 5'b11110;                // Memory ready
  assign cafu2ip_quiesce_ack  = ip2cafu_quiesce_req;     // Immediate ack
  assign cafu2ip_csr0_cfg_if  = '0;

  //==========================================================================
  // Intel CXL R-tile IP Instantiation
  //==========================================================================
  intel_rtile_cxl_top_cxltyp2_ed u_cxl_ip (
    // Clocks and resets
    .refclk0                           (refclk0),
    .refclk1                           (refclk1),
    .refclk4                           (refclk4),
    .resetn                            (pin_perst_n),
    .nInit_done                        (nInit_done),
    .pll_lock_o                        (pll_lock),
    .usr2ip_qos_devload                (2'b00),

    // Application clock/reset outputs
    .ip2hdm_clk                        (ip2hdm_clk),
    .ip2hdm_reset_n                    (ip2hdm_reset_n),
    .cxl_warm_rst_n                    (cxl_warm_rst_n),
    .cxl_cold_rst_n                    (cxl_cold_rst_n),

    // Memory size
    .mc2ip_memsize                     (mc2ip_memsize),
    .mc2ip_0_sr_status                 (mc2ip_0_sr_status),

    // CXL serial interface (x16)
    .cxl_rx_p                          (cxl_rx_p),
    .cxl_rx_n                          (cxl_rx_n),
    .cxl_tx_p                          (cxl_tx_p),
    .cxl_tx_n                          (cxl_tx_n),

    // Quiesce
    .ip2cafu_quiesce_req               (ip2cafu_quiesce_req),
    .cafu2ip_quiesce_ack               (cafu2ip_quiesce_ack),

    // --- CAFU AXI-MM (device-to-host, tied off for now) ---
    .cafu2ip_aximm0_awid               (12'b0),
    .cafu2ip_aximm0_awaddr             (64'b0),
    .cafu2ip_aximm0_awlen              (10'b0),
    .cafu2ip_aximm0_awsize             (3'b0),
    .cafu2ip_aximm0_awburst            (2'b0),
    .cafu2ip_aximm0_awprot             (3'b0),
    .cafu2ip_aximm0_awqos              (4'b0),
    .cafu2ip_aximm0_awuser             (7'b0),
    .cafu2ip_aximm0_awvalid            (1'b0),
    .cafu2ip_aximm0_awcache            (4'b0),
    .cafu2ip_aximm0_awlock             (2'b0),
    .cafu2ip_aximm0_awregion           (4'b0),
    .cafu2ip_aximm0_awatop             (6'b0),
    .ip2cafu_aximm0_awready            (),
    .cafu2ip_aximm0_wdata              (512'b0),
    .cafu2ip_aximm0_wstrb              (64'b0),
    .cafu2ip_aximm0_wlast              (1'b0),
    .cafu2ip_aximm0_wuser              (1'b0),
    .cafu2ip_aximm0_wvalid             (1'b0),
    .ip2cafu_aximm0_wready             (),
    .ip2cafu_aximm0_bid                (),
    .ip2cafu_aximm0_bresp              (),
    .ip2cafu_aximm0_buser              (),
    .ip2cafu_aximm0_bvalid             (),
    .cafu2ip_aximm0_bready             (1'b1),
    .cafu2ip_aximm0_arid               (12'b0),
    .cafu2ip_aximm0_araddr             (64'b0),
    .cafu2ip_aximm0_arlen              (10'b0),
    .cafu2ip_aximm0_arsize             (3'b0),
    .cafu2ip_aximm0_arburst            (2'b0),
    .cafu2ip_aximm0_arprot             (3'b0),
    .cafu2ip_aximm0_arqos              (4'b0),
    .cafu2ip_aximm0_aruser             (6'b0),
    .cafu2ip_aximm0_arvalid            (1'b0),
    .cafu2ip_aximm0_arcache            (4'b0),
    .cafu2ip_aximm0_arlock             (2'b0),
    .cafu2ip_aximm0_arregion           (4'b0),
    .ip2cafu_aximm0_arready            (),
    .ip2cafu_aximm0_rid                (),
    .ip2cafu_aximm0_rdata              (),
    .ip2cafu_aximm0_rresp              (),
    .ip2cafu_aximm0_rlast              (),
    .ip2cafu_aximm0_ruser              (),
    .ip2cafu_aximm0_rvalid             (),
    .cafu2ip_aximm0_rready             (1'b1),

    // CAFU AXI-MM ch1 (tied off)
    .cafu2ip_aximm1_awid               (12'b0),
    .cafu2ip_aximm1_awaddr             (64'b0),
    .cafu2ip_aximm1_awlen              (10'b0),
    .cafu2ip_aximm1_awsize             (3'b0),
    .cafu2ip_aximm1_awburst            (2'b0),
    .cafu2ip_aximm1_awprot             (3'b0),
    .cafu2ip_aximm1_awqos              (4'b0),
    .cafu2ip_aximm1_awuser             (7'b0),
    .cafu2ip_aximm1_awvalid            (1'b0),
    .cafu2ip_aximm1_awcache            (4'b0),
    .cafu2ip_aximm1_awlock             (2'b0),
    .cafu2ip_aximm1_awregion           (4'b0),
    .cafu2ip_aximm1_awatop             (6'b0),
    .ip2cafu_aximm1_awready            (),
    .cafu2ip_aximm1_wdata              (512'b0),
    .cafu2ip_aximm1_wstrb              (64'b0),
    .cafu2ip_aximm1_wlast              (1'b0),
    .cafu2ip_aximm1_wuser              (1'b0),
    .cafu2ip_aximm1_wvalid             (1'b0),
    .ip2cafu_aximm1_wready             (),
    .ip2cafu_aximm1_bid                (),
    .ip2cafu_aximm1_bresp              (),
    .ip2cafu_aximm1_buser              (),
    .ip2cafu_aximm1_bvalid             (),
    .cafu2ip_aximm1_bready             (1'b1),
    .cafu2ip_aximm1_arid               (12'b0),
    .cafu2ip_aximm1_araddr             (64'b0),
    .cafu2ip_aximm1_arlen              (10'b0),
    .cafu2ip_aximm1_arsize             (3'b0),
    .cafu2ip_aximm1_arburst            (2'b0),
    .cafu2ip_aximm1_arprot             (3'b0),
    .cafu2ip_aximm1_arqos              (4'b0),
    .cafu2ip_aximm1_aruser             (6'b0),
    .cafu2ip_aximm1_arvalid            (1'b0),
    .cafu2ip_aximm1_arcache            (4'b0),
    .cafu2ip_aximm1_arlock             (2'b0),
    .cafu2ip_aximm1_arregion           (4'b0),
    .ip2cafu_aximm1_arready            (),
    .ip2cafu_aximm1_rid                (),
    .ip2cafu_aximm1_rdata              (),
    .ip2cafu_aximm1_rresp              (),
    .ip2cafu_aximm1_rlast              (),
    .ip2cafu_aximm1_ruser              (),
    .ip2cafu_aximm1_rvalid             (),
    .cafu2ip_aximm1_rready             (1'b1),

    // --- CSR0 configuration interface ---
    .cafu2ip_csr0_cfg_if               (cafu2ip_csr0_cfg_if),
    .ip2cafu_csr0_cfg_if               (ip2cafu_csr0_cfg_if),

    // --- CSR AVMM (routed to SPDM engine) ---
    .ip2csr_avmm_clk                   (ip2csr_avmm_clk),
    .ip2csr_avmm_rstn                  (ip2csr_avmm_rstn),
    .csr2ip_avmm_waitrequest           (csr2ip_avmm_waitrequest),
    .csr2ip_avmm_readdata              (csr2ip_avmm_readdata),
    .csr2ip_avmm_readdatavalid         (csr2ip_avmm_readdatavalid),
    .ip2csr_avmm_writedata             (ip2csr_avmm_writedata),
    .ip2csr_avmm_poison                (ip2csr_avmm_poison),
    .ip2csr_avmm_address               (ip2csr_avmm_address),
    .ip2csr_avmm_write                 (ip2csr_avmm_write),
    .ip2csr_avmm_read                  (ip2csr_avmm_read),
    .ip2csr_avmm_byteenable            (ip2csr_avmm_byteenable),

    // --- CAFU AVMM (routed to CEU MMIO doorbell) ---
    .ip2cafu_avmm_clk                  (ip2cafu_avmm_clk),
    .ip2cafu_avmm_rstn                 (ip2cafu_avmm_rstn),
    .cafu2ip_avmm_waitrequest          (cafu2ip_avmm_waitrequest),
    .cafu2ip_avmm_readdata             (cafu2ip_avmm_readdata),
    .cafu2ip_avmm_readdatavalid        (cafu2ip_avmm_readdatavalid),
    .ip2cafu_avmm_burstcount           (ip2cafu_avmm_burstcount),
    .ip2cafu_avmm_writedata            (ip2cafu_avmm_writedata),
    .ip2cafu_avmm_poison               (ip2cafu_avmm_poison),
    .ip2cafu_avmm_address              (ip2cafu_avmm_address),
    .ip2cafu_avmm_write                (ip2cafu_avmm_write),
    .ip2cafu_avmm_read                 (ip2cafu_avmm_read),
    .ip2cafu_avmm_byteenable           (ip2cafu_avmm_byteenable),

    // CCV AFU config
    .ccv_afu_conf_base_addr_high       (),
    .ccv_afu_conf_base_addr_high_valid (),
    .ccv_afu_conf_base_addr_low        (),
    .ccv_afu_conf_base_addr_low_valid  (),

    // PF configuration
    .pf0_max_payload_size              (pf0_max_payload_size),
    .pf0_max_read_request_size         (),
    .pf0_bus_master_en                 (pf0_bus_master_en),
    .pf0_memory_access_en              (),
    .pf1_max_payload_size              (pf1_max_payload_size),
    .pf1_max_read_request_size         (),
    .pf1_bus_master_en                 (pf1_bus_master_en),
    .pf1_memory_access_en              (),

    // MSI-X
    .pf0_msix_enable                   (pf0_msix_enable),
    .pf0_msix_fn_mask                  (),
    .pf1_msix_enable                   (pf1_msix_enable),
    .pf1_msix_fn_mask                  (),

    // Device serial number
    .dev_serial_num                    (dev_serial_num),
    .dev_serial_num_valid              (dev_serial_num_valid),

    // --- User I/O AVST TX (tied off - not using raw TLP) ---
    .ip2uio_tx_ready                   (),
    .uio2ip_tx_st0_dvalid              (1'b0),
    .uio2ip_tx_st0_sop                 (1'b0),
    .uio2ip_tx_st0_eop                 (1'b0),
    .uio2ip_tx_st0_data                (256'b0),
    .uio2ip_tx_st0_data_parity         (8'b0),
    .uio2ip_tx_st0_hdr                 (128'b0),
    .uio2ip_tx_st0_hdr_parity          (4'b0),
    .uio2ip_tx_st0_hvalid              (1'b0),
    .uio2ip_tx_st0_prefix              (32'b0),
    .uio2ip_tx_st0_prefix_parity       (1'b0),
    .uio2ip_tx_st0_pvalid              (1'b0),
    .uio2ip_tx_st0_empty               (3'b0),
    .uio2ip_tx_st0_misc_parity         (1'b0),
    .uio2ip_tx_st1_dvalid              (1'b0),
    .uio2ip_tx_st1_sop                 (1'b0),
    .uio2ip_tx_st1_eop                 (1'b0),
    .uio2ip_tx_st1_data                (256'b0),
    .uio2ip_tx_st1_data_parity         (8'b0),
    .uio2ip_tx_st1_hdr                 (128'b0),
    .uio2ip_tx_st1_hdr_parity          (4'b0),
    .uio2ip_tx_st1_hvalid              (1'b0),
    .uio2ip_tx_st1_prefix              (32'b0),
    .uio2ip_tx_st1_prefix_parity       (1'b0),
    .uio2ip_tx_st1_pvalid              (1'b0),
    .uio2ip_tx_st1_empty               (3'b0),
    .uio2ip_tx_st1_misc_parity         (1'b0),
    .uio2ip_tx_st2_dvalid              (1'b0),
    .uio2ip_tx_st2_sop                 (1'b0),
    .uio2ip_tx_st2_eop                 (1'b0),
    .uio2ip_tx_st2_data                (256'b0),
    .uio2ip_tx_st2_data_parity         (8'b0),
    .uio2ip_tx_st2_hdr                 (128'b0),
    .uio2ip_tx_st2_hdr_parity          (4'b0),
    .uio2ip_tx_st2_hvalid              (1'b0),
    .uio2ip_tx_st2_prefix              (32'b0),
    .uio2ip_tx_st2_prefix_parity       (1'b0),
    .uio2ip_tx_st2_pvalid              (1'b0),
    .uio2ip_tx_st2_empty               (3'b0),
    .uio2ip_tx_st2_misc_parity         (1'b0),
    .uio2ip_tx_st3_dvalid              (1'b0),
    .uio2ip_tx_st3_sop                 (1'b0),
    .uio2ip_tx_st3_eop                 (1'b0),
    .uio2ip_tx_st3_data                (256'b0),
    .uio2ip_tx_st3_data_parity         (8'b0),
    .uio2ip_tx_st3_hdr                 (128'b0),
    .uio2ip_tx_st3_hdr_parity          (4'b0),
    .uio2ip_tx_st3_hvalid              (1'b0),
    .uio2ip_tx_st3_prefix              (32'b0),
    .uio2ip_tx_st3_prefix_parity       (1'b0),
    .uio2ip_tx_st3_pvalid              (1'b0),
    .uio2ip_tx_st3_empty               (3'b0),
    .uio2ip_tx_st3_misc_parity         (1'b0),

    // TX credit signals
    .ip2uio_tx_st_Hcrdt_update         (),
    .ip2uio_tx_st_Hcrdt_update_cnt     (),
    .ip2uio_tx_st_Hcrdt_init           (),
    .uio2ip_tx_st_Hcrdt_init_ack       (3'b0),
    .ip2uio_tx_st_Dcrdt_update         (),
    .ip2uio_tx_st_Dcrdt_update_cnt     (),
    .ip2uio_tx_st_Dcrdt_init           (),
    .uio2ip_tx_st_Dcrdt_init_ack       (3'b0),

    // RX AVST (unconnected outputs)
    .ip2uio_rx_st0_dvalid              (),
    .ip2uio_rx_st0_sop                 (),
    .ip2uio_rx_st0_eop                 (),
    .ip2uio_rx_st0_passthrough         (),
    .ip2uio_rx_st0_data                (),
    .ip2uio_rx_st0_data_parity         (),
    .ip2uio_rx_st0_hdr                 (),
    .ip2uio_rx_st0_hdr_parity          (),
    .ip2uio_rx_st0_hvalid              (),
    .ip2uio_rx_st0_prefix              (),
    .ip2uio_rx_st0_prefix_parity       (),
    .ip2uio_rx_st0_pvalid              (),
    .ip2uio_rx_st0_bar                 (),
    .ip2uio_rx_st0_pfnum               (),
    .ip2uio_rx_st0_misc_parity         (),
    .ip2uio_rx_st0_empty               (),
    .ip2uio_rx_st1_dvalid              (),
    .ip2uio_rx_st1_sop                 (),
    .ip2uio_rx_st1_eop                 (),
    .ip2uio_rx_st1_passthrough         (),
    .ip2uio_rx_st1_data                (),
    .ip2uio_rx_st1_data_parity         (),
    .ip2uio_rx_st1_hdr                 (),
    .ip2uio_rx_st1_hdr_parity          (),
    .ip2uio_rx_st1_hvalid              (),
    .ip2uio_rx_st1_prefix              (),
    .ip2uio_rx_st1_prefix_parity       (),
    .ip2uio_rx_st1_pvalid              (),
    .ip2uio_rx_st1_bar                 (),
    .ip2uio_rx_st1_pfnum               (),
    .ip2uio_rx_st1_misc_parity         (),
    .ip2uio_rx_st1_empty               (),
    .ip2uio_rx_st2_dvalid              (),
    .ip2uio_rx_st2_sop                 (),
    .ip2uio_rx_st2_eop                 (),
    .ip2uio_rx_st2_passthrough         (),
    .ip2uio_rx_st2_data                (),
    .ip2uio_rx_st2_data_parity         (),
    .ip2uio_rx_st2_hdr                 (),
    .ip2uio_rx_st2_hdr_parity          (),
    .ip2uio_rx_st2_hvalid              (),
    .ip2uio_rx_st2_prefix              (),
    .ip2uio_rx_st2_prefix_parity       (),
    .ip2uio_rx_st2_pvalid              (),
    .ip2uio_rx_st2_bar                 (),
    .ip2uio_rx_st2_pfnum               (),
    .ip2uio_rx_st2_misc_parity         (),
    .ip2uio_rx_st2_empty               (),
    .ip2uio_rx_st3_dvalid              (),
    .ip2uio_rx_st3_sop                 (),
    .ip2uio_rx_st3_eop                 (),
    .ip2uio_rx_st3_passthrough         (),
    .ip2uio_rx_st3_data                (),
    .ip2uio_rx_st3_data_parity         (),
    .ip2uio_rx_st3_hdr                 (),
    .ip2uio_rx_st3_hdr_parity          (),
    .ip2uio_rx_st3_hvalid              (),
    .ip2uio_rx_st3_prefix              (),
    .ip2uio_rx_st3_prefix_parity       (),
    .ip2uio_rx_st3_pvalid              (),
    .ip2uio_rx_st3_bar                 (),
    .ip2uio_rx_st3_pfnum               (),
    .ip2uio_rx_st3_misc_parity         (),
    .ip2uio_rx_st3_empty               (),

    // RX credit signals
    .uio2ip_rx_st_Hcrdt_update         (3'b0),
    .uio2ip_rx_st_Hcrdt_update_cnt     (6'b0),
    .uio2ip_rx_st_Hcrdt_init           (3'b0),
    .ip2uio_rx_st_Hcrdt_init_ack       (),
    .uio2ip_rx_st_Dcrdt_update         (3'b0),
    .uio2ip_rx_st_Dcrdt_update_cnt     (12'b0),
    .uio2ip_rx_st_Dcrdt_init           (3'b0),
    .ip2uio_rx_st_Dcrdt_init_ack       (),

    // Bus/device numbers
    .ip2uio_bus_number                 (),
    .ip2uio_device_number              (),

    // AXI-ST (tied off)
    .ip2cafu_axistd0_tvalid            (),
    .ip2cafu_axistd0_tdata             (),
    .ip2cafu_axistd0_tstrb             (),
    .ip2cafu_axistd0_tdest             (),
    .ip2cafu_axistd0_tkeep             (),
    .ip2cafu_axistd0_tlast             (),
    .ip2cafu_axistd0_tid               (),
    .ip2cafu_axistd0_tuser             (),
    .cafu2ip_axistd0_tready            (1'b1),
    .ip2cafu_axisth0_tvalid            (),
    .ip2cafu_axisth0_tdata             (),
    .ip2cafu_axisth0_tstrb             (),
    .ip2cafu_axisth0_tdest             (),
    .ip2cafu_axisth0_tkeep             (),
    .ip2cafu_axisth0_tlast             (),
    .ip2cafu_axisth0_tid               (),
    .ip2cafu_axisth0_tuser             (),
    .cafu2ip_axisth0_tready            (1'b1),
    // axistd1/axisth1 removed - not present in regenerated IP

    // CXL reset
    .usr2ip_cxlreset_initiate          (1'b0),
    .ip2usr_cxlreset_req               (),
    .usr2ip_cxlreset_ack               (1'b0),
    .ip2usr_cxlreset_error             (),
    .ip2usr_cxlreset_complete          (),

    // Error interface (tied off)
    .usr2ip_app_err_valid              (1'b0),
    .usr2ip_app_err_hdr                (32'b0),
    .usr2ip_app_err_info               (14'b0),
    .usr2ip_app_err_func_num           (3'b0),
    .ip2usr_app_err_ready              (),
    .ip2usr_aermsg_correctable_valid   (),
    .ip2usr_aermsg_uncorrectable_valid (),
    .ip2usr_aermsg_res                 (),
    .ip2usr_aermsg_bts                 (),
    .ip2usr_aermsg_bds                 (),
    .ip2usr_aermsg_rrs                 (),
    .ip2usr_aermsg_rtts                (),
    .ip2usr_aermsg_anes                (),
    .ip2usr_aermsg_cies                (),
    .ip2usr_aermsg_hlos                (),
    .ip2usr_aermsg_fmt                 (),
    .ip2usr_aermsg_type                (),
    .ip2usr_aermsg_tc                  (),
    .ip2usr_aermsg_ido                 (),
    .ip2usr_aermsg_th                  (),
    .ip2usr_aermsg_td                  (),
    .ip2usr_aermsg_ep                  (),
    .ip2usr_aermsg_ro                  (),
    .ip2usr_aermsg_ns                  (),
    .ip2usr_aermsg_at                  (),
    .ip2usr_aermsg_length              (),
    .ip2usr_aermsg_header              (),
    .ip2usr_aermsg_und                 (),
    .ip2usr_aermsg_anf                 (),
    .ip2usr_aermsg_dlpes               (),
    .ip2usr_aermsg_sdes                (),
    .ip2usr_aermsg_fep                 (),
    .ip2usr_aermsg_pts                 (),
    .ip2usr_aermsg_fcpes               (),
    .ip2usr_aermsg_cts                 (),
    .ip2usr_aermsg_cas                 (),
    .ip2usr_aermsg_ucs                 (),
    .ip2usr_aermsg_ros                 (),
    .ip2usr_aermsg_mts                 (),
    .ip2usr_aermsg_uies                (),
    .ip2usr_aermsg_mbts                (),
    .ip2usr_aermsg_aebs                (),
    .ip2usr_aermsg_tpbes               (),
    .ip2usr_aermsg_ees                 (),
    .ip2usr_aermsg_ures                (),
    .ip2usr_aermsg_avs                 (),
    .ip2usr_serr_out                   (),

    // Debug interface (tied off)
    .ip2usr_debug_waitrequest          (),
    .ip2usr_debug_readdata             (),
    .ip2usr_debug_readdatavalid        (),
    .usr2ip_debug_writedata            (32'b0),
    .usr2ip_debug_address              (32'b0),
    .usr2ip_debug_write                (1'b0),
    .usr2ip_debug_read                 (1'b0),
    .usr2ip_debug_byteenable           (4'b0),

    // --- HDM AXI-MM Channel 0 (Port 0 - Type 2 Accelerator) ---
    .ip2hdm_aximm0_awvalid             (ip2hdm0_awvalid),
    .ip2hdm_aximm0_awid                (ip2hdm0_awid),
    .ip2hdm_aximm0_awaddr              (ip2hdm0_awaddr),
    .ip2hdm_aximm0_awlen               (ip2hdm0_awlen),
    .ip2hdm_aximm0_awregion            (ip2hdm0_awregion),
    .ip2hdm_aximm0_awuser              (ip2hdm0_awuser),
    .ip2hdm_aximm0_awsize              (ip2hdm0_awsize),
    .ip2hdm_aximm0_awburst             (ip2hdm0_awburst),
    .ip2hdm_aximm0_awprot              (ip2hdm0_awprot),
    .ip2hdm_aximm0_awqos               (ip2hdm0_awqos),
    .ip2hdm_aximm0_awcache             (ip2hdm0_awcache),
    .ip2hdm_aximm0_awlock              (ip2hdm0_awlock),
    .hdm2ip_aximm0_awready             (hdm2ip0_awready),
    .ip2hdm_aximm0_wvalid              (ip2hdm0_wvalid),
    .ip2hdm_aximm0_wdata               (ip2hdm0_wdata),
    .ip2hdm_aximm0_wstrb               (ip2hdm0_wstrb),
    .ip2hdm_aximm0_wlast               (ip2hdm0_wlast),
    .ip2hdm_aximm0_wuser               (ip2hdm0_wuser),
    .hdm2ip_aximm0_wready              (hdm2ip0_wready),
    .hdm2ip_aximm0_bvalid              (hdm2ip0_bvalid),
    .hdm2ip_aximm0_bid                 (hdm2ip0_bid),
    .hdm2ip_aximm0_buser               (hdm2ip0_buser),
    .hdm2ip_aximm0_bresp               (hdm2ip0_bresp),
    .ip2hdm_aximm0_bready              (ip2hdm0_bready),
    .ip2hdm_aximm0_arvalid             (ip2hdm0_arvalid),
    .ip2hdm_aximm0_arid                (ip2hdm0_arid),
    .ip2hdm_aximm0_araddr              (ip2hdm0_araddr),
    .ip2hdm_aximm0_arlen               (ip2hdm0_arlen),
    .ip2hdm_aximm0_arregion            (ip2hdm0_arregion),
    .ip2hdm_aximm0_aruser              (ip2hdm0_aruser),
    .ip2hdm_aximm0_arsize              (ip2hdm0_arsize),
    .ip2hdm_aximm0_arburst             (ip2hdm0_arburst),
    .ip2hdm_aximm0_arprot              (ip2hdm0_arprot),
    .ip2hdm_aximm0_arqos               (ip2hdm0_arqos),
    .ip2hdm_aximm0_arcache             (ip2hdm0_arcache),
    .ip2hdm_aximm0_arlock              (ip2hdm0_arlock),
    .hdm2ip_aximm0_arready             (hdm2ip0_arready),
    .hdm2ip_aximm0_rvalid              (hdm2ip0_rvalid),
    .hdm2ip_aximm0_rlast               (hdm2ip0_rlast),
    .hdm2ip_aximm0_rid                 (hdm2ip0_rid),
    .hdm2ip_aximm0_rdata               (hdm2ip0_rdata),
    .hdm2ip_aximm0_ruser               (hdm2ip0_ruser),
    .hdm2ip_aximm0_rresp               (hdm2ip0_rresp),
    .ip2hdm_aximm0_rready              (ip2hdm0_rready),

    // --- HDM AXI-MM Channel 1 (Port 1 - Type 3 Device) ---

    // GPF Phase 2
    .ip2usr_gpf_ph2_req_o              (),
    .usr2ip_gpf_ph2_ack_i              (1'b0),

    // Cache eviction policy
    .usr2ip_cache_evict_policy         (2'b00),

    // --- PIPE mode PHY interface (16 lanes) ---
    // In simulation (CXL_SIM), these connect to the PIPE BFM.
    // In synthesis, the R-tile PHY handles them internally.
`ifdef CXL_SIM
    .phy_sys_ial_0__pipe_Reset_l       (pipe_reset_l[0]),
    .phy_sys_ial_1__pipe_Reset_l       (pipe_reset_l[1]),
    .phy_sys_ial_2__pipe_Reset_l       (pipe_reset_l[2]),
    .phy_sys_ial_3__pipe_Reset_l       (pipe_reset_l[3]),
    .phy_sys_ial_4__pipe_Reset_l       (pipe_reset_l[4]),
    .phy_sys_ial_5__pipe_Reset_l       (pipe_reset_l[5]),
    .phy_sys_ial_6__pipe_Reset_l       (pipe_reset_l[6]),
    .phy_sys_ial_7__pipe_Reset_l       (pipe_reset_l[7]),
    .phy_sys_ial_8__pipe_Reset_l       (pipe_reset_l[8]),
    .phy_sys_ial_9__pipe_Reset_l       (pipe_reset_l[9]),
    .phy_sys_ial_10__pipe_Reset_l      (pipe_reset_l[10]),
    .phy_sys_ial_11__pipe_Reset_l      (pipe_reset_l[11]),
    .phy_sys_ial_12__pipe_Reset_l      (pipe_reset_l[12]),
    .phy_sys_ial_13__pipe_Reset_l      (pipe_reset_l[13]),
    .phy_sys_ial_14__pipe_Reset_l      (pipe_reset_l[14]),
    .phy_sys_ial_15__pipe_Reset_l      (pipe_reset_l[15]),
    // Lane 0
    .o_phy_0_pipe_TxDataValid          (pipe_tx_data_valid[0]),
    .o_phy_0_pipe_TxData               (pipe_tx_data[39:0]),
    .o_phy_0_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[0]),
    .o_phy_0_pipe_TxElecIdle           (pipe_tx_elec_idle[3:0]),
    .o_phy_0_pipe_PowerDown            (pipe_power_down[3:0]),
    .o_phy_0_pipe_Rate                 (pipe_rate[2:0]),
    .o_phy_0_pipe_PclkChangeAck        (pipe_pclk_change_ack[0]),
    .o_phy_0_pipe_PCLKRate             (pipe_pclk_rate[2:0]),
    .o_phy_0_pipe_Width                (pipe_width[1:0]),
    .o_phy_0_pipe_PCLK                 (pipe_pclk[0]),
    .o_phy_0_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[0]),
    .o_phy_0_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[0]),
    .o_phy_0_pipe_srisenable           (pipe_srisenable[0]),
    .o_phy_0_pipe_RxStandby            (pipe_rx_standby[0]),
    .o_phy_0_pipe_RxTermination        (pipe_rx_termination[0]),
    .o_phy_0_pipe_RxWidth              (pipe_rx_width[1:0]),
    .o_phy_0_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[7:0]),
    .o_phy_0_pipe_rxbitslip_req        (pipe_rxbitslip_req[0]),
    .o_phy_0_pipe_rxbitslip_va         (pipe_rxbitslip_va[4:0]),
    .i_phy_0_pipe_RxClk                (pipe_rx_clk[0]),
    .i_phy_0_pipe_RxValid              (pipe_rx_valid[0]),
    .i_phy_0_pipe_RxData               (pipe_rx_data[39:0]),
    .i_phy_0_pipe_RxElecIdle           (pipe_rx_elec_idle[0]),
    .i_phy_0_pipe_RxStatus             (pipe_rx_status[2:0]),
    .i_phy_0_pipe_RxStandbyStatus      (pipe_rx_standby_status[0]),
    .i_phy_0_pipe_PhyStatus            (pipe_phy_status[0]),
    .i_phy_0_pipe_PclkChangeOk         (pipe_pclk_change_ok[0]),
    .i_phy_0_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[7:0]),
    .i_phy_0_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[0]),
    // Lane 1
    .o_phy_1_pipe_TxDataValid          (pipe_tx_data_valid[1]),
    .o_phy_1_pipe_TxData               (pipe_tx_data[79:40]),
    .o_phy_1_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[1]),
    .o_phy_1_pipe_TxElecIdle           (pipe_tx_elec_idle[7:4]),
    .o_phy_1_pipe_PowerDown            (pipe_power_down[7:4]),
    .o_phy_1_pipe_Rate                 (pipe_rate[5:3]),
    .o_phy_1_pipe_PclkChangeAck        (pipe_pclk_change_ack[1]),
    .o_phy_1_pipe_PCLKRate             (pipe_pclk_rate[5:3]),
    .o_phy_1_pipe_Width                (pipe_width[3:2]),
    .o_phy_1_pipe_PCLK                 (pipe_pclk[1]),
    .o_phy_1_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[1]),
    .o_phy_1_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[1]),
    .o_phy_1_pipe_srisenable           (pipe_srisenable[1]),
    .o_phy_1_pipe_RxStandby            (pipe_rx_standby[1]),
    .o_phy_1_pipe_RxTermination        (pipe_rx_termination[1]),
    .o_phy_1_pipe_RxWidth              (pipe_rx_width[3:2]),
    .o_phy_1_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[15:8]),
    .o_phy_1_pipe_rxbitslip_req        (pipe_rxbitslip_req[1]),
    .o_phy_1_pipe_rxbitslip_va         (pipe_rxbitslip_va[9:5]),
    .i_phy_1_pipe_RxClk                (pipe_rx_clk[1]),
    .i_phy_1_pipe_RxValid              (pipe_rx_valid[1]),
    .i_phy_1_pipe_RxData               (pipe_rx_data[79:40]),
    .i_phy_1_pipe_RxElecIdle           (pipe_rx_elec_idle[1]),
    .i_phy_1_pipe_RxStatus             (pipe_rx_status[5:3]),
    .i_phy_1_pipe_RxStandbyStatus      (pipe_rx_standby_status[1]),
    .i_phy_1_pipe_PhyStatus            (pipe_phy_status[1]),
    .i_phy_1_pipe_PclkChangeOk         (pipe_pclk_change_ok[1]),
    .i_phy_1_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[15:8]),
    .i_phy_1_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[1]),
    // Lane 2
    .o_phy_2_pipe_TxDataValid          (pipe_tx_data_valid[2]),
    .o_phy_2_pipe_TxData               (pipe_tx_data[119:80]),
    .o_phy_2_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[2]),
    .o_phy_2_pipe_TxElecIdle           (pipe_tx_elec_idle[11:8]),
    .o_phy_2_pipe_PowerDown            (pipe_power_down[11:8]),
    .o_phy_2_pipe_Rate                 (pipe_rate[8:6]),
    .o_phy_2_pipe_PclkChangeAck        (pipe_pclk_change_ack[2]),
    .o_phy_2_pipe_PCLKRate             (pipe_pclk_rate[8:6]),
    .o_phy_2_pipe_Width                (pipe_width[5:4]),
    .o_phy_2_pipe_PCLK                 (pipe_pclk[2]),
    .o_phy_2_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[2]),
    .o_phy_2_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[2]),
    .o_phy_2_pipe_srisenable           (pipe_srisenable[2]),
    .o_phy_2_pipe_RxStandby            (pipe_rx_standby[2]),
    .o_phy_2_pipe_RxTermination        (pipe_rx_termination[2]),
    .o_phy_2_pipe_RxWidth              (pipe_rx_width[5:4]),
    .o_phy_2_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[23:16]),
    .o_phy_2_pipe_rxbitslip_req        (pipe_rxbitslip_req[2]),
    .o_phy_2_pipe_rxbitslip_va         (pipe_rxbitslip_va[14:10]),
    .i_phy_2_pipe_RxClk                (pipe_rx_clk[2]),
    .i_phy_2_pipe_RxValid              (pipe_rx_valid[2]),
    .i_phy_2_pipe_RxData               (pipe_rx_data[119:80]),
    .i_phy_2_pipe_RxElecIdle           (pipe_rx_elec_idle[2]),
    .i_phy_2_pipe_RxStatus             (pipe_rx_status[8:6]),
    .i_phy_2_pipe_RxStandbyStatus      (pipe_rx_standby_status[2]),
    .i_phy_2_pipe_PhyStatus            (pipe_phy_status[2]),
    .i_phy_2_pipe_PclkChangeOk         (pipe_pclk_change_ok[2]),
    .i_phy_2_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[23:16]),
    .i_phy_2_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[2]),
    // Lane 3
    .o_phy_3_pipe_TxDataValid          (pipe_tx_data_valid[3]),
    .o_phy_3_pipe_TxData               (pipe_tx_data[159:120]),
    .o_phy_3_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[3]),
    .o_phy_3_pipe_TxElecIdle           (pipe_tx_elec_idle[15:12]),
    .o_phy_3_pipe_PowerDown            (pipe_power_down[15:12]),
    .o_phy_3_pipe_Rate                 (pipe_rate[11:9]),
    .o_phy_3_pipe_PclkChangeAck        (pipe_pclk_change_ack[3]),
    .o_phy_3_pipe_PCLKRate             (pipe_pclk_rate[11:9]),
    .o_phy_3_pipe_Width                (pipe_width[7:6]),
    .o_phy_3_pipe_PCLK                 (pipe_pclk[3]),
    .o_phy_3_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[3]),
    .o_phy_3_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[3]),
    .o_phy_3_pipe_srisenable           (pipe_srisenable[3]),
    .o_phy_3_pipe_RxStandby            (pipe_rx_standby[3]),
    .o_phy_3_pipe_RxTermination        (pipe_rx_termination[3]),
    .o_phy_3_pipe_RxWidth              (pipe_rx_width[7:6]),
    .o_phy_3_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[31:24]),
    .o_phy_3_pipe_rxbitslip_req        (pipe_rxbitslip_req[3]),
    .o_phy_3_pipe_rxbitslip_va         (pipe_rxbitslip_va[19:15]),
    .i_phy_3_pipe_RxClk                (pipe_rx_clk[3]),
    .i_phy_3_pipe_RxValid              (pipe_rx_valid[3]),
    .i_phy_3_pipe_RxData               (pipe_rx_data[159:120]),
    .i_phy_3_pipe_RxElecIdle           (pipe_rx_elec_idle[3]),
    .i_phy_3_pipe_RxStatus             (pipe_rx_status[11:9]),
    .i_phy_3_pipe_RxStandbyStatus      (pipe_rx_standby_status[3]),
    .i_phy_3_pipe_PhyStatus            (pipe_phy_status[3]),
    .i_phy_3_pipe_PclkChangeOk         (pipe_pclk_change_ok[3]),
    .i_phy_3_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[31:24]),
    .i_phy_3_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[3]),
    // Lane 4
    .o_phy_4_pipe_TxDataValid          (pipe_tx_data_valid[4]),
    .o_phy_4_pipe_TxData               (pipe_tx_data[199:160]),
    .o_phy_4_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[4]),
    .o_phy_4_pipe_TxElecIdle           (pipe_tx_elec_idle[19:16]),
    .o_phy_4_pipe_PowerDown            (pipe_power_down[19:16]),
    .o_phy_4_pipe_Rate                 (pipe_rate[14:12]),
    .o_phy_4_pipe_PclkChangeAck        (pipe_pclk_change_ack[4]),
    .o_phy_4_pipe_PCLKRate             (pipe_pclk_rate[14:12]),
    .o_phy_4_pipe_Width                (pipe_width[9:8]),
    .o_phy_4_pipe_PCLK                 (pipe_pclk[4]),
    .o_phy_4_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[4]),
    .o_phy_4_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[4]),
    .o_phy_4_pipe_srisenable           (pipe_srisenable[4]),
    .o_phy_4_pipe_RxStandby            (pipe_rx_standby[4]),
    .o_phy_4_pipe_RxTermination        (pipe_rx_termination[4]),
    .o_phy_4_pipe_RxWidth              (pipe_rx_width[9:8]),
    .o_phy_4_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[39:32]),
    .o_phy_4_pipe_rxbitslip_req        (pipe_rxbitslip_req[4]),
    .o_phy_4_pipe_rxbitslip_va         (pipe_rxbitslip_va[24:20]),
    .i_phy_4_pipe_RxClk                (pipe_rx_clk[4]),
    .i_phy_4_pipe_RxValid              (pipe_rx_valid[4]),
    .i_phy_4_pipe_RxData               (pipe_rx_data[199:160]),
    .i_phy_4_pipe_RxElecIdle           (pipe_rx_elec_idle[4]),
    .i_phy_4_pipe_RxStatus             (pipe_rx_status[14:12]),
    .i_phy_4_pipe_RxStandbyStatus      (pipe_rx_standby_status[4]),
    .i_phy_4_pipe_PhyStatus            (pipe_phy_status[4]),
    .i_phy_4_pipe_PclkChangeOk         (pipe_pclk_change_ok[4]),
    .i_phy_4_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[39:32]),
    .i_phy_4_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[4]),
    // Lane 5
    .o_phy_5_pipe_TxDataValid          (pipe_tx_data_valid[5]),
    .o_phy_5_pipe_TxData               (pipe_tx_data[239:200]),
    .o_phy_5_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[5]),
    .o_phy_5_pipe_TxElecIdle           (pipe_tx_elec_idle[23:20]),
    .o_phy_5_pipe_PowerDown            (pipe_power_down[23:20]),
    .o_phy_5_pipe_Rate                 (pipe_rate[17:15]),
    .o_phy_5_pipe_PclkChangeAck        (pipe_pclk_change_ack[5]),
    .o_phy_5_pipe_PCLKRate             (pipe_pclk_rate[17:15]),
    .o_phy_5_pipe_Width                (pipe_width[11:10]),
    .o_phy_5_pipe_PCLK                 (pipe_pclk[5]),
    .o_phy_5_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[5]),
    .o_phy_5_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[5]),
    .o_phy_5_pipe_srisenable           (pipe_srisenable[5]),
    .o_phy_5_pipe_RxStandby            (pipe_rx_standby[5]),
    .o_phy_5_pipe_RxTermination        (pipe_rx_termination[5]),
    .o_phy_5_pipe_RxWidth              (pipe_rx_width[11:10]),
    .o_phy_5_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[47:40]),
    .o_phy_5_pipe_rxbitslip_req        (pipe_rxbitslip_req[5]),
    .o_phy_5_pipe_rxbitslip_va         (pipe_rxbitslip_va[29:25]),
    .i_phy_5_pipe_RxClk                (pipe_rx_clk[5]),
    .i_phy_5_pipe_RxValid              (pipe_rx_valid[5]),
    .i_phy_5_pipe_RxData               (pipe_rx_data[239:200]),
    .i_phy_5_pipe_RxElecIdle           (pipe_rx_elec_idle[5]),
    .i_phy_5_pipe_RxStatus             (pipe_rx_status[17:15]),
    .i_phy_5_pipe_RxStandbyStatus      (pipe_rx_standby_status[5]),
    .i_phy_5_pipe_PhyStatus            (pipe_phy_status[5]),
    .i_phy_5_pipe_PclkChangeOk         (pipe_pclk_change_ok[5]),
    .i_phy_5_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[47:40]),
    .i_phy_5_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[5]),
    // Lane 6
    .o_phy_6_pipe_TxDataValid          (pipe_tx_data_valid[6]),
    .o_phy_6_pipe_TxData               (pipe_tx_data[279:240]),
    .o_phy_6_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[6]),
    .o_phy_6_pipe_TxElecIdle           (pipe_tx_elec_idle[27:24]),
    .o_phy_6_pipe_PowerDown            (pipe_power_down[27:24]),
    .o_phy_6_pipe_Rate                 (pipe_rate[20:18]),
    .o_phy_6_pipe_PclkChangeAck        (pipe_pclk_change_ack[6]),
    .o_phy_6_pipe_PCLKRate             (pipe_pclk_rate[20:18]),
    .o_phy_6_pipe_Width                (pipe_width[13:12]),
    .o_phy_6_pipe_PCLK                 (pipe_pclk[6]),
    .o_phy_6_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[6]),
    .o_phy_6_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[6]),
    .o_phy_6_pipe_srisenable           (pipe_srisenable[6]),
    .o_phy_6_pipe_RxStandby            (pipe_rx_standby[6]),
    .o_phy_6_pipe_RxTermination        (pipe_rx_termination[6]),
    .o_phy_6_pipe_RxWidth              (pipe_rx_width[13:12]),
    .o_phy_6_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[55:48]),
    .o_phy_6_pipe_rxbitslip_req        (pipe_rxbitslip_req[6]),
    .o_phy_6_pipe_rxbitslip_va         (pipe_rxbitslip_va[34:30]),
    .i_phy_6_pipe_RxClk                (pipe_rx_clk[6]),
    .i_phy_6_pipe_RxValid              (pipe_rx_valid[6]),
    .i_phy_6_pipe_RxData               (pipe_rx_data[279:240]),
    .i_phy_6_pipe_RxElecIdle           (pipe_rx_elec_idle[6]),
    .i_phy_6_pipe_RxStatus             (pipe_rx_status[20:18]),
    .i_phy_6_pipe_RxStandbyStatus      (pipe_rx_standby_status[6]),
    .i_phy_6_pipe_PhyStatus            (pipe_phy_status[6]),
    .i_phy_6_pipe_PclkChangeOk         (pipe_pclk_change_ok[6]),
    .i_phy_6_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[55:48]),
    .i_phy_6_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[6]),
    // Lane 7
    .o_phy_7_pipe_TxDataValid          (pipe_tx_data_valid[7]),
    .o_phy_7_pipe_TxData               (pipe_tx_data[319:280]),
    .o_phy_7_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[7]),
    .o_phy_7_pipe_TxElecIdle           (pipe_tx_elec_idle[31:28]),
    .o_phy_7_pipe_PowerDown            (pipe_power_down[31:28]),
    .o_phy_7_pipe_Rate                 (pipe_rate[23:21]),
    .o_phy_7_pipe_PclkChangeAck        (pipe_pclk_change_ack[7]),
    .o_phy_7_pipe_PCLKRate             (pipe_pclk_rate[23:21]),
    .o_phy_7_pipe_Width                (pipe_width[15:14]),
    .o_phy_7_pipe_PCLK                 (pipe_pclk[7]),
    .o_phy_7_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[7]),
    .o_phy_7_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[7]),
    .o_phy_7_pipe_srisenable           (pipe_srisenable[7]),
    .o_phy_7_pipe_RxStandby            (pipe_rx_standby[7]),
    .o_phy_7_pipe_RxTermination        (pipe_rx_termination[7]),
    .o_phy_7_pipe_RxWidth              (pipe_rx_width[15:14]),
    .o_phy_7_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[63:56]),
    .o_phy_7_pipe_rxbitslip_req        (pipe_rxbitslip_req[7]),
    .o_phy_7_pipe_rxbitslip_va         (pipe_rxbitslip_va[39:35]),
    .i_phy_7_pipe_RxClk                (pipe_rx_clk[7]),
    .i_phy_7_pipe_RxValid              (pipe_rx_valid[7]),
    .i_phy_7_pipe_RxData               (pipe_rx_data[319:280]),
    .i_phy_7_pipe_RxElecIdle           (pipe_rx_elec_idle[7]),
    .i_phy_7_pipe_RxStatus             (pipe_rx_status[23:21]),
    .i_phy_7_pipe_RxStandbyStatus      (pipe_rx_standby_status[7]),
    .i_phy_7_pipe_PhyStatus            (pipe_phy_status[7]),
    .i_phy_7_pipe_PclkChangeOk         (pipe_pclk_change_ok[7]),
    .i_phy_7_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[63:56]),
    .i_phy_7_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[7]),
    // Lane 8
    .o_phy_8_pipe_TxDataValid          (pipe_tx_data_valid[8]),
    .o_phy_8_pipe_TxData               (pipe_tx_data[359:320]),
    .o_phy_8_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[8]),
    .o_phy_8_pipe_TxElecIdle           (pipe_tx_elec_idle[35:32]),
    .o_phy_8_pipe_PowerDown            (pipe_power_down[35:32]),
    .o_phy_8_pipe_Rate                 (pipe_rate[26:24]),
    .o_phy_8_pipe_PclkChangeAck        (pipe_pclk_change_ack[8]),
    .o_phy_8_pipe_PCLKRate             (pipe_pclk_rate[26:24]),
    .o_phy_8_pipe_Width                (pipe_width[17:16]),
    .o_phy_8_pipe_PCLK                 (pipe_pclk[8]),
    .o_phy_8_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[8]),
    .o_phy_8_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[8]),
    .o_phy_8_pipe_srisenable           (pipe_srisenable[8]),
    .o_phy_8_pipe_RxStandby            (pipe_rx_standby[8]),
    .o_phy_8_pipe_RxTermination        (pipe_rx_termination[8]),
    .o_phy_8_pipe_RxWidth              (pipe_rx_width[17:16]),
    .o_phy_8_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[71:64]),
    .o_phy_8_pipe_rxbitslip_req        (pipe_rxbitslip_req[8]),
    .o_phy_8_pipe_rxbitslip_va         (pipe_rxbitslip_va[44:40]),
    .i_phy_8_pipe_RxClk                (pipe_rx_clk[8]),
    .i_phy_8_pipe_RxValid              (pipe_rx_valid[8]),
    .i_phy_8_pipe_RxData               (pipe_rx_data[359:320]),
    .i_phy_8_pipe_RxElecIdle           (pipe_rx_elec_idle[8]),
    .i_phy_8_pipe_RxStatus             (pipe_rx_status[26:24]),
    .i_phy_8_pipe_RxStandbyStatus      (pipe_rx_standby_status[8]),
    .i_phy_8_pipe_PhyStatus            (pipe_phy_status[8]),
    .i_phy_8_pipe_PclkChangeOk         (pipe_pclk_change_ok[8]),
    .i_phy_8_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[71:64]),
    .i_phy_8_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[8]),
    // Lane 9
    .o_phy_9_pipe_TxDataValid          (pipe_tx_data_valid[9]),
    .o_phy_9_pipe_TxData               (pipe_tx_data[399:360]),
    .o_phy_9_pipe_TxDetRxLpbk          (pipe_tx_det_rx_lpbk[9]),
    .o_phy_9_pipe_TxElecIdle           (pipe_tx_elec_idle[39:36]),
    .o_phy_9_pipe_PowerDown            (pipe_power_down[39:36]),
    .o_phy_9_pipe_Rate                 (pipe_rate[29:27]),
    .o_phy_9_pipe_PclkChangeAck        (pipe_pclk_change_ack[9]),
    .o_phy_9_pipe_PCLKRate             (pipe_pclk_rate[29:27]),
    .o_phy_9_pipe_Width                (pipe_width[19:18]),
    .o_phy_9_pipe_PCLK                 (pipe_pclk[9]),
    .o_phy_9_pipe_rxelecidle_disable   (pipe_rxelecidle_disable[9]),
    .o_phy_9_pipe_txcmnmode_disable    (pipe_txcmnmode_disable[9]),
    .o_phy_9_pipe_srisenable           (pipe_srisenable[9]),
    .o_phy_9_pipe_RxStandby            (pipe_rx_standby[9]),
    .o_phy_9_pipe_RxTermination        (pipe_rx_termination[9]),
    .o_phy_9_pipe_RxWidth              (pipe_rx_width[19:18]),
    .o_phy_9_pipe_M2P_MessageBus       (pipe_m2p_msg_bus[79:72]),
    .o_phy_9_pipe_rxbitslip_req        (pipe_rxbitslip_req[9]),
    .o_phy_9_pipe_rxbitslip_va         (pipe_rxbitslip_va[49:45]),
    .i_phy_9_pipe_RxClk                (pipe_rx_clk[9]),
    .i_phy_9_pipe_RxValid              (pipe_rx_valid[9]),
    .i_phy_9_pipe_RxData               (pipe_rx_data[399:360]),
    .i_phy_9_pipe_RxElecIdle           (pipe_rx_elec_idle[9]),
    .i_phy_9_pipe_RxStatus             (pipe_rx_status[29:27]),
    .i_phy_9_pipe_RxStandbyStatus      (pipe_rx_standby_status[9]),
    .i_phy_9_pipe_PhyStatus            (pipe_phy_status[9]),
    .i_phy_9_pipe_PclkChangeOk         (pipe_pclk_change_ok[9]),
    .i_phy_9_pipe_P2M_MessageBus       (pipe_p2m_msg_bus[79:72]),
    .i_phy_9_pipe_RxBitSlip_Ack        (pipe_rx_bitslip_ack[9]),
    // Lane 10
    .o_phy_10_pipe_TxDataValid         (pipe_tx_data_valid[10]),
    .o_phy_10_pipe_TxData              (pipe_tx_data[439:400]),
    .o_phy_10_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[10]),
    .o_phy_10_pipe_TxElecIdle          (pipe_tx_elec_idle[43:40]),
    .o_phy_10_pipe_PowerDown           (pipe_power_down[43:40]),
    .o_phy_10_pipe_Rate                (pipe_rate[32:30]),
    .o_phy_10_pipe_PclkChangeAck       (pipe_pclk_change_ack[10]),
    .o_phy_10_pipe_PCLKRate            (pipe_pclk_rate[32:30]),
    .o_phy_10_pipe_Width               (pipe_width[21:20]),
    .o_phy_10_pipe_PCLK                (pipe_pclk[10]),
    .o_phy_10_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[10]),
    .o_phy_10_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[10]),
    .o_phy_10_pipe_srisenable          (pipe_srisenable[10]),
    .o_phy_10_pipe_RxStandby           (pipe_rx_standby[10]),
    .o_phy_10_pipe_RxTermination       (pipe_rx_termination[10]),
    .o_phy_10_pipe_RxWidth             (pipe_rx_width[21:20]),
    .o_phy_10_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[87:80]),
    .o_phy_10_pipe_rxbitslip_req       (pipe_rxbitslip_req[10]),
    .o_phy_10_pipe_rxbitslip_va        (pipe_rxbitslip_va[54:50]),
    .i_phy_10_pipe_RxClk               (pipe_rx_clk[10]),
    .i_phy_10_pipe_RxValid             (pipe_rx_valid[10]),
    .i_phy_10_pipe_RxData              (pipe_rx_data[439:400]),
    .i_phy_10_pipe_RxElecIdle          (pipe_rx_elec_idle[10]),
    .i_phy_10_pipe_RxStatus            (pipe_rx_status[32:30]),
    .i_phy_10_pipe_RxStandbyStatus     (pipe_rx_standby_status[10]),
    .i_phy_10_pipe_PhyStatus           (pipe_phy_status[10]),
    .i_phy_10_pipe_PclkChangeOk        (pipe_pclk_change_ok[10]),
    .i_phy_10_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[87:80]),
    .i_phy_10_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[10]),
    // Lane 11
    .o_phy_11_pipe_TxDataValid         (pipe_tx_data_valid[11]),
    .o_phy_11_pipe_TxData              (pipe_tx_data[479:440]),
    .o_phy_11_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[11]),
    .o_phy_11_pipe_TxElecIdle          (pipe_tx_elec_idle[47:44]),
    .o_phy_11_pipe_PowerDown           (pipe_power_down[47:44]),
    .o_phy_11_pipe_Rate                (pipe_rate[35:33]),
    .o_phy_11_pipe_PclkChangeAck       (pipe_pclk_change_ack[11]),
    .o_phy_11_pipe_PCLKRate            (pipe_pclk_rate[35:33]),
    .o_phy_11_pipe_Width               (pipe_width[23:22]),
    .o_phy_11_pipe_PCLK                (pipe_pclk[11]),
    .o_phy_11_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[11]),
    .o_phy_11_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[11]),
    .o_phy_11_pipe_srisenable          (pipe_srisenable[11]),
    .o_phy_11_pipe_RxStandby           (pipe_rx_standby[11]),
    .o_phy_11_pipe_RxTermination       (pipe_rx_termination[11]),
    .o_phy_11_pipe_RxWidth             (pipe_rx_width[23:22]),
    .o_phy_11_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[95:88]),
    .o_phy_11_pipe_rxbitslip_req       (pipe_rxbitslip_req[11]),
    .o_phy_11_pipe_rxbitslip_va        (pipe_rxbitslip_va[59:55]),
    .i_phy_11_pipe_RxClk               (pipe_rx_clk[11]),
    .i_phy_11_pipe_RxValid             (pipe_rx_valid[11]),
    .i_phy_11_pipe_RxData              (pipe_rx_data[479:440]),
    .i_phy_11_pipe_RxElecIdle          (pipe_rx_elec_idle[11]),
    .i_phy_11_pipe_RxStatus            (pipe_rx_status[35:33]),
    .i_phy_11_pipe_RxStandbyStatus     (pipe_rx_standby_status[11]),
    .i_phy_11_pipe_PhyStatus           (pipe_phy_status[11]),
    .i_phy_11_pipe_PclkChangeOk        (pipe_pclk_change_ok[11]),
    .i_phy_11_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[95:88]),
    .i_phy_11_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[11]),
    // Lane 12
    .o_phy_12_pipe_TxDataValid         (pipe_tx_data_valid[12]),
    .o_phy_12_pipe_TxData              (pipe_tx_data[519:480]),
    .o_phy_12_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[12]),
    .o_phy_12_pipe_TxElecIdle          (pipe_tx_elec_idle[51:48]),
    .o_phy_12_pipe_PowerDown           (pipe_power_down[51:48]),
    .o_phy_12_pipe_Rate                (pipe_rate[38:36]),
    .o_phy_12_pipe_PclkChangeAck       (pipe_pclk_change_ack[12]),
    .o_phy_12_pipe_PCLKRate            (pipe_pclk_rate[38:36]),
    .o_phy_12_pipe_Width               (pipe_width[25:24]),
    .o_phy_12_pipe_PCLK                (pipe_pclk[12]),
    .o_phy_12_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[12]),
    .o_phy_12_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[12]),
    .o_phy_12_pipe_srisenable          (pipe_srisenable[12]),
    .o_phy_12_pipe_RxStandby           (pipe_rx_standby[12]),
    .o_phy_12_pipe_RxTermination       (pipe_rx_termination[12]),
    .o_phy_12_pipe_RxWidth             (pipe_rx_width[25:24]),
    .o_phy_12_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[103:96]),
    .o_phy_12_pipe_rxbitslip_req       (pipe_rxbitslip_req[12]),
    .o_phy_12_pipe_rxbitslip_va        (pipe_rxbitslip_va[64:60]),
    .i_phy_12_pipe_RxClk               (pipe_rx_clk[12]),
    .i_phy_12_pipe_RxValid             (pipe_rx_valid[12]),
    .i_phy_12_pipe_RxData              (pipe_rx_data[519:480]),
    .i_phy_12_pipe_RxElecIdle          (pipe_rx_elec_idle[12]),
    .i_phy_12_pipe_RxStatus            (pipe_rx_status[38:36]),
    .i_phy_12_pipe_RxStandbyStatus     (pipe_rx_standby_status[12]),
    .i_phy_12_pipe_PhyStatus           (pipe_phy_status[12]),
    .i_phy_12_pipe_PclkChangeOk        (pipe_pclk_change_ok[12]),
    .i_phy_12_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[103:96]),
    .i_phy_12_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[12]),
    // Lane 13
    .o_phy_13_pipe_TxDataValid         (pipe_tx_data_valid[13]),
    .o_phy_13_pipe_TxData              (pipe_tx_data[559:520]),
    .o_phy_13_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[13]),
    .o_phy_13_pipe_TxElecIdle          (pipe_tx_elec_idle[55:52]),
    .o_phy_13_pipe_PowerDown           (pipe_power_down[55:52]),
    .o_phy_13_pipe_Rate                (pipe_rate[41:39]),
    .o_phy_13_pipe_PclkChangeAck       (pipe_pclk_change_ack[13]),
    .o_phy_13_pipe_PCLKRate            (pipe_pclk_rate[41:39]),
    .o_phy_13_pipe_Width               (pipe_width[27:26]),
    .o_phy_13_pipe_PCLK                (pipe_pclk[13]),
    .o_phy_13_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[13]),
    .o_phy_13_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[13]),
    .o_phy_13_pipe_srisenable          (pipe_srisenable[13]),
    .o_phy_13_pipe_RxStandby           (pipe_rx_standby[13]),
    .o_phy_13_pipe_RxTermination       (pipe_rx_termination[13]),
    .o_phy_13_pipe_RxWidth             (pipe_rx_width[27:26]),
    .o_phy_13_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[111:104]),
    .o_phy_13_pipe_rxbitslip_req       (pipe_rxbitslip_req[13]),
    .o_phy_13_pipe_rxbitslip_va        (pipe_rxbitslip_va[69:65]),
    .i_phy_13_pipe_RxClk               (pipe_rx_clk[13]),
    .i_phy_13_pipe_RxValid             (pipe_rx_valid[13]),
    .i_phy_13_pipe_RxData              (pipe_rx_data[559:520]),
    .i_phy_13_pipe_RxElecIdle          (pipe_rx_elec_idle[13]),
    .i_phy_13_pipe_RxStatus            (pipe_rx_status[41:39]),
    .i_phy_13_pipe_RxStandbyStatus     (pipe_rx_standby_status[13]),
    .i_phy_13_pipe_PhyStatus           (pipe_phy_status[13]),
    .i_phy_13_pipe_PclkChangeOk        (pipe_pclk_change_ok[13]),
    .i_phy_13_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[111:104]),
    .i_phy_13_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[13]),
    // Lane 14
    .o_phy_14_pipe_TxDataValid         (pipe_tx_data_valid[14]),
    .o_phy_14_pipe_TxData              (pipe_tx_data[599:560]),
    .o_phy_14_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[14]),
    .o_phy_14_pipe_TxElecIdle          (pipe_tx_elec_idle[59:56]),
    .o_phy_14_pipe_PowerDown           (pipe_power_down[59:56]),
    .o_phy_14_pipe_Rate                (pipe_rate[44:42]),
    .o_phy_14_pipe_PclkChangeAck       (pipe_pclk_change_ack[14]),
    .o_phy_14_pipe_PCLKRate            (pipe_pclk_rate[44:42]),
    .o_phy_14_pipe_Width               (pipe_width[29:28]),
    .o_phy_14_pipe_PCLK                (pipe_pclk[14]),
    .o_phy_14_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[14]),
    .o_phy_14_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[14]),
    .o_phy_14_pipe_srisenable          (pipe_srisenable[14]),
    .o_phy_14_pipe_RxStandby           (pipe_rx_standby[14]),
    .o_phy_14_pipe_RxTermination       (pipe_rx_termination[14]),
    .o_phy_14_pipe_RxWidth             (pipe_rx_width[29:28]),
    .o_phy_14_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[119:112]),
    .o_phy_14_pipe_rxbitslip_req       (pipe_rxbitslip_req[14]),
    .o_phy_14_pipe_rxbitslip_va        (pipe_rxbitslip_va[74:70]),
    .i_phy_14_pipe_RxClk               (pipe_rx_clk[14]),
    .i_phy_14_pipe_RxValid             (pipe_rx_valid[14]),
    .i_phy_14_pipe_RxData              (pipe_rx_data[599:560]),
    .i_phy_14_pipe_RxElecIdle          (pipe_rx_elec_idle[14]),
    .i_phy_14_pipe_RxStatus            (pipe_rx_status[44:42]),
    .i_phy_14_pipe_RxStandbyStatus     (pipe_rx_standby_status[14]),
    .i_phy_14_pipe_PhyStatus           (pipe_phy_status[14]),
    .i_phy_14_pipe_PclkChangeOk        (pipe_pclk_change_ok[14]),
    .i_phy_14_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[119:112]),
    .i_phy_14_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[14]),
    // Lane 15
    .o_phy_15_pipe_TxDataValid         (pipe_tx_data_valid[15]),
    .o_phy_15_pipe_TxData              (pipe_tx_data[639:600]),
    .o_phy_15_pipe_TxDetRxLpbk         (pipe_tx_det_rx_lpbk[15]),
    .o_phy_15_pipe_TxElecIdle          (pipe_tx_elec_idle[63:60]),
    .o_phy_15_pipe_PowerDown           (pipe_power_down[63:60]),
    .o_phy_15_pipe_Rate                (pipe_rate[47:45]),
    .o_phy_15_pipe_PclkChangeAck       (pipe_pclk_change_ack[15]),
    .o_phy_15_pipe_PCLKRate            (pipe_pclk_rate[47:45]),
    .o_phy_15_pipe_Width               (pipe_width[31:30]),
    .o_phy_15_pipe_PCLK                (pipe_pclk[15]),
    .o_phy_15_pipe_rxelecidle_disable  (pipe_rxelecidle_disable[15]),
    .o_phy_15_pipe_txcmnmode_disable   (pipe_txcmnmode_disable[15]),
    .o_phy_15_pipe_srisenable          (pipe_srisenable[15]),
    .o_phy_15_pipe_RxStandby           (pipe_rx_standby[15]),
    .o_phy_15_pipe_RxTermination       (pipe_rx_termination[15]),
    .o_phy_15_pipe_RxWidth             (pipe_rx_width[31:30]),
    .o_phy_15_pipe_M2P_MessageBus      (pipe_m2p_msg_bus[127:120]),
    .o_phy_15_pipe_rxbitslip_req       (pipe_rxbitslip_req[15]),
    .o_phy_15_pipe_rxbitslip_va        (pipe_rxbitslip_va[79:75]),
    .i_phy_15_pipe_RxClk               (pipe_rx_clk[15]),
    .i_phy_15_pipe_RxValid             (pipe_rx_valid[15]),
    .i_phy_15_pipe_RxData              (pipe_rx_data[639:600]),
    .i_phy_15_pipe_RxElecIdle          (pipe_rx_elec_idle[15]),
    .i_phy_15_pipe_RxStatus            (pipe_rx_status[47:45]),
    .i_phy_15_pipe_RxStandbyStatus     (pipe_rx_standby_status[15]),
    .i_phy_15_pipe_PhyStatus           (pipe_phy_status[15]),
    .i_phy_15_pipe_PclkChangeOk        (pipe_pclk_change_ok[15]),
    .i_phy_15_pipe_P2M_MessageBus      (pipe_p2m_msg_bus[127:120]),
    .i_phy_15_pipe_RxBitSlip_Ack       (pipe_rx_bitslip_ack[15])
`else
    // Synthesis mode: PIPE signals left unconnected (R-tile PHY handles internally)
    .phy_sys_ial_0__pipe_Reset_l       (),
    .phy_sys_ial_1__pipe_Reset_l       (),
    .phy_sys_ial_2__pipe_Reset_l       (),
    .phy_sys_ial_3__pipe_Reset_l       (),
    .phy_sys_ial_4__pipe_Reset_l       (),
    .phy_sys_ial_5__pipe_Reset_l       (),
    .phy_sys_ial_6__pipe_Reset_l       (),
    .phy_sys_ial_7__pipe_Reset_l       (),
    .phy_sys_ial_8__pipe_Reset_l       (),
    .phy_sys_ial_9__pipe_Reset_l       (),
    .phy_sys_ial_10__pipe_Reset_l      (),
    .phy_sys_ial_11__pipe_Reset_l      (),
    .phy_sys_ial_12__pipe_Reset_l      (),
    .phy_sys_ial_13__pipe_Reset_l      (),
    .phy_sys_ial_14__pipe_Reset_l      (),
    .phy_sys_ial_15__pipe_Reset_l      ()
`endif
  );

  //==========================================================================
  // Simple HDM AXI-MM Responders
  //==========================================================================
  // These accept all transactions from the CXL IP and return OKAY responses.
  // Writes get a B-channel OKAY after wlast; reads return zeros on R-channel.
  // This prevents the CXL IP's internal init from hanging.
  //==========================================================================

  // --- HDM Channel 0 Responder ---
  logic        hdm0_wr_pending;
  logic [7:0]  hdm0_wr_id;
  logic        hdm0_rd_pending;
  logic [7:0]  hdm0_rd_id;
  logic [9:0]  hdm0_rd_beats_rem;

  // Accept AW/W/AR immediately
  assign hdm2ip0_awready = 1'b1;
  assign hdm2ip0_wready  = 1'b1;
  assign hdm2ip0_arready = ~hdm0_rd_pending; // Accept when no read in progress

  always_ff @(posedge ip2hdm_clk or negedge ip2hdm_reset_n) begin
    if (!ip2hdm_reset_n) begin
      hdm0_wr_pending   <= 1'b0;
      hdm0_wr_id        <= '0;
      hdm2ip0_bvalid    <= 1'b0;
      hdm2ip0_bid       <= '0;
      hdm2ip0_buser     <= 1'b0;
      hdm2ip0_bresp     <= 2'b00;
      hdm0_rd_pending   <= 1'b0;
      hdm0_rd_id        <= '0;
      hdm0_rd_beats_rem <= '0;
      hdm2ip0_rvalid    <= 1'b0;
      hdm2ip0_rlast     <= 1'b0;
      hdm2ip0_rid       <= '0;
      hdm2ip0_rdata     <= '0;
      hdm2ip0_ruser     <= 1'b0;
      hdm2ip0_rresp     <= 2'b00;
    end else begin
      // --- Write response ---
      // Capture AW transaction ID
      if (ip2hdm0_awvalid && hdm2ip0_awready)
        hdm0_wr_id <= ip2hdm0_awid;

      // Generate B response after wlast
      if (ip2hdm0_wvalid && hdm2ip0_wready && ip2hdm0_wlast) begin
        hdm2ip0_bvalid <= 1'b1;
        hdm2ip0_bid    <= (ip2hdm0_awvalid && hdm2ip0_awready) ? ip2hdm0_awid : hdm0_wr_id;
        hdm2ip0_bresp  <= 2'b00; // OKAY
      end else if (hdm2ip0_bvalid && ip2hdm0_bready) begin
        hdm2ip0_bvalid <= 1'b0;
      end

      // --- Read response ---
      if (!hdm0_rd_pending && ip2hdm0_arvalid && hdm2ip0_arready) begin
        hdm0_rd_pending   <= 1'b1;
        hdm0_rd_id        <= ip2hdm0_arid;
        hdm0_rd_beats_rem <= ip2hdm0_arlen;
        hdm2ip0_rvalid    <= 1'b1;
        hdm2ip0_rid       <= ip2hdm0_arid;
        hdm2ip0_rdata     <= '0;
        hdm2ip0_rresp     <= 2'b00; // OKAY
        hdm2ip0_rlast     <= (ip2hdm0_arlen == 10'd0);
      end else if (hdm0_rd_pending && hdm2ip0_rvalid && ip2hdm0_rready) begin
        if (hdm0_rd_beats_rem == 10'd0) begin
          hdm0_rd_pending <= 1'b0;
          hdm2ip0_rvalid  <= 1'b0;
          hdm2ip0_rlast   <= 1'b0;
        end else begin
          hdm0_rd_beats_rem <= hdm0_rd_beats_rem - 10'd1;
          hdm2ip0_rlast     <= (hdm0_rd_beats_rem == 10'd1);
        end
      end
    end
  end

  // --- HDM Channel 1 Responder ---
  logic        hdm1_wr_pending;
  logic [7:0]  hdm1_wr_id;
  logic        hdm1_rd_pending;
  logic [7:0]  hdm1_rd_id;
  logic [9:0]  hdm1_rd_beats_rem;

  // Accept AW/W/AR immediately
  assign hdm2ip1_awready = 1'b1;
  assign hdm2ip1_wready  = 1'b1;
  assign hdm2ip1_arready = ~hdm1_rd_pending;

  always_ff @(posedge ip2hdm_clk or negedge ip2hdm_reset_n) begin
    if (!ip2hdm_reset_n) begin
      hdm1_wr_pending   <= 1'b0;
      hdm1_wr_id        <= '0;
      hdm2ip1_bvalid    <= 1'b0;
      hdm2ip1_bid       <= '0;
      hdm2ip1_buser     <= 1'b0;
      hdm2ip1_bresp     <= 2'b00;
      hdm1_rd_pending   <= 1'b0;
      hdm1_rd_id        <= '0;
      hdm1_rd_beats_rem <= '0;
      hdm2ip1_rvalid    <= 1'b0;
      hdm2ip1_rlast     <= 1'b0;
      hdm2ip1_rid       <= '0;
      hdm2ip1_rdata     <= '0;
      hdm2ip1_ruser     <= 1'b0;
      hdm2ip1_rresp     <= 2'b00;
    end else begin
      // --- Write response ---
      if (ip2hdm1_awvalid && hdm2ip1_awready)
        hdm1_wr_id <= ip2hdm1_awid;

      if (ip2hdm1_wvalid && hdm2ip1_wready && ip2hdm1_wlast) begin
        hdm2ip1_bvalid <= 1'b1;
        hdm2ip1_bid    <= (ip2hdm1_awvalid && hdm2ip1_awready) ? ip2hdm1_awid : hdm1_wr_id;
        hdm2ip1_bresp  <= 2'b00;
      end else if (hdm2ip1_bvalid && ip2hdm1_bready) begin
        hdm2ip1_bvalid <= 1'b0;
      end

      // --- Read response ---
      if (!hdm1_rd_pending && ip2hdm1_arvalid && hdm2ip1_arready) begin
        hdm1_rd_pending   <= 1'b1;
        hdm1_rd_id        <= ip2hdm1_arid;
        hdm1_rd_beats_rem <= ip2hdm1_arlen;
        hdm2ip1_rvalid    <= 1'b1;
        hdm2ip1_rid       <= ip2hdm1_arid;
        hdm2ip1_rdata     <= '0;
        hdm2ip1_rresp     <= 2'b00;
        hdm2ip1_rlast     <= (ip2hdm1_arlen == 10'd0);
      end else if (hdm1_rd_pending && hdm2ip1_rvalid && ip2hdm1_rready) begin
        if (hdm1_rd_beats_rem == 10'd0) begin
          hdm1_rd_pending <= 1'b0;
          hdm2ip1_rvalid  <= 1'b0;
          hdm2ip1_rlast   <= 1'b0;
        end else begin
          hdm1_rd_beats_rem <= hdm1_rd_beats_rem - 10'd1;
          hdm2ip1_rlast     <= (hdm1_rd_beats_rem == 10'd1);
        end
      end
    end
  end

  //==========================================================================
  // Width adaptation: CXL IP HDM (52-bit addr, 8-bit ID, 10-bit len) ->
  //                   port0/port1 (64-bit addr, 12-bit ID, 8-bit len)
  //==========================================================================

  // Port 0 (HDM channel 0 -> downstream type2 module)
  assign port0_awaddr  = {{(AXI_ADDR_WIDTH-52){1'b0}}, ip2hdm0_awaddr};
  assign port0_awlen   = ip2hdm0_awlen[7:0];
  assign port0_awsize  = ip2hdm0_awsize;
  assign port0_awid    = {{(AXI_ID_WIDTH-8){1'b0}}, ip2hdm0_awid};
  assign port0_awvalid = ip2hdm0_awvalid;
  // port0_awready driven by type2 module (unused here since HDM responder handles it)

  assign port0_araddr  = {{(AXI_ADDR_WIDTH-52){1'b0}}, ip2hdm0_araddr};
  assign port0_arlen   = ip2hdm0_arlen[7:0];
  assign port0_arsize  = ip2hdm0_arsize;
  assign port0_arid    = {{(AXI_ID_WIDTH-8){1'b0}}, ip2hdm0_arid};
  assign port0_arvalid = ip2hdm0_arvalid;

  assign port0_wdata   = ip2hdm0_wdata;
  assign port0_wstrb   = ip2hdm0_wstrb;
  assign port0_wvalid  = ip2hdm0_wvalid;

  assign port0_rdata   = hdm2ip0_rdata;
  assign port0_rresp   = hdm2ip0_rresp;
  assign port0_rvalid  = hdm2ip0_rvalid;

  assign port0_bresp   = hdm2ip0_bresp;
  assign port0_bvalid  = hdm2ip0_bvalid;

  // Port 1 (HDM channel 1 -> downstream type3 module)
  assign port1_awaddr  = {{(AXI_ADDR_WIDTH-52){1'b0}}, ip2hdm1_awaddr};
  assign port1_awlen   = ip2hdm1_awlen[7:0];
  assign port1_awsize  = ip2hdm1_awsize;
  assign port1_awid    = {{(AXI_ID_WIDTH-8){1'b0}}, ip2hdm1_awid};
  assign port1_awvalid = ip2hdm1_awvalid;

  assign port1_araddr  = {{(AXI_ADDR_WIDTH-52){1'b0}}, ip2hdm1_araddr};
  assign port1_arlen   = ip2hdm1_arlen[7:0];
  assign port1_arsize  = ip2hdm1_arsize;
  assign port1_arid    = {{(AXI_ID_WIDTH-8){1'b0}}, ip2hdm1_arid};
  assign port1_arvalid = ip2hdm1_arvalid;

  assign port1_wdata   = ip2hdm1_wdata;
  assign port1_wstrb   = ip2hdm1_wstrb;
  assign port1_wvalid  = ip2hdm1_wvalid;

  assign port1_rdata   = hdm2ip1_rdata;
  assign port1_rresp   = hdm2ip1_rresp;
  assign port1_rvalid  = hdm2ip1_rvalid;

  assign port1_bresp   = hdm2ip1_bresp;
  assign port1_bvalid  = hdm2ip1_bvalid;

  //-------------------------------------------------------------------
  // SPDM Engine (Key Provisioning)
  //-------------------------------------------------------------------

  logic [TOKEN_WIDTH-1:0] spdm_derived_key;
  logic                   spdm_key_valid;
  spdm_state_t            spdm_state;

  capcxl_spdm_engine #(
    .TOKEN_WIDTH(TOKEN_WIDTH)
  ) spdm_engine (
    .clk(clk),
    .rst_n(cxl_warm_rst_n),
    .doe_data_in(32'b0),           // Would connect to CXL DOE mailbox
    .doe_data_valid(1'b0),
    .doe_data_out(),
    .doe_data_valid_out(),
    .derived_key(spdm_derived_key),
    .key_valid(spdm_key_valid),
    .spdm_state(spdm_state)
  );

  //-------------------------------------------------------------------
  // Port 0: CXL Type 2 Accelerator with CEU
  //-------------------------------------------------------------------

  cxl_type2_accelerator #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_ID_WIDTH(AXI_ID_WIDTH)
  ) port0_type2 (
    .clk(clk),
    .rst_n(cxl_warm_rst_n),

    // From CXL R-tile Port 0
    .cxl_awaddr(port0_awaddr),
    .cxl_awlen(port0_awlen),
    .cxl_awsize(port0_awsize),
    .cxl_awid(port0_awid),
    .cxl_awvalid(port0_awvalid),
    .cxl_awready(port0_awready),

    .cxl_araddr(port0_araddr),
    .cxl_arlen(port0_arlen),
    .cxl_arsize(port0_arsize),
    .cxl_arid(port0_arid),
    .cxl_arvalid(port0_arvalid),
    .cxl_arready(port0_arready),

    .cxl_wdata(port0_wdata),
    .cxl_wstrb(port0_wstrb),
    .cxl_wvalid(port0_wvalid),
    .cxl_wready(port0_wready),

    .cxl_rdata(port0_rdata),
    .cxl_rresp(port0_rresp),
    .cxl_rvalid(port0_rvalid),
    .cxl_rready(port0_rready),

    .cxl_bresp(port0_bresp),
    .cxl_bvalid(port0_bvalid),
    .cxl_bready(port0_bready),

    // To Memory Controller
    .mc_awaddr(mc_awaddr),
    .mc_awlen(mc_awlen),
    .mc_awsize(mc_awsize),
    .mc_awid(mc_awid),
    .mc_awvalid(mc_awvalid),
    .mc_awready(mc_awready),

    .mc_araddr(mc_araddr),
    .mc_arlen(mc_arlen),
    .mc_arsize(mc_arsize),
    .mc_arid(mc_arid),
    .mc_arvalid(mc_arvalid),
    .mc_arready(mc_arready),

    .mc_wdata(mc_wdata),
    .mc_wstrb(mc_wstrb),
    .mc_wvalid(mc_wvalid),
    .mc_wready(mc_wready),

    .mc_rdata(mc_rdata),
    .mc_rresp(mc_rresp),
    .mc_rvalid(mc_rvalid),
    .mc_rready(mc_rready),

    .mc_bresp(mc_bresp),
    .mc_bvalid(mc_bvalid),
    .mc_bready(mc_bready),

    // CEU Key
    .ceu_secret_key(spdm_derived_key),
    .ceu_key_valid(spdm_key_valid),

    // CEU Status
    .ceu_fault_irq(p0_fault_irq),
    .ceu_fault_addr(p0_fault_addr)
  );

  //-------------------------------------------------------------------
  // Port 1: CXL Type 3 Memory Expander with SAT
  //-------------------------------------------------------------------

  logic [SAT_ADDR_WIDTH-1:0] sat_mgmt_idx;
  sat_entry_t               sat_mgmt_entry;
  sat_cmd_t                 sat_mgmt_cmd;
  logic                     sat_mgmt_valid;
  logic                     sat_mgmt_ready;
  logic [SAT_ENTRIES-1:0]   sat_valid_bitmap;

  cxl_type3_device #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_ID_WIDTH(AXI_ID_WIDTH)
  ) port1_type3 (
    .clk(clk),
    .rst_n(cxl_warm_rst_n),

    // From CXL R-tile Port 1
    .cxl_awaddr(port1_awaddr),
    .cxl_awlen(port1_awlen),
    .cxl_awsize(port1_awsize),
    .cxl_awid(port1_awid),
    .cxl_awvalid(port1_awvalid),
    .cxl_awready(port1_awready),

    .cxl_araddr(port1_araddr),
    .cxl_arlen(port1_arlen),
    .cxl_arsize(port1_arsize),
    .cxl_arid(port1_arid),
    .cxl_arvalid(port1_arvalid),
    .cxl_arready(port1_arready),

    .cxl_wdata(port1_wdata),
    .cxl_wstrb(port1_wstrb),
    .cxl_wvalid(port1_wvalid),
    .cxl_wready(port1_wready),

    .cxl_rdata(port1_rdata),
    .cxl_rresp(port1_rresp),
    .cxl_rvalid(port1_rvalid),
    .cxl_rready(port1_rready),

    .cxl_bresp(port1_bresp),
    .cxl_bvalid(port1_bvalid),
    .cxl_bready(port1_bready),

    // To Memory Controller (would need mux with Port 0)
    .mc_awaddr(),
    .mc_awlen(),
    .mc_awsize(),
    .mc_awid(),
    .mc_awvalid(),
    .mc_awready(1'b0),

    .mc_araddr(),
    .mc_arlen(),
    .mc_arsize(),
    .mc_arid(),
    .mc_arvalid(),
    .mc_arready(1'b0),

    .mc_wdata(),
    .mc_wstrb(),
    .mc_wvalid(),
    .mc_wready(1'b0),

    .mc_rdata(512'b0),
    .mc_rresp(2'b0),
    .mc_rvalid(1'b0),
    .mc_rready(),

    .mc_bresp(2'b0),
    .mc_bvalid(1'b0),
    .mc_bready(),

    // SAT Management
    .sat_mgmt_idx(sat_mgmt_idx),
    .sat_mgmt_entry(sat_mgmt_entry),
    .sat_mgmt_cmd(sat_mgmt_cmd),
    .sat_mgmt_valid(sat_mgmt_valid),
    .sat_mgmt_ready(sat_mgmt_ready),

    // SAT Status
    .sat_violation_irq(p1_violation_irq),
    .sat_violation_addr(p1_violation_addr),
    .sat_valid_bitmap(sat_valid_bitmap)
  );

  //-------------------------------------------------------------------
  // CAFU AVMM Bridge: Host BAR MMIO → CEU + SAT registers
  //-------------------------------------------------------------------
  // This bridge translates AVMM read/write from the CXL IP (host MMIO)
  // into CEU commands and SAT management operations.

  logic [6:0]  bridge_ceu_key;
  logic        bridge_ceu_key_valid;

  capcxl_avmm_bridge u_avmm_bridge (
    .clk                        (ip2cafu_avmm_clk),
    .rst_n                      (ip2cafu_avmm_rstn),

    // AVMM Slave (from CXL IP)
    .avmm_address               (ip2cafu_avmm_address),
    .avmm_read                  (ip2cafu_avmm_read),
    .avmm_write                 (ip2cafu_avmm_write),
    .avmm_writedata             (ip2cafu_avmm_writedata),
    .avmm_byteenable            (ip2cafu_avmm_byteenable),
    .avmm_readdata              (cafu2ip_avmm_readdata),
    .avmm_readdatavalid         (cafu2ip_avmm_readdatavalid),
    .avmm_waitrequest           (cafu2ip_avmm_waitrequest),

    // CEU MMIO (directly to CEU inside type2 accelerator's HDM interceptor)
    .ceu_mmio_shadow_idx        (),  // Connected via port0_type2 internal
    .ceu_mmio_token             (),
    .ceu_mmio_bound             (),
    .ceu_mmio_rwx               (),
    .ceu_mmio_cmd               (),
    .ceu_mmio_valid             (),
    .ceu_mmio_ready             (1'b1),

    // CEU Status
    .ceu_fault_detected         (p0_fault_irq),
    .ceu_fault_addr             (p0_fault_addr),
    .ceu_fault_reason           (2'b0),

    // CEU Key (bridge can provision key via MMIO)
    .ceu_secret_key             (bridge_ceu_key),
    .ceu_key_valid              (bridge_ceu_key_valid),

    // SAT MMIO
    .sat_mgmt_idx               (sat_mgmt_idx),
    .sat_mgmt_entry_host_id     (),
    .sat_mgmt_entry_region_base (),
    .sat_mgmt_entry_region_size (),
    .sat_mgmt_entry_perms       (),
    .sat_mgmt_entry_valid       (),
    .sat_mgmt_cmd               (sat_mgmt_cmd),
    .sat_mgmt_valid             (sat_mgmt_valid),
    .sat_mgmt_ready             (sat_mgmt_ready),

    // SPDM Status
    .spdm_state                 (spdm_state),
    .spdm_session_valid         (spdm_key_valid)
  );

  //-------------------------------------------------------------------
  // CSR AVMM: Simple responder (SPDM status read-only for now)
  //-------------------------------------------------------------------
  // Drive CSR AVMM response so host reads don't hang
  reg csr_rd_pending;
  always_ff @(posedge ip2csr_avmm_clk or negedge ip2csr_avmm_rstn) begin
    if (!ip2csr_avmm_rstn) begin
      csr2ip_avmm_readdata      <= 64'b0;
      csr2ip_avmm_readdatavalid <= 1'b0;
      csr_rd_pending             <= 1'b0;
    end else begin
      csr2ip_avmm_readdatavalid <= 1'b0;
      if (ip2csr_avmm_read && !csr_rd_pending) begin
        csr_rd_pending <= 1'b1;
      end
      if (csr_rd_pending) begin
        csr2ip_avmm_readdata      <= {58'b0, spdm_key_valid, 2'b0, spdm_state};
        csr2ip_avmm_readdatavalid <= 1'b1;
        csr_rd_pending             <= 1'b0;
      end
    end
  end
  assign csr2ip_avmm_waitrequest = 1'b0;

  //-------------------------------------------------------------------
  // Status Output Drivers
  //-------------------------------------------------------------------

  assign spdm_state_out = spdm_state;
  assign spdm_session_active = spdm_key_valid;

endmodule
