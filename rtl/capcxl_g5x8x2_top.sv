//------------------------------------------------------------------------------
// CapCXL Gen5 x8x2 Top-Level Integration
//------------------------------------------------------------------------------
// Integrates the Intel CXL R-tile IP (intel_rtile_cxl_top_cxltyp2_ed) with
// the CapCXL security architecture:
//
//   CXL IP (x16 bifurcated x8+x8)
//     |
//     +-- ip2hdm_aximm0 --> [CEU Interceptor] --> mc_top ch0 --> DDR ch0
//     |   (Port 0: Type 2 accelerator, capability token verification)
//     |
//     +-- ip2hdm_aximm1 --> [SAT Interceptor] --> mc_top ch1 --> DDR ch1
//     |   (Port 1: Type 3 memory expander, host access control)
//     |
//     +-- ip2csr_avmm   --> [SPDM Engine] (DOE mailbox for key exchange)
//     |
//     +-- ip2cafu_avmm  --> [CEU MMIO Doorbell] (compiler communication)
//
// The CEU sits on the HDM AXI-MM path between CXL IP and DDR controller.
// It verifies LAM-based capability tokens on every host memory request.
// The SPDM engine provisions the CEU's secret key via DOE mailbox.
//------------------------------------------------------------------------------

module capcxl_g5x8x2_top
  import capcxl_pkg::*;
(
  // --- Clock and Reset ---
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL R-tile interface ---
  input  logic                          refclk0,
  input  logic                          refclk1,
  input  logic                          refclk4,
  input  logic                          pin_perst_n,
  input  logic                          nInit_done,

  // CXL serial (x16, bifurcated as x8+x8)
  input  logic [15:0]                   cxl_rx_p,
  input  logic [15:0]                   cxl_rx_n,
  output logic [15:0]                   cxl_tx_p,
  output logic [15:0]                   cxl_tx_n,

  // --- DDR4 physical pins (packed [1:0] for 2 channels, matching mc_emif_avmm) ---
  input  logic [1:0]                                                                                           mem_refclk,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CK_WIDTH-1:0]                                    mem_ck,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CK_WIDTH-1:0]                                    mem_ck_n,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_ADDR_WIDTH-1:0]                                  mem_a,
  output logic [1:0]                                                                                           mem_act_n,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_BA_WIDTH-1:0]                                    mem_ba,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_BG_WIDTH-1:0]                                    mem_bg,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CKE_WIDTH-1:0]                                   mem_cke,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CS_WIDTH-1:0]                                    mem_cs_n,
  output logic [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_ODT_WIDTH-1:0]                                   mem_odt,
  output logic [1:0]                                                                                           mem_reset_n,
  output logic [1:0]                                                                                           mem_par,
  input  logic [1:0]                                                                                           mem_alert_n,
  input  logic [1:0]                                                                                           mem_oct_rzqin,
  inout  wire  [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQ_WIDTH-1:0]                                    mem_dq,
  inout  wire  [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQS_WIDTH-1:0]                                   mem_dqs,
  inout  wire  [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQS_WIDTH-1:0]                                   mem_dqs_n,
  inout  wire  [1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DBI_WIDTH-1:0]                                   mem_dbi_n,

  // --- PIPE mode PHY interface for simulation (16 lanes) ---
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

  // --- Interrupts ---
  output logic                          p0_fault_irq,
  output logic                          p1_violation_irq,

  // --- Status ---
  output logic                          p0_link_up,
  output logic                          p1_link_up,
  output logic [3:0]                    spdm_state_out,
  output logic                          spdm_session_active
);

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

  // HDM AXI-MM Channel 1 - not present in CXLx16 IP, tie off for SAT interceptor/mc_top
  logic                 ip2hdm1_awvalid; assign ip2hdm1_awvalid = 1'b0;
  logic [7:0]           ip2hdm1_awid;    assign ip2hdm1_awid    = '0;
  logic [51:0]          ip2hdm1_awaddr;  assign ip2hdm1_awaddr  = '0;
  logic [9:0]           ip2hdm1_awlen;   assign ip2hdm1_awlen   = '0;
  logic [3:0]           ip2hdm1_awregion;assign ip2hdm1_awregion= '0;
  logic                 ip2hdm1_awuser;  assign ip2hdm1_awuser  = '0;
  logic [2:0]           ip2hdm1_awsize;  assign ip2hdm1_awsize  = '0;
  logic [1:0]           ip2hdm1_awburst; assign ip2hdm1_awburst = '0;
  logic [2:0]           ip2hdm1_awprot;  assign ip2hdm1_awprot  = '0;
  logic [3:0]           ip2hdm1_awqos;   assign ip2hdm1_awqos   = '0;
  logic [3:0]           ip2hdm1_awcache; assign ip2hdm1_awcache = '0;
  logic [1:0]           ip2hdm1_awlock;  assign ip2hdm1_awlock  = '0;
  logic                 hdm2ip1_awready;
  logic                 ip2hdm1_wvalid;  assign ip2hdm1_wvalid  = 1'b0;
  logic [511:0]         ip2hdm1_wdata;   assign ip2hdm1_wdata   = '0;
  logic [63:0]          ip2hdm1_wstrb;   assign ip2hdm1_wstrb   = '0;
  logic                 ip2hdm1_wlast;   assign ip2hdm1_wlast   = '0;
  logic                 ip2hdm1_wuser;   assign ip2hdm1_wuser   = '0;
  logic                 hdm2ip1_wready;
  logic                 hdm2ip1_bvalid;
  logic [7:0]           hdm2ip1_bid;
  logic                 hdm2ip1_buser;
  logic [1:0]           hdm2ip1_bresp;
  logic                 ip2hdm1_bready;  assign ip2hdm1_bready  = 1'b1;
  logic                 ip2hdm1_arvalid; assign ip2hdm1_arvalid = 1'b0;
  logic [7:0]           ip2hdm1_arid;    assign ip2hdm1_arid    = '0;
  logic [51:0]          ip2hdm1_araddr;  assign ip2hdm1_araddr  = '0;
  logic [9:0]           ip2hdm1_arlen;   assign ip2hdm1_arlen   = '0;
  logic [3:0]           ip2hdm1_arregion;assign ip2hdm1_arregion= '0;
  logic                 ip2hdm1_aruser;  assign ip2hdm1_aruser  = '0;
  logic [2:0]           ip2hdm1_arsize;  assign ip2hdm1_arsize  = '0;
  logic [1:0]           ip2hdm1_arburst; assign ip2hdm1_arburst = '0;
  logic [2:0]           ip2hdm1_arprot;  assign ip2hdm1_arprot  = '0;
  logic [3:0]           ip2hdm1_arqos;   assign ip2hdm1_arqos   = '0;
  logic [3:0]           ip2hdm1_arcache; assign ip2hdm1_arcache = '0;
  logic [1:0]           ip2hdm1_arlock;  assign ip2hdm1_arlock  = '0;
  logic                 hdm2ip1_arready;
  logic                 hdm2ip1_rvalid;
  logic                 hdm2ip1_rlast;
  logic [7:0]           hdm2ip1_rid;
  logic [511:0]         hdm2ip1_rdata;
  logic                 hdm2ip1_ruser;
  logic [1:0]           hdm2ip1_rresp;
  logic                 ip2hdm1_rready;  assign ip2hdm1_rready  = 1'b1;

  // Post-interceptor AXI-MM (interceptor -> mc_top)
  logic                 mc0_awvalid, mc0_wvalid, mc0_bready, mc0_arvalid, mc0_rready;
  logic [7:0]           mc0_awid, mc0_arid;
  logic [51:0]          mc0_awaddr, mc0_araddr;
  logic [9:0]           mc0_awlen, mc0_arlen;
  logic [3:0]           mc0_awregion, mc0_arregion;
  logic                 mc0_awuser, mc0_aruser;
  logic [2:0]           mc0_awsize, mc0_arsize;
  logic [1:0]           mc0_awburst, mc0_arburst;
  logic [2:0]           mc0_awprot, mc0_arprot;
  logic [3:0]           mc0_awqos, mc0_arqos;
  logic [3:0]           mc0_awcache, mc0_arcache;
  logic [1:0]           mc0_awlock, mc0_arlock;
  logic                 mc0_awready, mc0_arready;
  logic [511:0]         mc0_wdata;
  logic [63:0]          mc0_wstrb;
  logic                 mc0_wlast, mc0_wuser, mc0_wready;
  logic                 mc0_bvalid;
  logic [7:0]           mc0_bid;
  logic                 mc0_buser;
  logic [1:0]           mc0_bresp;
  logic                 mc0_rvalid, mc0_rlast;
  logic [7:0]           mc0_rid;
  logic [511:0]         mc0_rdata;
  logic                 mc0_ruser;
  logic [1:0]           mc0_rresp;

  // Post-SAT-interceptor AXI-MM (SAT interceptor -> mc_top ch1)
  logic                 mc1_awvalid, mc1_wvalid, mc1_bready, mc1_arvalid, mc1_rready;
  logic [7:0]           mc1_awid, mc1_arid;
  logic [51:0]          mc1_awaddr, mc1_araddr;
  logic [9:0]           mc1_awlen, mc1_arlen;
  logic [3:0]           mc1_awregion, mc1_arregion;
  logic                 mc1_awuser, mc1_aruser;
  logic [2:0]           mc1_awsize, mc1_arsize;
  logic [1:0]           mc1_awburst, mc1_arburst;
  logic [2:0]           mc1_awprot, mc1_arprot;
  logic [3:0]           mc1_awqos, mc1_arqos;
  logic [3:0]           mc1_awcache, mc1_arcache;
  logic [1:0]           mc1_awlock, mc1_arlock;
  logic                 mc1_awready, mc1_arready;
  logic [511:0]         mc1_wdata;
  logic [63:0]          mc1_wstrb;
  logic                 mc1_wlast, mc1_wuser, mc1_wready;
  logic                 mc1_bvalid;
  logic [7:0]           mc1_bid;
  logic                 mc1_buser;
  logic [1:0]           mc1_bresp;
  logic                 mc1_rvalid, mc1_rlast;
  logic [7:0]           mc1_rid;
  logic [511:0]         mc1_rdata;
  logic                 mc1_ruser;
  logic [1:0]           mc1_rresp;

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

  // CAFU AXI-MM (device-to-host coherent access, Port 0)
  // Directly tie off for now - accelerator AFU not yet implemented
  logic [11:0]          cafu2ip_aximm0_awid;
  logic [63:0]          cafu2ip_aximm0_awaddr;
  // ... (many signals, tied off below)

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
  // CEU signals
  //==========================================================================
  logic                          ceu_req_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   ceu_req_addr;
  logic                          ceu_req_is_cxl;
  logic [2:0]                    ceu_req_access_type;
  logic                          ceu_req_ready;
  logic                          ceu_rsp_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   ceu_rsp_addr;
  logic                          ceu_rsp_fault;
  ceu_status_t                   ceu_rsp_status;
  logic                          ceu_rsp_ready;
  shadow_reg_entry_t             shadow_regs [SHADOW_REG_COUNT];

  // SPDM signals
  logic [CAP_TOKEN_WIDTH-1:0]    spdm_derived_key;
  logic                          spdm_key_valid;
  logic [255:0]                  spdm_session_key;
  logic                          spdm_session_established;
  logic [3:0]                    spdm_state;
  logic                          spdm_error;

  //==========================================================================
  // Tie-off defaults
  //==========================================================================
  assign dev_serial_num       = 64'hCAFC_CA10_0001_0001;
  assign dev_serial_num_valid = 1'b1;
  assign mc2ip_memsize        = 64'h0000_0002_0000_0000; // 8 GB (2 x 4 GB DDR)
  // Do NOT force mc2ip sr_status to "ready" - this causes the CXL IP to
  // attempt HDM init which deadlocks when mc_top can't respond (no DDR4).
  // Let mc_top report actual EMIF status (not-ready). CXL IP will still
  // enumerate on PCIe without active HDM.
  assign cafu2ip_quiesce_ack  = ip2cafu_quiesce_req; // Immediate ack
  assign cafu2ip_csr0_cfg_if  = '0;

  // Status outputs
  assign p0_link_up           = pll_lock & cxl_warm_rst_n;
  assign p1_link_up           = pll_lock & cxl_warm_rst_n;
  assign spdm_state_out       = spdm_state;
  assign spdm_session_active  = spdm_session_established;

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
    // axistd1/axisth1 not present in this CXLx16 IP variant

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

    // --- HDM AXI-MM Channel 1 not present in CXLx16 IP ---
    // Port 1 (Type 3/SAT) shares HDM channel 0 via address-based routing
    // in the interceptor. The SAT module operates on the same memory path.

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
  // Port 0: CEU Interceptor (Capability Token Verification)
  //==========================================================================
  // Sits between CXL IP's ip2hdm_aximm0 and mc_top channel 0.
  // Every host memory request has its address verified by the CEU.
  //==========================================================================

  capcxl_hdm_interceptor u_p0_interceptor (
    .clk                (ip2hdm_clk),
    .rst_n              (ip2hdm_reset_n),

    // CXL IP side (ip2hdm_aximm0)
    .ip_awvalid         (ip2hdm0_awvalid),
    .ip_awid            (ip2hdm0_awid),
    .ip_awaddr          (ip2hdm0_awaddr),
    .ip_awlen           (ip2hdm0_awlen),
    .ip_awregion        (ip2hdm0_awregion),
    .ip_awuser          (ip2hdm0_awuser),
    .ip_awsize          (ip2hdm0_awsize),
    .ip_awburst         (ip2hdm0_awburst),
    .ip_awprot          (ip2hdm0_awprot),
    .ip_awqos           (ip2hdm0_awqos),
    .ip_awcache         (ip2hdm0_awcache),
    .ip_awlock          (ip2hdm0_awlock),
    .ip_awready         (hdm2ip0_awready),
    .ip_wvalid          (ip2hdm0_wvalid),
    .ip_wdata           (ip2hdm0_wdata),
    .ip_wstrb           (ip2hdm0_wstrb),
    .ip_wlast           (ip2hdm0_wlast),
    .ip_wuser           (ip2hdm0_wuser),
    .ip_wready          (hdm2ip0_wready),
    .ip_bvalid          (hdm2ip0_bvalid),
    .ip_bid             (hdm2ip0_bid),
    .ip_buser           (hdm2ip0_buser),
    .ip_bresp           (hdm2ip0_bresp),
    .ip_bready          (ip2hdm0_bready),
    .ip_arvalid         (ip2hdm0_arvalid),
    .ip_arid            (ip2hdm0_arid),
    .ip_araddr          (ip2hdm0_araddr),
    .ip_arlen           (ip2hdm0_arlen),
    .ip_arregion        (ip2hdm0_arregion),
    .ip_aruser          (ip2hdm0_aruser),
    .ip_arsize          (ip2hdm0_arsize),
    .ip_arburst         (ip2hdm0_arburst),
    .ip_arprot          (ip2hdm0_arprot),
    .ip_arqos           (ip2hdm0_arqos),
    .ip_arcache         (ip2hdm0_arcache),
    .ip_arlock          (ip2hdm0_arlock),
    .ip_arready         (hdm2ip0_arready),
    .ip_rvalid          (hdm2ip0_rvalid),
    .ip_rlast           (hdm2ip0_rlast),
    .ip_rid             (hdm2ip0_rid),
    .ip_rdata           (hdm2ip0_rdata),
    .ip_ruser           (hdm2ip0_ruser),
    .ip_rresp           (hdm2ip0_rresp),
    .ip_rready          (ip2hdm0_rready),

    // mc_top side (post-verification)
    .mc_awvalid         (mc0_awvalid),
    .mc_awid            (mc0_awid),
    .mc_awaddr          (mc0_awaddr),
    .mc_awlen           (mc0_awlen),
    .mc_awregion        (mc0_awregion),
    .mc_awuser          (mc0_awuser),
    .mc_awsize          (mc0_awsize),
    .mc_awburst         (mc0_awburst),
    .mc_awprot          (mc0_awprot),
    .mc_awqos           (mc0_awqos),
    .mc_awcache         (mc0_awcache),
    .mc_awlock          (mc0_awlock),
    .mc_awready         (mc0_awready),
    .mc_wvalid          (mc0_wvalid),
    .mc_wdata           (mc0_wdata),
    .mc_wstrb           (mc0_wstrb),
    .mc_wlast           (mc0_wlast),
    .mc_wuser           (mc0_wuser),
    .mc_wready          (mc0_wready),
    .mc_bvalid          (mc0_bvalid),
    .mc_bid             (mc0_bid),
    .mc_buser           (mc0_buser),
    .mc_bresp           (mc0_bresp),
    .mc_bready          (mc0_bready),
    .mc_arvalid         (mc0_arvalid),
    .mc_arid            (mc0_arid),
    .mc_araddr          (mc0_araddr),
    .mc_arlen           (mc0_arlen),
    .mc_arregion        (mc0_arregion),
    .mc_aruser          (mc0_aruser),
    .mc_arsize          (mc0_arsize),
    .mc_arburst         (mc0_arburst),
    .mc_arprot          (mc0_arprot),
    .mc_arqos           (mc0_arqos),
    .mc_arcache         (mc0_arcache),
    .mc_arlock          (mc0_arlock),
    .mc_arready         (mc0_arready),
    .mc_rvalid          (mc0_rvalid),
    .mc_rlast           (mc0_rlast),
    .mc_rid             (mc0_rid),
    .mc_rdata           (mc0_rdata),
    .mc_ruser           (mc0_ruser),
    .mc_rresp           (mc0_rresp),
    .mc_rready          (mc0_rready),

    // CEU interface
    .ceu_req_valid      (ceu_req_valid),
    .ceu_req_addr       (ceu_req_addr),
    .ceu_req_is_cxl     (ceu_req_is_cxl),
    .ceu_req_access_type(ceu_req_access_type),
    .ceu_req_ready      (ceu_req_ready),
    .ceu_rsp_valid      (ceu_rsp_valid),
    .ceu_rsp_addr       (ceu_rsp_addr),
    .ceu_rsp_fault      (ceu_rsp_fault),
    .ceu_rsp_status     (ceu_rsp_status),
    .ceu_rsp_ready      (ceu_rsp_ready),

    .fault_irq          (p0_fault_irq)
  );

  //==========================================================================
  // Port 1: SAT Interceptor (Multi-Host Access Control)
  //==========================================================================
  // Sits between CXL IP's ip2hdm_aximm1 and mc_top channel 1.
  // Every host memory request is checked against the SAT table.
  // The SAT configuration MMIO is routed from CAFU AVMM address space.
  //==========================================================================

  // SAT config MMIO (upper CAFU AVMM address range, offset 0x1000+)
  // Route SAT config through a separate address decode from CAFU AVMM
  logic [15:0]  sat_cfg_address;
  logic         sat_cfg_read;
  logic         sat_cfg_write;
  logic [63:0]  sat_cfg_writedata;
  logic [63:0]  sat_cfg_readdata;
  logic         sat_cfg_readdatavalid;
  logic         sat_cfg_waitrequest;

  // SAT config is accessed via CAFU AVMM when address >= 0x1000
  assign sat_cfg_address   = ip2cafu_avmm_address[15:0];
  assign sat_cfg_read      = ip2cafu_avmm_read  && (ip2cafu_avmm_address[15:12] == 4'h1);
  assign sat_cfg_write     = ip2cafu_avmm_write && (ip2cafu_avmm_address[15:12] == 4'h1);
  assign sat_cfg_writedata = ip2cafu_avmm_writedata;

  // Host ID: extracted from PF1 bus number (set during CXL enumeration)
  logic [15:0] p1_host_id;
  assign p1_host_id = 16'h0001; // Default host 1; real design uses CXL requester ID

  capcxl_sat_interceptor u_p1_interceptor (
    .clk                (ip2hdm_clk),
    .rst_n              (ip2hdm_reset_n),

    // CXL IP side (ip2hdm_aximm1)
    .ip_awvalid         (ip2hdm1_awvalid),
    .ip_awid            (ip2hdm1_awid),
    .ip_awaddr          (ip2hdm1_awaddr),
    .ip_awlen           (ip2hdm1_awlen),
    .ip_awregion        (ip2hdm1_awregion),
    .ip_awuser          (ip2hdm1_awuser),
    .ip_awsize          (ip2hdm1_awsize),
    .ip_awburst         (ip2hdm1_awburst),
    .ip_awprot          (ip2hdm1_awprot),
    .ip_awqos           (ip2hdm1_awqos),
    .ip_awcache         (ip2hdm1_awcache),
    .ip_awlock          (ip2hdm1_awlock),
    .ip_awready         (hdm2ip1_awready),
    .ip_wvalid          (ip2hdm1_wvalid),
    .ip_wdata           (ip2hdm1_wdata),
    .ip_wstrb           (ip2hdm1_wstrb),
    .ip_wlast           (ip2hdm1_wlast),
    .ip_wuser           (ip2hdm1_wuser),
    .ip_wready          (hdm2ip1_wready),
    .ip_bvalid          (hdm2ip1_bvalid),
    .ip_bid             (hdm2ip1_bid),
    .ip_buser           (hdm2ip1_buser),
    .ip_bresp           (hdm2ip1_bresp),
    .ip_bready          (ip2hdm1_bready),
    .ip_arvalid         (ip2hdm1_arvalid),
    .ip_arid            (ip2hdm1_arid),
    .ip_araddr          (ip2hdm1_araddr),
    .ip_arlen           (ip2hdm1_arlen),
    .ip_arregion        (ip2hdm1_arregion),
    .ip_aruser          (ip2hdm1_aruser),
    .ip_arsize          (ip2hdm1_arsize),
    .ip_arburst         (ip2hdm1_arburst),
    .ip_arprot          (ip2hdm1_arprot),
    .ip_arqos           (ip2hdm1_arqos),
    .ip_arcache         (ip2hdm1_arcache),
    .ip_arlock          (ip2hdm1_arlock),
    .ip_arready         (hdm2ip1_arready),
    .ip_rvalid          (hdm2ip1_rvalid),
    .ip_rlast           (hdm2ip1_rlast),
    .ip_rid             (hdm2ip1_rid),
    .ip_rdata           (hdm2ip1_rdata),
    .ip_ruser           (hdm2ip1_ruser),
    .ip_rresp           (hdm2ip1_rresp),
    .ip_rready          (ip2hdm1_rready),

    // mc_top side (post-SAT-verification)
    .mc_awvalid         (mc1_awvalid),
    .mc_awid            (mc1_awid),
    .mc_awaddr          (mc1_awaddr),
    .mc_awlen           (mc1_awlen),
    .mc_awregion        (mc1_awregion),
    .mc_awuser          (mc1_awuser),
    .mc_awsize          (mc1_awsize),
    .mc_awburst         (mc1_awburst),
    .mc_awprot          (mc1_awprot),
    .mc_awqos           (mc1_awqos),
    .mc_awcache         (mc1_awcache),
    .mc_awlock          (mc1_awlock),
    .mc_awready         (mc1_awready),
    .mc_wvalid          (mc1_wvalid),
    .mc_wdata           (mc1_wdata),
    .mc_wstrb           (mc1_wstrb),
    .mc_wlast           (mc1_wlast),
    .mc_wuser           (mc1_wuser),
    .mc_wready          (mc1_wready),
    .mc_bvalid          (mc1_bvalid),
    .mc_bid             (mc1_bid),
    .mc_buser           (mc1_buser),
    .mc_bresp           (mc1_bresp),
    .mc_bready          (mc1_bready),
    .mc_arvalid         (mc1_arvalid),
    .mc_arid            (mc1_arid),
    .mc_araddr          (mc1_araddr),
    .mc_arlen           (mc1_arlen),
    .mc_arregion        (mc1_arregion),
    .mc_aruser          (mc1_aruser),
    .mc_arsize          (mc1_arsize),
    .mc_arburst         (mc1_arburst),
    .mc_arprot          (mc1_arprot),
    .mc_arqos           (mc1_arqos),
    .mc_arcache         (mc1_arcache),
    .mc_arlock          (mc1_arlock),
    .mc_arready         (mc1_arready),
    .mc_rvalid          (mc1_rvalid),
    .mc_rlast           (mc1_rlast),
    .mc_rid             (mc1_rid),
    .mc_rdata           (mc1_rdata),
    .mc_ruser           (mc1_ruser),
    .mc_rresp           (mc1_rresp),
    .mc_rready          (mc1_rready),

    // Host ID
    .host_id            (p1_host_id),

    // SAT config MMIO
    .sat_cfg_address       (sat_cfg_address),
    .sat_cfg_read          (sat_cfg_read),
    .sat_cfg_write         (sat_cfg_write),
    .sat_cfg_writedata     (sat_cfg_writedata),
    .sat_cfg_readdata      (sat_cfg_readdata),
    .sat_cfg_readdatavalid (sat_cfg_readdatavalid),
    .sat_cfg_waitrequest   (sat_cfg_waitrequest),

    .violation_irq      (p1_violation_irq)
  );

  //==========================================================================
  // Capability Extension Unit (CEU)
  //==========================================================================
  capability_extension_unit u_ceu (
    .clk                (ip2hdm_clk),
    .rst_n              (ip2hdm_reset_n),

    // Inline verification path (from interceptor)
    .req_valid          (ceu_req_valid),
    .req_addr           (ceu_req_addr),
    .req_is_cxl         (ceu_req_is_cxl),
    .req_access_type    (ceu_req_access_type),
    .req_ready          (ceu_req_ready),
    .rsp_valid          (ceu_rsp_valid),
    .rsp_addr           (ceu_rsp_addr),
    .rsp_fault          (ceu_rsp_fault),
    .rsp_status         (ceu_rsp_status),
    .rsp_ready          (ceu_rsp_ready),

    // Shadow registers
    .shadow_regs        (shadow_regs),

    // MMIO doorbell (from CAFU AVMM)
    .avmm_address       (ip2cafu_avmm_address[15:0]),
    .avmm_read          (ip2cafu_avmm_read),
    .avmm_write         (ip2cafu_avmm_write),
    .avmm_writedata     (ip2cafu_avmm_writedata),
    .avmm_byteenable    (ip2cafu_avmm_byteenable),
    .avmm_readdata      (cafu2ip_avmm_readdata),
    .avmm_readdatavalid (cafu2ip_avmm_readdatavalid),
    .avmm_waitrequest   (cafu2ip_avmm_waitrequest),

    // SPDM-derived key
    .spdm_derived_key   (spdm_derived_key),
    .spdm_key_valid     (spdm_key_valid),

    .fault_irq          () // Fault already reported via interceptor
  );

  //==========================================================================
  // SPDM Engine (Secure Key Establishment via DOE Mailbox)
  //==========================================================================
  capcxl_spdm_engine u_spdm (
    .clk                    (ip2csr_avmm_clk),
    .rst_n                  (ip2csr_avmm_rstn),

    // DOE mailbox (from CXL IP CSR AVMM)
    .doe_avmm_address       (ip2csr_avmm_address),
    .doe_avmm_read          (ip2csr_avmm_read),
    .doe_avmm_write         (ip2csr_avmm_write),
    .doe_avmm_writedata     (ip2csr_avmm_writedata),
    .doe_avmm_byteenable    (ip2csr_avmm_byteenable),
    .doe_avmm_readdata      (csr2ip_avmm_readdata),
    .doe_avmm_readdatavalid (csr2ip_avmm_readdatavalid),
    .doe_avmm_waitrequest   (csr2ip_avmm_waitrequest),

    // Key output to CEU
    .spdm_derived_key       (spdm_derived_key),
    .spdm_key_valid         (spdm_key_valid),

    // Session key
    .spdm_session_key       (spdm_session_key),
    .spdm_session_established(spdm_session_established),

    // Device identity
    .dev_serial_num         (dev_serial_num),
    .dev_serial_num_valid   (dev_serial_num_valid),

    // Status
    .spdm_state             (spdm_state),
    .spdm_error             (spdm_error)
  );

  //==========================================================================
  // Near Memory Distributor (Port 0)
  //==========================================================================
  // Distributes CEU-verified requests across both DDR channels using
  // address-based interleaving (bit 7 = 128B interleave).
  // This doubles memory bandwidth for the Type 2 accelerator path.
  //==========================================================================

  // Distributor output signals (to mc_top channels)
  logic                 nmd0_awvalid, nmd0_wvalid, nmd0_bready, nmd0_arvalid, nmd0_rready;
  logic [7:0]           nmd0_awid, nmd0_arid;
  logic [51:0]          nmd0_awaddr, nmd0_araddr;
  logic [9:0]           nmd0_awlen, nmd0_arlen;
  logic [3:0]           nmd0_awregion, nmd0_arregion;
  logic                 nmd0_awuser, nmd0_aruser;
  logic [2:0]           nmd0_awsize, nmd0_arsize;
  logic [1:0]           nmd0_awburst, nmd0_arburst;
  logic [2:0]           nmd0_awprot, nmd0_arprot;
  logic [3:0]           nmd0_awqos, nmd0_arqos;
  logic [3:0]           nmd0_awcache, nmd0_arcache;
  logic [1:0]           nmd0_awlock, nmd0_arlock;
  logic                 nmd0_awready, nmd0_arready;
  logic [511:0]         nmd0_wdata;
  logic [63:0]          nmd0_wstrb;
  logic                 nmd0_wlast, nmd0_wuser, nmd0_wready;
  logic                 nmd0_bvalid;
  logic [7:0]           nmd0_bid;
  logic                 nmd0_buser;
  logic [1:0]           nmd0_bresp;
  logic                 nmd0_rvalid, nmd0_rlast;
  logic [7:0]           nmd0_rid;
  logic [511:0]         nmd0_rdata;
  logic                 nmd0_ruser;
  logic [1:0]           nmd0_rresp;

  logic                 nmd1_awvalid, nmd1_wvalid, nmd1_bready, nmd1_arvalid, nmd1_rready;
  logic [7:0]           nmd1_awid, nmd1_arid;
  logic [51:0]          nmd1_awaddr, nmd1_araddr;
  logic [9:0]           nmd1_awlen, nmd1_arlen;
  logic [3:0]           nmd1_awregion, nmd1_arregion;
  logic                 nmd1_awuser, nmd1_aruser;
  logic [2:0]           nmd1_awsize, nmd1_arsize;
  logic [1:0]           nmd1_awburst, nmd1_arburst;
  logic [2:0]           nmd1_awprot, nmd1_arprot;
  logic [3:0]           nmd1_awqos, nmd1_arqos;
  logic [3:0]           nmd1_awcache, nmd1_arcache;
  logic [1:0]           nmd1_awlock, nmd1_arlock;
  logic                 nmd1_awready, nmd1_arready;
  logic [511:0]         nmd1_wdata;
  logic [63:0]          nmd1_wstrb;
  logic                 nmd1_wlast, nmd1_wuser, nmd1_wready;
  logic                 nmd1_bvalid;
  logic [7:0]           nmd1_bid;
  logic                 nmd1_buser;
  logic [1:0]           nmd1_bresp;
  logic                 nmd1_rvalid, nmd1_rlast;
  logic [7:0]           nmd1_rid;
  logic [511:0]         nmd1_rdata;
  logic                 nmd1_ruser;
  logic [1:0]           nmd1_rresp;

  capcxl_near_mem_distributor #(
    .AXI_ADDR_WIDTH  (52),
    .AXI_ID_WIDTH    (8),
    .AXI_LEN_WIDTH   (10),
    .AXI_DATA_WIDTH  (512),
    .AXI_STRB_WIDTH  (64),
    .INTERLEAVE_BIT  (NMD_INTERLEAVE_BIT)
  ) u_nmd (
    .clk             (ip2hdm_clk),
    .rst_n           (ip2hdm_reset_n),

    // Upstream: from CEU interceptor
    .up_awvalid(mc0_awvalid), .up_awid(mc0_awid), .up_awaddr(mc0_awaddr),
    .up_awlen(mc0_awlen), .up_awregion(mc0_awregion), .up_awuser(mc0_awuser),
    .up_awsize(mc0_awsize), .up_awburst(mc0_awburst), .up_awprot(mc0_awprot),
    .up_awqos(mc0_awqos), .up_awcache(mc0_awcache), .up_awlock(mc0_awlock),
    .up_awready(mc0_awready),
    .up_wvalid(mc0_wvalid), .up_wdata(mc0_wdata), .up_wstrb(mc0_wstrb),
    .up_wlast(mc0_wlast), .up_wuser(mc0_wuser), .up_wready(mc0_wready),
    .up_bvalid(mc0_bvalid), .up_bid(mc0_bid), .up_buser(mc0_buser),
    .up_bresp(mc0_bresp), .up_bready(mc0_bready),
    .up_arvalid(mc0_arvalid), .up_arid(mc0_arid), .up_araddr(mc0_araddr),
    .up_arlen(mc0_arlen), .up_arregion(mc0_arregion), .up_aruser(mc0_aruser),
    .up_arsize(mc0_arsize), .up_arburst(mc0_arburst), .up_arprot(mc0_arprot),
    .up_arqos(mc0_arqos), .up_arcache(mc0_arcache), .up_arlock(mc0_arlock),
    .up_arready(mc0_arready),
    .up_rvalid(mc0_rvalid), .up_rlast(mc0_rlast), .up_rid(mc0_rid),
    .up_rdata(mc0_rdata), .up_ruser(mc0_ruser), .up_rresp(mc0_rresp),
    .up_rready(mc0_rready),

    // Downstream ch0: to mc_top channel 0
    .dn0_awvalid(nmd0_awvalid), .dn0_awid(nmd0_awid), .dn0_awaddr(nmd0_awaddr),
    .dn0_awlen(nmd0_awlen), .dn0_awregion(nmd0_awregion), .dn0_awuser(nmd0_awuser),
    .dn0_awsize(nmd0_awsize), .dn0_awburst(nmd0_awburst), .dn0_awprot(nmd0_awprot),
    .dn0_awqos(nmd0_awqos), .dn0_awcache(nmd0_awcache), .dn0_awlock(nmd0_awlock),
    .dn0_awready(nmd0_awready),
    .dn0_wvalid(nmd0_wvalid), .dn0_wdata(nmd0_wdata), .dn0_wstrb(nmd0_wstrb),
    .dn0_wlast(nmd0_wlast), .dn0_wuser(nmd0_wuser), .dn0_wready(nmd0_wready),
    .dn0_bvalid(nmd0_bvalid), .dn0_bid(nmd0_bid), .dn0_buser(nmd0_buser),
    .dn0_bresp(nmd0_bresp), .dn0_bready(nmd0_bready),
    .dn0_arvalid(nmd0_arvalid), .dn0_arid(nmd0_arid), .dn0_araddr(nmd0_araddr),
    .dn0_arlen(nmd0_arlen), .dn0_arregion(nmd0_arregion), .dn0_aruser(nmd0_aruser),
    .dn0_arsize(nmd0_arsize), .dn0_arburst(nmd0_arburst), .dn0_arprot(nmd0_arprot),
    .dn0_arqos(nmd0_arqos), .dn0_arcache(nmd0_arcache), .dn0_arlock(nmd0_arlock),
    .dn0_arready(nmd0_arready),
    .dn0_rvalid(nmd0_rvalid), .dn0_rlast(nmd0_rlast), .dn0_rid(nmd0_rid),
    .dn0_rdata(nmd0_rdata), .dn0_ruser(nmd0_ruser), .dn0_rresp(nmd0_rresp),
    .dn0_rready(nmd0_rready),

    // Downstream ch1: to mc_top channel 1
    .dn1_awvalid(nmd1_awvalid), .dn1_awid(nmd1_awid), .dn1_awaddr(nmd1_awaddr),
    .dn1_awlen(nmd1_awlen), .dn1_awregion(nmd1_awregion), .dn1_awuser(nmd1_awuser),
    .dn1_awsize(nmd1_awsize), .dn1_awburst(nmd1_awburst), .dn1_awprot(nmd1_awprot),
    .dn1_awqos(nmd1_awqos), .dn1_awcache(nmd1_awcache), .dn1_awlock(nmd1_awlock),
    .dn1_awready(nmd1_awready),
    .dn1_wvalid(nmd1_wvalid), .dn1_wdata(nmd1_wdata), .dn1_wstrb(nmd1_wstrb),
    .dn1_wlast(nmd1_wlast), .dn1_wuser(nmd1_wuser), .dn1_wready(nmd1_wready),
    .dn1_bvalid(nmd1_bvalid), .dn1_bid(nmd1_bid), .dn1_buser(nmd1_buser),
    .dn1_bresp(nmd1_bresp), .dn1_bready(nmd1_bready),
    .dn1_arvalid(nmd1_arvalid), .dn1_arid(nmd1_arid), .dn1_araddr(nmd1_araddr),
    .dn1_arlen(nmd1_arlen), .dn1_arregion(nmd1_arregion), .dn1_aruser(nmd1_aruser),
    .dn1_arsize(nmd1_arsize), .dn1_arburst(nmd1_arburst), .dn1_arprot(nmd1_arprot),
    .dn1_arqos(nmd1_arqos), .dn1_arcache(nmd1_arcache), .dn1_arlock(nmd1_arlock),
    .dn1_arready(nmd1_arready),
    .dn1_rvalid(nmd1_rvalid), .dn1_rlast(nmd1_rlast), .dn1_rid(nmd1_rid),
    .dn1_rdata(nmd1_rdata), .dn1_ruser(nmd1_ruser), .dn1_rresp(nmd1_rresp),
    .dn1_rready(nmd1_rready)
  );

  //==========================================================================
  // DDR Memory Controller (mc_top)
  //==========================================================================
  // mc_top handles 2 channels of DDR4 via EMIF.
  // Channel 0: NMD-interleaved even addresses (post-CEU verification)
  // Channel 1: NMD-interleaved odd addresses (post-CEU verification)
  //
  // mc_top uses packed arrays indexed by [MCTOP_MC_CHANNEL-1:0].
  // We connect the NMD outputs into the packed array format.
  //==========================================================================

  // EMIF signals (from DDR4 EMIF IP)
  logic [1:0] emifclk;
  logic [1:0] emifresetn;
  logic [1:0] emif_pll_locked;
  logic [1:0] emif_reset_done;
  logic [1:0] emif_cal_success;
  logic [1:0] emif_cal_fail;
  logic [1:0] emif2hdm_avmm_ready;

  // EMIF AVMM (mc_top <-> mc_emif_avmm, packed [MCTOP_MC_CHANNEL-1:0])
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_DATA_WIDTH-1:0]   hdm2emif_writedata;
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BE_WIDTH-1:0]     hdm2emif_byteenable;
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_MEMCNTRL_ADDR_WIDTH-1:0]   hdm2emif_address;  // 46-bit from mc_top
  logic [1:0]       hdm2emif_write;
  logic [1:0]       hdm2emif_read;
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_DATA_WIDTH-1:0]   emif2hdm_readdata;
  logic [1:0]       emif2hdm_readdatavalid;

  // Truncated address and constant burstcount for mc_emif_avmm (27-bit address, burst=1)
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0]   emif_amm_address;
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BURST_WIDTH-1:0]  emif_amm_burstcount;

  generate
    for (genvar ch = 0; ch < 2; ch++) begin : gen_emif_addr
      assign emif_amm_address[ch]    = hdm2emif_address[ch][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0];
      assign emif_amm_burstcount[ch] = {{(ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BURST_WIDTH-1){1'b0}}, 1'b1};
    end
  endgenerate

  mc_top u_mc_top (
    .ipclk                              (ip2hdm_clk),
    .ipresetn                           (ip2hdm_reset_n),
    .emif_avmm_1_axi_0                  (1'b0), // AXI mode

    // MC status - mc_top reports actual EMIF calibration state
    .mc_sr_status_ipclk                 ({mc2ip_1_sr_status, mc2ip_0_sr_status}),
    .mc_err_cnt_ipclk                   (),

    // Channel 0/1 write address (from near memory distributor)
    .ip2hdm_aximm_awvalid               ({nmd1_awvalid,  nmd0_awvalid}),
    .ip2hdm_aximm_awid                  ({nmd1_awid,     nmd0_awid}),
    .ip2hdm_aximm_awaddr                ({nmd1_awaddr,   nmd0_awaddr}),
    .ip2hdm_aximm_awlen                 ({nmd1_awlen,    nmd0_awlen}),
    .ip2hdm_aximm_awregion              ({nmd1_awregion, nmd0_awregion}),
    .ip2hdm_aximm_awuser                ({nmd1_awuser,   nmd0_awuser}),
    .ip2hdm_aximm_awsize                ({nmd1_awsize,   nmd0_awsize}),
    .ip2hdm_aximm_awburst               ({nmd1_awburst,  nmd0_awburst}),
    .ip2hdm_aximm_awprot                ({nmd1_awprot,   nmd0_awprot}),
    .ip2hdm_aximm_awqos                 ({nmd1_awqos,    nmd0_awqos}),
    .ip2hdm_aximm_awcache               ({nmd1_awcache,  nmd0_awcache}),
    .ip2hdm_aximm_awlock                ({nmd1_awlock,   nmd0_awlock}),
    .hdm2ip_aximm_awready               ({nmd1_awready,  nmd0_awready}),

    // Channel write data
    .ip2hdm_aximm_wvalid                ({nmd1_wvalid,   nmd0_wvalid}),
    .ip2hdm_aximm_wdata                 ({nmd1_wdata,    nmd0_wdata}),
    .ip2hdm_aximm_wstrb                 ({nmd1_wstrb,    nmd0_wstrb}),
    .ip2hdm_aximm_wlast                 ({nmd1_wlast,    nmd0_wlast}),
    .ip2hdm_aximm_wuser                 ({nmd1_wuser,    nmd0_wuser}),
    .hdm2ip_aximm_wready                ({nmd1_wready,   nmd0_wready}),

    // Channel write response
    .hdm2ip_aximm_bvalid                ({nmd1_bvalid,   nmd0_bvalid}),
    .hdm2ip_aximm_bid                   ({nmd1_bid,      nmd0_bid}),
    .hdm2ip_aximm_buser                 ({nmd1_buser,    nmd0_buser}),
    .hdm2ip_aximm_bresp                 ({nmd1_bresp,    nmd0_bresp}),
    .ip2hdm_aximm_bready                ({nmd1_bready,   nmd0_bready}),

    // Channel read address
    .ip2hdm_aximm_arvalid               ({nmd1_arvalid,  nmd0_arvalid}),
    .ip2hdm_aximm_arid                  ({nmd1_arid,     nmd0_arid}),
    .ip2hdm_aximm_araddr                ({nmd1_araddr,   nmd0_araddr}),
    .ip2hdm_aximm_arlen                 ({nmd1_arlen,    nmd0_arlen}),
    .ip2hdm_aximm_arregion              ({nmd1_arregion, nmd0_arregion}),
    .ip2hdm_aximm_aruser                ({nmd1_aruser,   nmd0_aruser}),
    .ip2hdm_aximm_arsize                ({nmd1_arsize,   nmd0_arsize}),
    .ip2hdm_aximm_arburst               ({nmd1_arburst,  nmd0_arburst}),
    .ip2hdm_aximm_arprot                ({nmd1_arprot,   nmd0_arprot}),
    .ip2hdm_aximm_arqos                 ({nmd1_arqos,    nmd0_arqos}),
    .ip2hdm_aximm_arcache               ({nmd1_arcache,  nmd0_arcache}),
    .ip2hdm_aximm_arlock                ({nmd1_arlock,   nmd0_arlock}),
    .hdm2ip_aximm_arready               ({nmd1_arready,  nmd0_arready}),

    // Channel read response
    .hdm2ip_aximm_rvalid                ({nmd1_rvalid,   nmd0_rvalid}),
    .hdm2ip_aximm_rlast                 ({nmd1_rlast,    nmd0_rlast}),
    .hdm2ip_aximm_rid                   ({nmd1_rid,      nmd0_rid}),
    .hdm2ip_aximm_rdata                 ({nmd1_rdata,    nmd0_rdata}),
    .hdm2ip_aximm_ruser                 ({nmd1_ruser,    nmd0_ruser}),
    .hdm2ip_aximm_rresp                 ({nmd1_rresp,    nmd0_rresp}),
    .ip2hdm_aximm_rready                ({nmd1_rready,   nmd0_rready}),

    // EMIF interface (from DDR4 EMIF IP)
    .emifclk                            (emifclk),
    .emifresetn                         (emifresetn),
    .emif_pll_locked                    (emif_pll_locked),
    .emif_reset_done                    (emif_reset_done),
    .emif_cal_success                   (emif_cal_success),
    .emif_cal_fail                      (emif_cal_fail),
    .emif2hdm_avmm_ready_emifclk       (emif2hdm_avmm_ready),

    // EMIF AVMM outputs to DDR4 (to mc_emif_avmm)
    .hdm2emif_avmm_writedata_emifclk   (hdm2emif_writedata),
    .hdm2emif_avmm_byteenable_emifclk  (hdm2emif_byteenable),
    .hdm2emif_avmm_address_emifclk     (hdm2emif_address),
    .hdm2emif_avmm_write_emifclk       (hdm2emif_write),
    .hdm2emif_avmm_read_emifclk        (hdm2emif_read),

    // EMIF AVMM readback (from mc_emif_avmm)
    .emif2hdm_avmm_readdata_emifclk    (emif2hdm_readdata),
    .emif2hdm_avmm_readdatavalid_emifclk (emif2hdm_readdatavalid),

    // NOC AXI ports (unused - tie off inputs, leave outputs open)
    .noc2hdm_aximm_awready_emifclk     (2'b0),
    .noc2hdm_aximm_wready_emifclk      (2'b0),
    .noc2hdm_aximm_arready_emifclk     (2'b0),
    .noc2hdm_aximm_bresp_emifclk       ('0),
    .noc2hdm_aximm_bid_emifclk         ('0),
    .noc2hdm_aximm_buser_emifclk       ('0),
    .noc2hdm_aximm_bvalid_emifclk      (2'b0),
    .noc2hdm_aximm_rresp_emifclk       ('0),
    .noc2hdm_aximm_rdata_emifclk       ('0),
    .noc2hdm_aximm_rid_emifclk         ('0),
    .noc2hdm_aximm_rlast_emifclk       (2'b0),
    .noc2hdm_aximm_ruser_emifclk       ('0),
    .noc2hdm_aximm_rvalid_emifclk      (2'b0),
    .hdm2noc_aximm_awlen_emifclk       (),
    .hdm2noc_aximm_awregion_emifclk    (),
    .hdm2noc_aximm_awtop_emifclk       (),
    .hdm2noc_aximm_awburst_emifclk     (),
    .hdm2noc_aximm_awcache_emifclk     (),
    .hdm2noc_aximm_awlock_emifclk      (),
    .hdm2noc_aximm_awprot_emifclk      (),
    .hdm2noc_aximm_awqos_emifclk       (),
    .hdm2noc_aximm_awsize_emifclk      (),
    .hdm2noc_aximm_awaddr_emifclk      (),
    .hdm2noc_aximm_awid_emifclk        (),
    .hdm2noc_aximm_awuser_emifclk      (),
    .hdm2noc_aximm_awvalid_emifclk     (),
    .hdm2noc_aximm_wdata_emifclk       (),
    .hdm2noc_aximm_wlast_emifclk       (),
    .hdm2noc_aximm_wstrb_emifclk       (),
    .hdm2noc_aximm_wuser_emifclk       (),
    .hdm2noc_aximm_wvalid_emifclk      (),
    .hdm2noc_aximm_arlen_emifclk       (),
    .hdm2noc_aximm_arregion_emifclk    (),
    .hdm2noc_aximm_arburst_emifclk     (),
    .hdm2noc_aximm_arcache_emifclk     (),
    .hdm2noc_aximm_arlock_emifclk      (),
    .hdm2noc_aximm_arprot_emifclk      (),
    .hdm2noc_aximm_arqos_emifclk       (),
    .hdm2noc_aximm_arsize_emifclk      (),
    .hdm2noc_aximm_araddr_emifclk      (),
    .hdm2noc_aximm_arid_emifclk        (),
    .hdm2noc_aximm_aruser_emifclk      (),
    .hdm2noc_aximm_arvalid_emifclk     (),
    .hdm2noc_aximm_bready_emifclk      (),
    .hdm2noc_aximm_rready_emifclk      ()
  );

  //==========================================================================
  // DDR4 EMIF IP (mc_emif_avmm) - single instance handles both channels
  //==========================================================================

  mc_emif_avmm u_emif (
    .mem_refclk              (mem_refclk),
    .pll_locked              (emif_pll_locked),
    .local_reset_done        (emif_reset_done),
    .local_cal_success       (emif_cal_success),
    .local_cal_fail          (emif_cal_fail),
    .emif_usr_reset_n        (emifresetn),
    .emif_usr_clk            (emifclk),
    // DDR4 physical pins (packed [1:0] arrays)
    .mem_ck                  (mem_ck),
    .mem_ck_n                (mem_ck_n),
    .mem_a                   (mem_a),
    .mem_act_n               (mem_act_n),
    .mem_ba                  (mem_ba),
    .mem_bg                  (mem_bg),
    .mem_cke                 (mem_cke),
    .mem_cs_n                (mem_cs_n),
    .mem_odt                 (mem_odt),
    .mem_reset_n             (mem_reset_n),
    .mem_par                 (mem_par),
    .mem_alert_n             (mem_alert_n),
    .mem_dqs                 (mem_dqs),
    .mem_dqs_n               (mem_dqs_n),
    .mem_dq                  (mem_dq),
    .mem_dbi_n               (mem_dbi_n),
    .mem_oct_rzqin           (mem_oct_rzqin),
    // EMIF AVMM interface (from mc_top, address truncated to 27 bits)
    .emif_amm_burstcount     (emif_amm_burstcount),
    .emif_amm_address        (emif_amm_address),
    .emif_amm_writedata      (hdm2emif_writedata),
    .emif_amm_byteenable     (hdm2emif_byteenable),
    .emif_amm_write          (hdm2emif_write),
    .emif_amm_read           (hdm2emif_read),
    .emif_amm_readdata       (emif2hdm_readdata),
    .emif_amm_readdatavalid  (emif2hdm_readdatavalid),
    .emif_amm_ready          (emif2hdm_avmm_ready)
  );

endmodule
