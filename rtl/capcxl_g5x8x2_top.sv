// CapCXL: one CXLx16 endpoint, two interleaved HDM slices, two PCI functions.
// Both HDM slices -> HDM range check + SAT + decoded-capability CEU -> DDR.
// Slice selection is physical address bit 6, not PCI function selection.
// PF0 owns native CXL memory configuration and privileged policy registers.
// Metadata is provisioned by a trusted single-host management plane. This
// profile enforces context/range policy, not native pointer-capability tags.
// Legacy CEU/SPDM CSRs remain for compatibility; the LAM-token core is not
// the memory-path checker because its token bits do not survive host translation.
// The control ABI starts paused, with no SAT or CEU authority.

// Optional performance candidate. Keep the accepted single-read profile by
// default; deeper windows require a new full-board timing/CDC and hardware run.
`ifndef CAPCXL_SAT_LOOKUP_CACHE_ENTRIES
`define CAPCXL_SAT_LOOKUP_CACHE_ENTRIES 0
`endif
`ifndef CAPCXL_MC_READ_DEPTH
`define CAPCXL_MC_READ_DEPTH 1
`endif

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

  // CXL serial (x16)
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
  // Independent final release stages for PIO, BAR, PF0, SRAM, PF1, CEU, MC.
  logic [6:0] capcxl_reset_n;
  logic cxl_warm_rst_n, cxl_cold_rst_n;
  logic pll_lock;

  // HDM AXI-MM Channel 0 (CXL IP -> SRAM, Port 0 Type 2 accelerator path)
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

  // HDM AXI-MM Channel 1 (CXL IP -> DDR, Port 1 Type 3 expander path)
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

  // Post-interceptor AXI-MM (interceptor -> Type 2 SRAM)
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

  // Configuration interface
  logic [95:0]          cafu2ip_csr0_cfg_if;
  logic [6:0]           ip2cafu_csr0_cfg_if;

  // CAFU AVMM routed CapCXL CSR slaves
  logic [15:0]          ceu_avmm_address;
  logic                 ceu_avmm_read, ceu_avmm_write;
  logic [63:0]          ceu_avmm_writedata;
  logic [7:0]           ceu_avmm_byteenable;
  logic [63:0]          ceu_avmm_readdata;
  logic                 ceu_avmm_readdatavalid;
  logic                 ceu_avmm_waitrequest;

  logic [15:0]          sat_cfg_address;
  logic                 sat_cfg_read, sat_cfg_write;
  logic [63:0]          sat_cfg_writedata;
  logic [63:0]          sat_cfg_readdata;
  logic                 sat_cfg_readdatavalid;
  logic                 sat_cfg_waitrequest;

  // PF status
  logic [2:0]           pf0_max_payload_size, pf1_max_payload_size;
  logic                 pf0_bus_master_en, pf1_bus_master_en;
  logic                 pf0_memory_access_en, pf1_memory_access_en;
  logic                 pf0_msix_enable, pf1_msix_enable;

  // CXL.io UIO/default-config/PIO bridge
  logic                 cxlio_tx_ready;
  logic [3:0]           cxlio_tx_dvalid, cxlio_tx_sop, cxlio_tx_eop;
  logic [3:0][255:0]    cxlio_tx_data;
  logic [3:0][7:0]      cxlio_tx_data_parity;
  logic [3:0][127:0]    cxlio_tx_hdr;
  logic [3:0][3:0]      cxlio_tx_hdr_parity;
  logic [3:0]           cxlio_tx_hvalid;
  logic [3:0][31:0]     cxlio_tx_prefix;
  logic [3:0]           cxlio_tx_prefix_parity;
  logic [3:0]           cxlio_tx_pvalid;
  logic [3:0][2:0]      cxlio_tx_empty;
  logic [3:0]           cxlio_tx_misc_parity;
  logic [2:0]           cxlio_tx_hcrdt_update, cxlio_tx_hcrdt_init, cxlio_tx_hcrdt_init_ack;
  logic [5:0]           cxlio_tx_hcrdt_update_cnt;
  logic [2:0]           cxlio_tx_dcrdt_update, cxlio_tx_dcrdt_init, cxlio_tx_dcrdt_init_ack;
  logic [11:0]          cxlio_tx_dcrdt_update_cnt;

  logic [3:0]           cxlio_rx_dvalid, cxlio_rx_sop, cxlio_rx_eop, cxlio_rx_passthrough;
  logic [3:0][255:0]    cxlio_rx_data;
  logic [3:0][7:0]      cxlio_rx_data_parity;
  logic [3:0][127:0]    cxlio_rx_hdr;
  logic [3:0][3:0]      cxlio_rx_hdr_parity;
  logic [3:0]           cxlio_rx_hvalid;
  logic [3:0][31:0]     cxlio_rx_prefix;
  logic [3:0]           cxlio_rx_prefix_parity;
  logic [3:0]           cxlio_rx_pvalid;
  logic [3:0][2:0]      cxlio_rx_bar, cxlio_rx_pfnum, cxlio_rx_empty;
  logic [3:0]           cxlio_rx_misc_parity;
  logic [2:0]           cxlio_rx_hcrdt_update, cxlio_rx_hcrdt_init, cxlio_rx_hcrdt_init_ack;
  logic [5:0]           cxlio_rx_hcrdt_update_cnt;
  logic [2:0]           cxlio_rx_dcrdt_update, cxlio_rx_dcrdt_init, cxlio_rx_dcrdt_init_ack;
  logic [11:0]          cxlio_rx_dcrdt_update_cnt;
  logic [7:0]           cxlio_bus_number;
  logic [4:0]           cxlio_device_number;
  logic                 cxlio_app_err_valid;
  logic [31:0]          cxlio_app_err_hdr;
  logic [13:0]          cxlio_app_err_info;
  logic [2:0]           cxlio_app_err_func_num;
  logic                 cxlio_app_err_ready;

  // PIO BAR Avalon-MM and private 64-bit CSR path
  logic [63:0]          bar_avmm_address;
  logic                 bar_avmm_read, bar_avmm_write;
  logic [255:0]         bar_avmm_readdata, bar_avmm_writedata;
  logic                 bar_avmm_readdatavalid;
  logic [31:0]          bar_avmm_byteenable;
  logic [4:0]           bar_avmm_burstcount;
  logic                 bar_avmm_waitrequest;
  logic [1:0]           bar_avmm_response;
  logic                 bar_avmm_writeresponsevalid;

  logic [21:0]          bar_csr_address;
  logic                 bar_csr_read, bar_csr_write;
  logic [63:0]          bar_csr_readdata, bar_csr_writedata;
  logic                 bar_csr_readdatavalid;
  logic [7:0]           bar_csr_byteenable;
  logic                 bar_csr_waitrequest;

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
  logic [CAP_TOKEN_WIDTH-1:0]    ceu_spdm_derived_key;
  logic                          ceu_spdm_key_valid;
  logic [255:0]                  spdm_session_key;
  logic                          spdm_session_established;
  logic [3:0]                    spdm_state;
  logic                          spdm_error;

  //==========================================================================
  // Tie-off defaults
  //==========================================================================
  assign dev_serial_num       = 64'hCAFC_CA10_0001_0001;
  assign dev_serial_num_valid = 1'b1;
  // Quartus 23.1+ ignores this legacy size input and requires it tied low.
  // Publishing a nonzero value creates an early DVSEC range before the host
  // programs the component HDM decoder, which can fault during firmware boot.
  assign mc2ip_memsize        = 64'b0;
  // Both interleaved slices depend on real EMIF calibration.
  // Status bits are {ram_init_done, pll_locked, reset_done, cal_success, cal_fail}.
  // Both channels report actual DDR calibration and initialization state.
  assign cafu2ip_quiesce_ack  = ip2cafu_quiesce_req; // Immediate ack

  // Current hard IP exposes one x16 CXL link status. Keep both exported status
  // bits tied to it until real dual-endpoint IP provides per-link status.
  assign p0_link_up           = pll_lock & cxl_warm_rst_n;
  assign p1_link_up           = pll_lock & cxl_warm_rst_n;
  assign spdm_state_out       = spdm_state;
  assign spdm_session_active  = spdm_session_established;

  // Routed core-clock retiming currently requires six extra reset cycles.
  // Provide sixteen and check the fitted requirement before timing signoff.
  capcxl_reset_sync #(.LEAF_COUNT(7), .EXTRA_RELEASE_CYCLES(16)) u_capcxl_reset_sync (
    .clk                   (ip2hdm_clk),
    .async_reset_n         (ip2hdm_reset_n),
    .reset_n               (capcxl_reset_n)
  );

  //==========================================================================
  // CXL.io enumeration/default-config/PIO bridge
  //==========================================================================
  capcxl_cxl_io_bridge u_cxl_io_bridge (
    .clk                    (ip2hdm_clk),
    .rst_n                  (capcxl_reset_n[0]),
    .pf0_memory_access_en   (pf0_memory_access_en),
    .pf1_memory_access_en   (pf1_memory_access_en),
    .tx_ready               (cxlio_tx_ready),
    .tx_dvalid              (cxlio_tx_dvalid),
    .tx_sop                 (cxlio_tx_sop),
    .tx_eop                 (cxlio_tx_eop),
    .tx_data                (cxlio_tx_data),
    .tx_data_parity         (cxlio_tx_data_parity),
    .tx_hdr                 (cxlio_tx_hdr),
    .tx_hdr_parity          (cxlio_tx_hdr_parity),
    .tx_hvalid              (cxlio_tx_hvalid),
    .tx_prefix              (cxlio_tx_prefix),
    .tx_prefix_parity       (cxlio_tx_prefix_parity),
    .tx_pvalid              (cxlio_tx_pvalid),
    .tx_empty               (cxlio_tx_empty),
    .tx_misc_parity         (cxlio_tx_misc_parity),
    .tx_hcrdt_update        (cxlio_tx_hcrdt_update),
    .tx_hcrdt_update_cnt    (cxlio_tx_hcrdt_update_cnt),
    .tx_hcrdt_init          (cxlio_tx_hcrdt_init),
    .tx_hcrdt_init_ack      (cxlio_tx_hcrdt_init_ack),
    .tx_dcrdt_update        (cxlio_tx_dcrdt_update),
    .tx_dcrdt_update_cnt    (cxlio_tx_dcrdt_update_cnt),
    .tx_dcrdt_init          (cxlio_tx_dcrdt_init),
    .tx_dcrdt_init_ack      (cxlio_tx_dcrdt_init_ack),
    .rx_dvalid              (cxlio_rx_dvalid),
    .rx_sop                 (cxlio_rx_sop),
    .rx_eop                 (cxlio_rx_eop),
    .rx_passthrough         (cxlio_rx_passthrough),
    .rx_data                (cxlio_rx_data),
    .rx_data_parity         (cxlio_rx_data_parity),
    .rx_hdr                 (cxlio_rx_hdr),
    .rx_hdr_parity          (cxlio_rx_hdr_parity),
    .rx_hvalid              (cxlio_rx_hvalid),
    .rx_prefix              (cxlio_rx_prefix),
    .rx_prefix_parity       (cxlio_rx_prefix_parity),
    .rx_pvalid              (cxlio_rx_pvalid),
    .rx_bar                 (cxlio_rx_bar),
    .rx_pfnum               (cxlio_rx_pfnum),
    .rx_misc_parity         (cxlio_rx_misc_parity),
    .rx_empty               (cxlio_rx_empty),
    .rx_hcrdt_update        (cxlio_rx_hcrdt_update),
    .rx_hcrdt_update_cnt    (cxlio_rx_hcrdt_update_cnt),
    .rx_hcrdt_init          (cxlio_rx_hcrdt_init),
    .rx_hcrdt_init_ack      (cxlio_rx_hcrdt_init_ack),
    .rx_dcrdt_update        (cxlio_rx_dcrdt_update),
    .rx_dcrdt_update_cnt    (cxlio_rx_dcrdt_update_cnt),
    .rx_dcrdt_init          (cxlio_rx_dcrdt_init),
    .rx_dcrdt_init_ack      (cxlio_rx_dcrdt_init_ack),
    .bus_number             (cxlio_bus_number),
    .device_number          (cxlio_device_number),
    .bar_avmm_address       (bar_avmm_address),
    .bar_avmm_read          (bar_avmm_read),
    .bar_avmm_readdata      (bar_avmm_readdata),
    .bar_avmm_readdatavalid (bar_avmm_readdatavalid),
    .bar_avmm_write         (bar_avmm_write),
    .bar_avmm_writedata     (bar_avmm_writedata),
    .bar_avmm_byteenable    (bar_avmm_byteenable),
    .bar_avmm_burstcount    (bar_avmm_burstcount),
    .bar_avmm_waitrequest   (bar_avmm_waitrequest),
    .bar_avmm_response      (bar_avmm_response),
    .bar_avmm_writeresponsevalid (bar_avmm_writeresponsevalid),
    .app_err_valid          (cxlio_app_err_valid),
    .app_err_hdr            (cxlio_app_err_hdr),
    .app_err_info           (cxlio_app_err_info),
    .app_err_func_num       (cxlio_app_err_func_num),
    .app_err_ready          (cxlio_app_err_ready)
  );

  capcxl_avmm_256to64 u_bar_width_adapter (
    .clk                    (ip2hdm_clk),
    .rst_n                  (capcxl_reset_n[1]),
    .s_address              (bar_avmm_address),
    .s_read                 (bar_avmm_read),
    .s_readdata             (bar_avmm_readdata),
    .s_readdatavalid        (bar_avmm_readdatavalid),
    .s_write                (bar_avmm_write),
    .s_writedata            (bar_avmm_writedata),
    .s_byteenable           (bar_avmm_byteenable),
    .s_burstcount           (bar_avmm_burstcount),
    .s_waitrequest          (bar_avmm_waitrequest),
    .s_response             (bar_avmm_response),
    .s_writeresponsevalid   (bar_avmm_writeresponsevalid),
    .m_address              (bar_csr_address),
    .m_read                 (bar_csr_read),
    .m_write                (bar_csr_write),
    .m_writedata            (bar_csr_writedata),
    .m_byteenable           (bar_csr_byteenable),
    .m_waitrequest          (bar_csr_waitrequest),
    .m_readdata             (bar_csr_readdata),
    .m_readdatavalid        (bar_csr_readdatavalid)
  );

  logic memory_pause, memory_hdm_enable;
  logic memory_admission_pause, object_idle;
`ifdef CAPCXL_OBJECT_DIRECTORY
  localparam bit OBJECT_DIRECTORY = 1;
`else
  localparam bit OBJECT_DIRECTORY = 0;
`endif
  logic [1:0] memory_slice_idle;
`ifdef CAPCXL_MAPPING_WINDOWS
  localparam bit MAPPING_WINDOWS = 1;
`else
  localparam bit MAPPING_WINDOWS = 0;
`endif
  logic [63:0] memory_base, memory_size;
  logic [255:0] memory_cap;
  wire memory_ready = mc2ip_0_sr_status == 5'b11110 && mc2ip_1_sr_status == 5'b11110;
  // Both SPD-qualified 16 GiB channels, with 64-byte interleaving. Keep the
  // DVSEC capacity, HDM admission limit and physical Avalon geometry identical.
  localparam logic [63:0] NATIVE_MEMORY_BYTES =
    (64'd1 << (ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH + 6)) *
    ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL;
  capcxl_csr_fabric #(.NATIVE_MEMORY(1), .OBJECT_DIRECTORY(OBJECT_DIRECTORY),
    .MAPPING_WINDOWS(MAPPING_WINDOWS), .MEMORY_BYTES(NATIVE_MEMORY_BYTES)) u_csr_fabric (
    .memory_ready, .memory_idle((&memory_slice_idle) && object_idle),
    .memory_status({mc2ip_1_sr_status, mc2ip_0_sr_status}),
    .memory_pause, .memory_hdm_enable, .memory_base, .memory_size, .memory_cap,
    .clk                    (ip2hdm_clk),
    .rst_n                  (capcxl_reset_n[1]),
    .cafu_clk               (ip2cafu_avmm_clk),
    .cafu_rst_n             (ip2cafu_avmm_rstn),
    .cafu_address           (ip2cafu_avmm_address),
    .cafu_read              (ip2cafu_avmm_read),
    .cafu_write             (ip2cafu_avmm_write),
    .cafu_writedata         (ip2cafu_avmm_writedata),
    .cafu_byteenable        (ip2cafu_avmm_byteenable),
    .cafu_waitrequest       (cafu2ip_avmm_waitrequest),
    .cafu_readdata          (cafu2ip_avmm_readdata),
    .cafu_readdatavalid     (cafu2ip_avmm_readdatavalid),
    .cafu2ip_csr0_cfg_if    (cafu2ip_csr0_cfg_if),
    .csr_fault              (),
    .cafu_fault             (),
    .pio_address            (bar_csr_address),
    .pio_read               (bar_csr_read),
    .pio_write              (bar_csr_write),
    .pio_writedata          (bar_csr_writedata),
    .pio_byteenable         (bar_csr_byteenable),
    .pio_waitrequest        (bar_csr_waitrequest),
    .pio_readdata           (bar_csr_readdata),
    .pio_readdatavalid      (bar_csr_readdatavalid),
    .ceu_address            (ceu_avmm_address),
    .ceu_read               (ceu_avmm_read),
    .ceu_write              (ceu_avmm_write),
    .ceu_writedata          (ceu_avmm_writedata),
    .ceu_byteenable         (ceu_avmm_byteenable),
    .ceu_readdata           (ceu_avmm_readdata),
    .ceu_readdatavalid      (ceu_avmm_readdatavalid),
    .ceu_waitrequest        (ceu_avmm_waitrequest),
    .sat_address            (sat_cfg_address),
    .sat_read               (sat_cfg_read),
    .sat_write              (sat_cfg_write),
    .sat_writedata          (sat_cfg_writedata),
    .sat_readdata           (sat_cfg_readdata),
    .sat_readdatavalid      (sat_cfg_readdatavalid),
    .sat_waitrequest        (sat_cfg_waitrequest)
  );

  //==========================================================================
  // Intel CXL R-tile IP Instantiation
  //==========================================================================
  cxl_t3_2slice u_cxl_ip (
    // Clocks and resets
    .refclk0                           (refclk0),
    .refclk1                           (refclk1),
    .refclk4                           (refclk4),
    .resetn                            (pin_perst_n),
    .nInit_done                        (nInit_done),
    .sip_warm_rstn_o                   (),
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
    .mc2ip_1_sr_status                 (mc2ip_1_sr_status),

    // CXL serial interface (x16)
    .cxl_rx_p                          (cxl_rx_p),
    .cxl_rx_n                          (cxl_rx_n),
    .cxl_tx_p                          (cxl_tx_p),
    .cxl_tx_n                          (cxl_tx_n),

    // Quiesce
    .ip2cafu_quiesce_req               (ip2cafu_quiesce_req),
    .cafu2ip_quiesce_ack               (cafu2ip_quiesce_ack),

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
    .pf0_memory_access_en              (pf0_memory_access_en),
    .pf1_max_payload_size              (pf1_max_payload_size),
    .pf1_max_read_request_size         (),
    .pf1_bus_master_en                 (pf1_bus_master_en),
    .pf1_memory_access_en              (pf1_memory_access_en),

    // MSI-X
    .pf0_msix_enable                   (pf0_msix_enable),
    .pf0_msix_fn_mask                  (),
    .pf1_msix_enable                   (pf1_msix_enable),
    .pf1_msix_fn_mask                  (),

    // Device serial number
    .dev_serial_num                    (dev_serial_num),
    .dev_serial_num_valid              (dev_serial_num_valid),

    // --- User I/O AVST TX/RX for CXL.io completions and credit handling ---
    .ip2uio_tx_ready                   (cxlio_tx_ready),
    .uio2ip_tx_st0_dvalid              (cxlio_tx_dvalid[0]),
    .uio2ip_tx_st0_sop                 (cxlio_tx_sop[0]),
    .uio2ip_tx_st0_eop                 (cxlio_tx_eop[0]),
    .uio2ip_tx_st0_data                (cxlio_tx_data[0]),
    .uio2ip_tx_st0_data_parity         (cxlio_tx_data_parity[0]),
    .uio2ip_tx_st0_hdr                 (cxlio_tx_hdr[0]),
    .uio2ip_tx_st0_hdr_parity          (cxlio_tx_hdr_parity[0]),
    .uio2ip_tx_st0_hvalid              (cxlio_tx_hvalid[0]),
    .uio2ip_tx_st0_prefix              (cxlio_tx_prefix[0]),
    .uio2ip_tx_st0_prefix_parity       (cxlio_tx_prefix_parity[0]),
    .uio2ip_tx_st0_pvalid              (cxlio_tx_pvalid[0]),
    .uio2ip_tx_st0_empty               (cxlio_tx_empty[0]),
    .uio2ip_tx_st0_misc_parity         (cxlio_tx_misc_parity[0]),
    .uio2ip_tx_st1_dvalid              (cxlio_tx_dvalid[1]),
    .uio2ip_tx_st1_sop                 (cxlio_tx_sop[1]),
    .uio2ip_tx_st1_eop                 (cxlio_tx_eop[1]),
    .uio2ip_tx_st1_data                (cxlio_tx_data[1]),
    .uio2ip_tx_st1_data_parity         (cxlio_tx_data_parity[1]),
    .uio2ip_tx_st1_hdr                 (cxlio_tx_hdr[1]),
    .uio2ip_tx_st1_hdr_parity          (cxlio_tx_hdr_parity[1]),
    .uio2ip_tx_st1_hvalid              (cxlio_tx_hvalid[1]),
    .uio2ip_tx_st1_prefix              (cxlio_tx_prefix[1]),
    .uio2ip_tx_st1_prefix_parity       (cxlio_tx_prefix_parity[1]),
    .uio2ip_tx_st1_pvalid              (cxlio_tx_pvalid[1]),
    .uio2ip_tx_st1_empty               (cxlio_tx_empty[1]),
    .uio2ip_tx_st1_misc_parity         (cxlio_tx_misc_parity[1]),
    .uio2ip_tx_st2_dvalid              (cxlio_tx_dvalid[2]),
    .uio2ip_tx_st2_sop                 (cxlio_tx_sop[2]),
    .uio2ip_tx_st2_eop                 (cxlio_tx_eop[2]),
    .uio2ip_tx_st2_data                (cxlio_tx_data[2]),
    .uio2ip_tx_st2_data_parity         (cxlio_tx_data_parity[2]),
    .uio2ip_tx_st2_hdr                 (cxlio_tx_hdr[2]),
    .uio2ip_tx_st2_hdr_parity          (cxlio_tx_hdr_parity[2]),
    .uio2ip_tx_st2_hvalid              (cxlio_tx_hvalid[2]),
    .uio2ip_tx_st2_prefix              (cxlio_tx_prefix[2]),
    .uio2ip_tx_st2_prefix_parity       (cxlio_tx_prefix_parity[2]),
    .uio2ip_tx_st2_pvalid              (cxlio_tx_pvalid[2]),
    .uio2ip_tx_st2_empty               (cxlio_tx_empty[2]),
    .uio2ip_tx_st2_misc_parity         (cxlio_tx_misc_parity[2]),
    .uio2ip_tx_st3_dvalid              (cxlio_tx_dvalid[3]),
    .uio2ip_tx_st3_sop                 (cxlio_tx_sop[3]),
    .uio2ip_tx_st3_eop                 (cxlio_tx_eop[3]),
    .uio2ip_tx_st3_data                (cxlio_tx_data[3]),
    .uio2ip_tx_st3_data_parity         (cxlio_tx_data_parity[3]),
    .uio2ip_tx_st3_hdr                 (cxlio_tx_hdr[3]),
    .uio2ip_tx_st3_hdr_parity          (cxlio_tx_hdr_parity[3]),
    .uio2ip_tx_st3_hvalid              (cxlio_tx_hvalid[3]),
    .uio2ip_tx_st3_prefix              (cxlio_tx_prefix[3]),
    .uio2ip_tx_st3_prefix_parity       (cxlio_tx_prefix_parity[3]),
    .uio2ip_tx_st3_pvalid              (cxlio_tx_pvalid[3]),
    .uio2ip_tx_st3_empty               (cxlio_tx_empty[3]),
    .uio2ip_tx_st3_misc_parity         (cxlio_tx_misc_parity[3]),

    // TX credit signals
    .ip2uio_tx_st_Hcrdt_update         (cxlio_tx_hcrdt_update),
    .ip2uio_tx_st_Hcrdt_update_cnt     (cxlio_tx_hcrdt_update_cnt),
    .ip2uio_tx_st_Hcrdt_init           (cxlio_tx_hcrdt_init),
    .uio2ip_tx_st_Hcrdt_init_ack       (cxlio_tx_hcrdt_init_ack),
    .ip2uio_tx_st_Dcrdt_update         (cxlio_tx_dcrdt_update),
    .ip2uio_tx_st_Dcrdt_update_cnt     (cxlio_tx_dcrdt_update_cnt),
    .ip2uio_tx_st_Dcrdt_init           (cxlio_tx_dcrdt_init),
    .uio2ip_tx_st_Dcrdt_init_ack       (cxlio_tx_dcrdt_init_ack),

    // RX AVST
    .ip2uio_rx_st0_dvalid              (cxlio_rx_dvalid[0]),
    .ip2uio_rx_st0_sop                 (cxlio_rx_sop[0]),
    .ip2uio_rx_st0_eop                 (cxlio_rx_eop[0]),
    .ip2uio_rx_st0_passthrough         (cxlio_rx_passthrough[0]),
    .ip2uio_rx_st0_data                (cxlio_rx_data[0]),
    .ip2uio_rx_st0_data_parity         (cxlio_rx_data_parity[0]),
    .ip2uio_rx_st0_hdr                 (cxlio_rx_hdr[0]),
    .ip2uio_rx_st0_hdr_parity          (cxlio_rx_hdr_parity[0]),
    .ip2uio_rx_st0_hvalid              (cxlio_rx_hvalid[0]),
    .ip2uio_rx_st0_prefix              (cxlio_rx_prefix[0]),
    .ip2uio_rx_st0_prefix_parity       (cxlio_rx_prefix_parity[0]),
    .ip2uio_rx_st0_pvalid              (cxlio_rx_pvalid[0]),
    .ip2uio_rx_st0_bar                 (cxlio_rx_bar[0]),
    .ip2uio_rx_st0_pfnum               (cxlio_rx_pfnum[0]),
    .ip2uio_rx_st0_misc_parity         (cxlio_rx_misc_parity[0]),
    .ip2uio_rx_st0_empty               (cxlio_rx_empty[0]),
    .ip2uio_rx_st1_dvalid              (cxlio_rx_dvalid[1]),
    .ip2uio_rx_st1_sop                 (cxlio_rx_sop[1]),
    .ip2uio_rx_st1_eop                 (cxlio_rx_eop[1]),
    .ip2uio_rx_st1_passthrough         (cxlio_rx_passthrough[1]),
    .ip2uio_rx_st1_data                (cxlio_rx_data[1]),
    .ip2uio_rx_st1_data_parity         (cxlio_rx_data_parity[1]),
    .ip2uio_rx_st1_hdr                 (cxlio_rx_hdr[1]),
    .ip2uio_rx_st1_hdr_parity          (cxlio_rx_hdr_parity[1]),
    .ip2uio_rx_st1_hvalid              (cxlio_rx_hvalid[1]),
    .ip2uio_rx_st1_prefix              (cxlio_rx_prefix[1]),
    .ip2uio_rx_st1_prefix_parity       (cxlio_rx_prefix_parity[1]),
    .ip2uio_rx_st1_pvalid              (cxlio_rx_pvalid[1]),
    .ip2uio_rx_st1_bar                 (cxlio_rx_bar[1]),
    .ip2uio_rx_st1_pfnum               (cxlio_rx_pfnum[1]),
    .ip2uio_rx_st1_misc_parity         (cxlio_rx_misc_parity[1]),
    .ip2uio_rx_st1_empty               (cxlio_rx_empty[1]),
    .ip2uio_rx_st2_dvalid              (cxlio_rx_dvalid[2]),
    .ip2uio_rx_st2_sop                 (cxlio_rx_sop[2]),
    .ip2uio_rx_st2_eop                 (cxlio_rx_eop[2]),
    .ip2uio_rx_st2_passthrough         (cxlio_rx_passthrough[2]),
    .ip2uio_rx_st2_data                (cxlio_rx_data[2]),
    .ip2uio_rx_st2_data_parity         (cxlio_rx_data_parity[2]),
    .ip2uio_rx_st2_hdr                 (cxlio_rx_hdr[2]),
    .ip2uio_rx_st2_hdr_parity          (cxlio_rx_hdr_parity[2]),
    .ip2uio_rx_st2_hvalid              (cxlio_rx_hvalid[2]),
    .ip2uio_rx_st2_prefix              (cxlio_rx_prefix[2]),
    .ip2uio_rx_st2_prefix_parity       (cxlio_rx_prefix_parity[2]),
    .ip2uio_rx_st2_pvalid              (cxlio_rx_pvalid[2]),
    .ip2uio_rx_st2_bar                 (cxlio_rx_bar[2]),
    .ip2uio_rx_st2_pfnum               (cxlio_rx_pfnum[2]),
    .ip2uio_rx_st2_misc_parity         (cxlio_rx_misc_parity[2]),
    .ip2uio_rx_st2_empty               (cxlio_rx_empty[2]),
    .ip2uio_rx_st3_dvalid              (cxlio_rx_dvalid[3]),
    .ip2uio_rx_st3_sop                 (cxlio_rx_sop[3]),
    .ip2uio_rx_st3_eop                 (cxlio_rx_eop[3]),
    .ip2uio_rx_st3_passthrough         (cxlio_rx_passthrough[3]),
    .ip2uio_rx_st3_data                (cxlio_rx_data[3]),
    .ip2uio_rx_st3_data_parity         (cxlio_rx_data_parity[3]),
    .ip2uio_rx_st3_hdr                 (cxlio_rx_hdr[3]),
    .ip2uio_rx_st3_hdr_parity          (cxlio_rx_hdr_parity[3]),
    .ip2uio_rx_st3_hvalid              (cxlio_rx_hvalid[3]),
    .ip2uio_rx_st3_prefix              (cxlio_rx_prefix[3]),
    .ip2uio_rx_st3_prefix_parity       (cxlio_rx_prefix_parity[3]),
    .ip2uio_rx_st3_pvalid              (cxlio_rx_pvalid[3]),
    .ip2uio_rx_st3_bar                 (cxlio_rx_bar[3]),
    .ip2uio_rx_st3_pfnum               (cxlio_rx_pfnum[3]),
    .ip2uio_rx_st3_misc_parity         (cxlio_rx_misc_parity[3]),
    .ip2uio_rx_st3_empty               (cxlio_rx_empty[3]),

    // RX credit signals
    .uio2ip_rx_st_Hcrdt_update         (cxlio_rx_hcrdt_update),
    .uio2ip_rx_st_Hcrdt_update_cnt     (cxlio_rx_hcrdt_update_cnt),
    .uio2ip_rx_st_Hcrdt_init           (cxlio_rx_hcrdt_init),
    .ip2uio_rx_st_Hcrdt_init_ack       (cxlio_rx_hcrdt_init_ack),
    .uio2ip_rx_st_Dcrdt_update         (cxlio_rx_dcrdt_update),
    .uio2ip_rx_st_Dcrdt_update_cnt     (cxlio_rx_dcrdt_update_cnt),
    .uio2ip_rx_st_Dcrdt_init           (cxlio_rx_dcrdt_init),
    .ip2uio_rx_st_Dcrdt_init_ack       (cxlio_rx_dcrdt_init_ack),

    // Bus/device numbers
    .ip2uio_bus_number                 (cxlio_bus_number),
    .ip2uio_device_number              (cxlio_device_number),

    // CXL reset
    .usr2ip_cxlreset_initiate          (1'b0),
    .ip2usr_cxlreset_req               (),
    .usr2ip_cxlreset_ack               (1'b0),
    .ip2usr_cxlreset_error             (),
    .ip2usr_cxlreset_complete          (),

    // Error interface used by the CXL.io AER/default-config bridge
    .usr2ip_app_err_valid              (cxlio_app_err_valid),
    .usr2ip_app_err_hdr                (cxlio_app_err_hdr),
    .usr2ip_app_err_info               (cxlio_app_err_info),
    .usr2ip_app_err_func_num           (cxlio_app_err_func_num),
    .ip2usr_app_err_ready              (cxlio_app_err_ready),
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

    // --- HDM AXI-MM Channel 1 (Port 1 - Type 3/SAT) ---
    .ip2hdm_aximm1_awvalid             (ip2hdm1_awvalid),
    .ip2hdm_aximm1_awid                (ip2hdm1_awid),
    .ip2hdm_aximm1_awaddr              (ip2hdm1_awaddr),
    .ip2hdm_aximm1_awlen               (ip2hdm1_awlen),
    .ip2hdm_aximm1_awregion            (ip2hdm1_awregion),
    .ip2hdm_aximm1_awuser              (ip2hdm1_awuser),
    .ip2hdm_aximm1_awsize              (ip2hdm1_awsize),
    .ip2hdm_aximm1_awburst             (ip2hdm1_awburst),
    .ip2hdm_aximm1_awprot              (ip2hdm1_awprot),
    .ip2hdm_aximm1_awqos               (ip2hdm1_awqos),
    .ip2hdm_aximm1_awcache             (ip2hdm1_awcache),
    .ip2hdm_aximm1_awlock              (ip2hdm1_awlock),
    .hdm2ip_aximm1_awready             (hdm2ip1_awready),
    .ip2hdm_aximm1_wvalid              (ip2hdm1_wvalid),
    .ip2hdm_aximm1_wdata               (ip2hdm1_wdata),
    .ip2hdm_aximm1_wstrb               (ip2hdm1_wstrb),
    .ip2hdm_aximm1_wlast               (ip2hdm1_wlast),
    .ip2hdm_aximm1_wuser               (ip2hdm1_wuser),
    .hdm2ip_aximm1_wready              (hdm2ip1_wready),
    .hdm2ip_aximm1_bvalid              (hdm2ip1_bvalid),
    .hdm2ip_aximm1_bid                 (hdm2ip1_bid),
    .hdm2ip_aximm1_buser               (hdm2ip1_buser),
    .hdm2ip_aximm1_bresp               (hdm2ip1_bresp),
    .ip2hdm_aximm1_bready              (ip2hdm1_bready),
    .ip2hdm_aximm1_arvalid             (ip2hdm1_arvalid),
    .ip2hdm_aximm1_arid                (ip2hdm1_arid),
    .ip2hdm_aximm1_araddr              (ip2hdm1_araddr),
    .ip2hdm_aximm1_arlen               (ip2hdm1_arlen),
    .ip2hdm_aximm1_arregion            (ip2hdm1_arregion),
    .ip2hdm_aximm1_aruser              (ip2hdm1_aruser),
    .ip2hdm_aximm1_arsize              (ip2hdm1_arsize),
    .ip2hdm_aximm1_arburst             (ip2hdm1_arburst),
    .ip2hdm_aximm1_arprot              (ip2hdm1_arprot),
    .ip2hdm_aximm1_arqos               (ip2hdm1_arqos),
    .ip2hdm_aximm1_arcache             (ip2hdm1_arcache),
    .ip2hdm_aximm1_arlock              (ip2hdm1_arlock),
    .hdm2ip_aximm1_arready             (hdm2ip1_arready),
    .hdm2ip_aximm1_rvalid              (hdm2ip1_rvalid),
    .hdm2ip_aximm1_rlast               (hdm2ip1_rlast),
    .hdm2ip_aximm1_rid                 (hdm2ip1_rid),
    .hdm2ip_aximm1_rdata               (hdm2ip1_rdata),
    .hdm2ip_aximm1_ruser               (hdm2ip1_ruser),
    .hdm2ip_aximm1_rresp               (hdm2ip1_rresp),
    .ip2hdm_aximm1_rready              (ip2hdm1_rready),

    // GPF Phase 2
    .ip2usr_gpf_ph2_req                (),
    .usr2ip_gpf_ph2_ack                (1'b0),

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
  // HDM slice 0: SAT and decoded-capability CEU
  //==========================================================================
  // Sits between CXL IP's ip2hdm_aximm0 and mc_top channel 0.
  // Every host memory request has its address verified by the CEU.
  //==========================================================================

  capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1'b1), .MEMORY_POLICY(1'b1),
                          .MC_READ_DEPTH(`CAPCXL_MC_READ_DEPTH),
                          .SAT_LOOKUP_CACHE_ENTRIES(`CAPCXL_SAT_LOOKUP_CACHE_ENTRIES)) u_p0_interceptor (
    .memory_pause(memory_admission_pause), .memory_hdm_enable, .memory_base, .memory_size, .memory_cap,
    .memory_idle(memory_slice_idle[0]),
    .clk                (ip2hdm_clk),
    .rst_n              (capcxl_reset_n[2]),

    // CXL IP side (ip2hdm_aximm1)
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

    // mc_top side (post-SAT-verification)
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

    // Host ID
    .host_id            (p1_host_id),

    // SAT config MMIO
    .sat_cfg_address       (sat_cfg_address),
    .sat_cfg_read          (1'b0),
    .sat_cfg_write         (sat_cfg_write),
    .sat_cfg_writedata     (sat_cfg_writedata),
    .sat_cfg_readdata      (),
    .sat_cfg_readdatavalid (),
    .sat_cfg_waitrequest   (),

    .violation_irq      (p0_fault_irq)
  );

  // Legacy CSR ABI remains accessible for existing management software.
  // HDM payload now uses the trusted decoded-capability checker on BOTH
  // striped channels; it cannot carry legacy LAM/token bits above bit 51.
  assign ceu_req_valid=1'b0;
  assign ceu_req_addr='0;
  assign ceu_req_is_cxl=1'b0;
  assign ceu_req_access_type='0;
  assign ceu_rsp_ready=1'b1;

  //==========================================================================
  // HDM slice 1: SAT and decoded-capability CEU
  //==========================================================================
  // Sits between CXL IP's ip2hdm_aximm1 and mc_top channel 1.
  // Every host memory request is checked against the SAT table.
  // The SAT configuration MMIO is routed from CAFU AVMM address space.
  //==========================================================================

  // One physical CXL host; the PCI function and AXI ID are not host identities.
  logic [15:0] p1_host_id;
  assign p1_host_id = 16'h0001; // Trusted single-host binding; no multi-host claim.

  capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1'b1), .MEMORY_POLICY(1'b1),
                          .MC_READ_DEPTH(`CAPCXL_MC_READ_DEPTH),
                          .SAT_LOOKUP_CACHE_ENTRIES(`CAPCXL_SAT_LOOKUP_CACHE_ENTRIES)) u_p1_interceptor (
    .memory_pause(memory_admission_pause), .memory_hdm_enable, .memory_base, .memory_size, .memory_cap,
    .memory_idle(memory_slice_idle[1]),
    .clk                (ip2hdm_clk),
    .rst_n              (capcxl_reset_n[4]),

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
  capcxl_spdm_key_cdc #(.KEY_WIDTH(CAP_TOKEN_WIDTH)) u_spdm_key_cdc (
    .src_clk       (ip2csr_avmm_clk),
    .src_reset_n   (ip2csr_avmm_rstn),
    .src_key       (spdm_derived_key),
    .src_key_valid (spdm_key_valid),
    .dst_clk       (ip2hdm_clk),
    .dst_reset_n   (capcxl_reset_n[5]),
    .dst_key       (ceu_spdm_derived_key),
    .dst_key_valid (ceu_spdm_key_valid)
  );


  // External object metadata is reachable only through this private backend
  // client. The host-visible memory path always passes SAT, context CEU and
  // the object directory; metadata tail requests receive a local fault.
  logic  object_mc0_awvalid;
  logic [8-1:0] object_mc0_awid;
  logic [52-1:0] object_mc0_awaddr;
  logic [10-1:0] object_mc0_awlen;
  logic [3:0] object_mc0_awregion;
  logic  object_mc0_awuser;
  logic [2:0] object_mc0_awsize;
  logic [1:0] object_mc0_awburst;
  logic [2:0] object_mc0_awprot;
  logic [3:0] object_mc0_awqos;
  logic [3:0] object_mc0_awcache;
  logic [1:0] object_mc0_awlock;
  logic  object_mc0_awready;
  logic  object_mc0_wvalid;
  logic [512-1:0] object_mc0_wdata;
  logic [64-1:0] object_mc0_wstrb;
  logic  object_mc0_wlast;
  logic  object_mc0_wuser;
  logic  object_mc0_wready;
  logic  object_mc0_bvalid;
  logic [8-1:0] object_mc0_bid;
  logic  object_mc0_buser;
  logic [1:0] object_mc0_bresp;
  logic  object_mc0_bready;
  logic  object_mc0_arvalid;
  logic [8-1:0] object_mc0_arid;
  logic [52-1:0] object_mc0_araddr;
  logic [10-1:0] object_mc0_arlen;
  logic [3:0] object_mc0_arregion;
  logic  object_mc0_aruser;
  logic [2:0] object_mc0_arsize;
  logic [1:0] object_mc0_arburst;
  logic [2:0] object_mc0_arprot;
  logic [3:0] object_mc0_arqos;
  logic [3:0] object_mc0_arcache;
  logic [1:0] object_mc0_arlock;
  logic  object_mc0_arready;
  logic  object_mc0_rvalid;
  logic  object_mc0_rlast;
  logic [8-1:0] object_mc0_rid;
  logic [512-1:0] object_mc0_rdata;
  logic  object_mc0_ruser;
  logic [1:0] object_mc0_rresp;
  logic  object_mc0_rready;
  logic  object_mc1_awvalid;
  logic [8-1:0] object_mc1_awid;
  logic [52-1:0] object_mc1_awaddr;
  logic [10-1:0] object_mc1_awlen;
  logic [3:0] object_mc1_awregion;
  logic  object_mc1_awuser;
  logic [2:0] object_mc1_awsize;
  logic [1:0] object_mc1_awburst;
  logic [2:0] object_mc1_awprot;
  logic [3:0] object_mc1_awqos;
  logic [3:0] object_mc1_awcache;
  logic [1:0] object_mc1_awlock;
  logic  object_mc1_awready;
  logic  object_mc1_wvalid;
  logic [512-1:0] object_mc1_wdata;
  logic [64-1:0] object_mc1_wstrb;
  logic  object_mc1_wlast;
  logic  object_mc1_wuser;
  logic  object_mc1_wready;
  logic  object_mc1_bvalid;
  logic [8-1:0] object_mc1_bid;
  logic  object_mc1_buser;
  logic [1:0] object_mc1_bresp;
  logic  object_mc1_bready;
  logic  object_mc1_arvalid;
  logic [8-1:0] object_mc1_arid;
  logic [52-1:0] object_mc1_araddr;
  logic [10-1:0] object_mc1_arlen;
  logic [3:0] object_mc1_arregion;
  logic  object_mc1_aruser;
  logic [2:0] object_mc1_arsize;
  logic [1:0] object_mc1_arburst;
  logic [2:0] object_mc1_arprot;
  logic [3:0] object_mc1_arqos;
  logic [3:0] object_mc1_arcache;
  logic [1:0] object_mc1_arlock;
  logic  object_mc1_arready;
  logic  object_mc1_rvalid;
  logic  object_mc1_rlast;
  logic [8-1:0] object_mc1_rid;
  logic [512-1:0] object_mc1_rdata;
  logic  object_mc1_ruser;
  logic [1:0] object_mc1_rresp;
  logic  object_mc1_rready;
  logic [63:0] legacy_ceu_readdata;
  logic legacy_ceu_readdatavalid, legacy_ceu_waitrequest;
  logic object_csr_select;
  if (OBJECT_DIRECTORY) begin : g_object_directory
    logic hold_admission;
    logic [63:0] object_readdata;
    logic object_readdatavalid;
    assign object_csr_select = ceu_avmm_address[15:8] == 8'h08 ||
      (MAPPING_WINDOWS && ceu_avmm_address[15:8] == 8'h09);
    assign ceu_avmm_readdata = object_csr_select ? object_readdata : legacy_ceu_readdata;
    assign ceu_avmm_readdatavalid = object_csr_select ? object_readdatavalid : legacy_ceu_readdatavalid;
    assign ceu_avmm_waitrequest = object_csr_select ? 1'b0 : legacy_ceu_waitrequest;
    assign memory_admission_pause = memory_pause || hold_admission;
    capcxl_object_pair #(.MAPPING_WINDOWS(MAPPING_WINDOWS), .RAW_BYTES(NATIVE_MEMORY_BYTES)) u_objects (
      // Use the independent, same-edge leaf instead of sharing the P0 SAT
      // reset tree with both directory engines and the window descriptor RAM.
      .clk(ip2hdm_clk), .rst_n(capcxl_reset_n[3]), .host_id(p1_host_id),
      .memory_pause, .upstream_idle(&memory_slice_idle),
      .lab_dax_bypass(memory_cap[199]),
      .admission_hold(hold_admission), .idle(object_idle),
      .csr_address(ceu_avmm_address[8:0]),
      .csr_read(ceu_avmm_read && object_csr_select),
      .csr_write(ceu_avmm_write && object_csr_select),
      .csr_writedata(ceu_avmm_writedata), .csr_byteenable(ceu_avmm_byteenable),
      .csr_readdata(object_readdata), .csr_readdatavalid(object_readdatavalid),
      .s_awvalid({mc1_awvalid,mc0_awvalid}),
      .m_awvalid({object_mc1_awvalid,object_mc0_awvalid}),
      .s_awid({mc1_awid,mc0_awid}),
      .m_awid({object_mc1_awid,object_mc0_awid}),
      .s_awaddr({mc1_awaddr,mc0_awaddr}),
      .m_awaddr({object_mc1_awaddr,object_mc0_awaddr}),
      .s_awlen({mc1_awlen,mc0_awlen}),
      .m_awlen({object_mc1_awlen,object_mc0_awlen}),
      .s_awregion({mc1_awregion,mc0_awregion}),
      .m_awregion({object_mc1_awregion,object_mc0_awregion}),
      .s_awuser({mc1_awuser,mc0_awuser}),
      .m_awuser({object_mc1_awuser,object_mc0_awuser}),
      .s_awsize({mc1_awsize,mc0_awsize}),
      .m_awsize({object_mc1_awsize,object_mc0_awsize}),
      .s_awburst({mc1_awburst,mc0_awburst}),
      .m_awburst({object_mc1_awburst,object_mc0_awburst}),
      .s_awprot({mc1_awprot,mc0_awprot}),
      .m_awprot({object_mc1_awprot,object_mc0_awprot}),
      .s_awqos({mc1_awqos,mc0_awqos}),
      .m_awqos({object_mc1_awqos,object_mc0_awqos}),
      .s_awcache({mc1_awcache,mc0_awcache}),
      .m_awcache({object_mc1_awcache,object_mc0_awcache}),
      .s_awlock({mc1_awlock,mc0_awlock}),
      .m_awlock({object_mc1_awlock,object_mc0_awlock}),
      .s_awready({mc1_awready,mc0_awready}),
      .m_awready({object_mc1_awready,object_mc0_awready}),
      .s_wvalid({mc1_wvalid,mc0_wvalid}),
      .m_wvalid({object_mc1_wvalid,object_mc0_wvalid}),
      .s_wdata({mc1_wdata,mc0_wdata}),
      .m_wdata({object_mc1_wdata,object_mc0_wdata}),
      .s_wstrb({mc1_wstrb,mc0_wstrb}),
      .m_wstrb({object_mc1_wstrb,object_mc0_wstrb}),
      .s_wlast({mc1_wlast,mc0_wlast}),
      .m_wlast({object_mc1_wlast,object_mc0_wlast}),
      .s_wuser({mc1_wuser,mc0_wuser}),
      .m_wuser({object_mc1_wuser,object_mc0_wuser}),
      .s_wready({mc1_wready,mc0_wready}),
      .m_wready({object_mc1_wready,object_mc0_wready}),
      .s_bvalid({mc1_bvalid,mc0_bvalid}),
      .m_bvalid({object_mc1_bvalid,object_mc0_bvalid}),
      .s_bid({mc1_bid,mc0_bid}),
      .m_bid({object_mc1_bid,object_mc0_bid}),
      .s_buser({mc1_buser,mc0_buser}),
      .m_buser({object_mc1_buser,object_mc0_buser}),
      .s_bresp({mc1_bresp,mc0_bresp}),
      .m_bresp({object_mc1_bresp,object_mc0_bresp}),
      .s_bready({mc1_bready,mc0_bready}),
      .m_bready({object_mc1_bready,object_mc0_bready}),
      .s_arvalid({mc1_arvalid,mc0_arvalid}),
      .m_arvalid({object_mc1_arvalid,object_mc0_arvalid}),
      .s_arid({mc1_arid,mc0_arid}),
      .m_arid({object_mc1_arid,object_mc0_arid}),
      .s_araddr({mc1_araddr,mc0_araddr}),
      .m_araddr({object_mc1_araddr,object_mc0_araddr}),
      .s_arlen({mc1_arlen,mc0_arlen}),
      .m_arlen({object_mc1_arlen,object_mc0_arlen}),
      .s_arregion({mc1_arregion,mc0_arregion}),
      .m_arregion({object_mc1_arregion,object_mc0_arregion}),
      .s_aruser({mc1_aruser,mc0_aruser}),
      .m_aruser({object_mc1_aruser,object_mc0_aruser}),
      .s_arsize({mc1_arsize,mc0_arsize}),
      .m_arsize({object_mc1_arsize,object_mc0_arsize}),
      .s_arburst({mc1_arburst,mc0_arburst}),
      .m_arburst({object_mc1_arburst,object_mc0_arburst}),
      .s_arprot({mc1_arprot,mc0_arprot}),
      .m_arprot({object_mc1_arprot,object_mc0_arprot}),
      .s_arqos({mc1_arqos,mc0_arqos}),
      .m_arqos({object_mc1_arqos,object_mc0_arqos}),
      .s_arcache({mc1_arcache,mc0_arcache}),
      .m_arcache({object_mc1_arcache,object_mc0_arcache}),
      .s_arlock({mc1_arlock,mc0_arlock}),
      .m_arlock({object_mc1_arlock,object_mc0_arlock}),
      .s_arready({mc1_arready,mc0_arready}),
      .m_arready({object_mc1_arready,object_mc0_arready}),
      .s_rvalid({mc1_rvalid,mc0_rvalid}),
      .m_rvalid({object_mc1_rvalid,object_mc0_rvalid}),
      .s_rlast({mc1_rlast,mc0_rlast}),
      .m_rlast({object_mc1_rlast,object_mc0_rlast}),
      .s_rid({mc1_rid,mc0_rid}),
      .m_rid({object_mc1_rid,object_mc0_rid}),
      .s_rdata({mc1_rdata,mc0_rdata}),
      .m_rdata({object_mc1_rdata,object_mc0_rdata}),
      .s_ruser({mc1_ruser,mc0_ruser}),
      .m_ruser({object_mc1_ruser,object_mc0_ruser}),
      .s_rresp({mc1_rresp,mc0_rresp}),
      .m_rresp({object_mc1_rresp,object_mc0_rresp}),
      .s_rready({mc1_rready,mc0_rready}),
      .m_rready({object_mc1_rready,object_mc0_rready})
    );
  end else begin : g_context_directory
    assign object_idle = 1;
    assign object_csr_select = 0;
    assign memory_admission_pause = memory_pause;
    assign ceu_avmm_readdata = legacy_ceu_readdata;
    assign ceu_avmm_readdatavalid = legacy_ceu_readdatavalid;
    assign ceu_avmm_waitrequest = legacy_ceu_waitrequest;
    assign object_mc0_awvalid = mc0_awvalid;
    assign object_mc0_awid = mc0_awid;
    assign object_mc0_awaddr = mc0_awaddr;
    assign object_mc0_awlen = mc0_awlen;
    assign object_mc0_awregion = mc0_awregion;
    assign object_mc0_awuser = mc0_awuser;
    assign object_mc0_awsize = mc0_awsize;
    assign object_mc0_awburst = mc0_awburst;
    assign object_mc0_awprot = mc0_awprot;
    assign object_mc0_awqos = mc0_awqos;
    assign object_mc0_awcache = mc0_awcache;
    assign object_mc0_awlock = mc0_awlock;
    assign mc0_awready = object_mc0_awready;
    assign object_mc0_wvalid = mc0_wvalid;
    assign object_mc0_wdata = mc0_wdata;
    assign object_mc0_wstrb = mc0_wstrb;
    assign object_mc0_wlast = mc0_wlast;
    assign object_mc0_wuser = mc0_wuser;
    assign mc0_wready = object_mc0_wready;
    assign mc0_bvalid = object_mc0_bvalid;
    assign mc0_bid = object_mc0_bid;
    assign mc0_buser = object_mc0_buser;
    assign mc0_bresp = object_mc0_bresp;
    assign object_mc0_bready = mc0_bready;
    assign object_mc0_arvalid = mc0_arvalid;
    assign object_mc0_arid = mc0_arid;
    assign object_mc0_araddr = mc0_araddr;
    assign object_mc0_arlen = mc0_arlen;
    assign object_mc0_arregion = mc0_arregion;
    assign object_mc0_aruser = mc0_aruser;
    assign object_mc0_arsize = mc0_arsize;
    assign object_mc0_arburst = mc0_arburst;
    assign object_mc0_arprot = mc0_arprot;
    assign object_mc0_arqos = mc0_arqos;
    assign object_mc0_arcache = mc0_arcache;
    assign object_mc0_arlock = mc0_arlock;
    assign mc0_arready = object_mc0_arready;
    assign mc0_rvalid = object_mc0_rvalid;
    assign mc0_rlast = object_mc0_rlast;
    assign mc0_rid = object_mc0_rid;
    assign mc0_rdata = object_mc0_rdata;
    assign mc0_ruser = object_mc0_ruser;
    assign mc0_rresp = object_mc0_rresp;
    assign object_mc0_rready = mc0_rready;
    assign object_mc1_awvalid = mc1_awvalid;
    assign object_mc1_awid = mc1_awid;
    assign object_mc1_awaddr = mc1_awaddr;
    assign object_mc1_awlen = mc1_awlen;
    assign object_mc1_awregion = mc1_awregion;
    assign object_mc1_awuser = mc1_awuser;
    assign object_mc1_awsize = mc1_awsize;
    assign object_mc1_awburst = mc1_awburst;
    assign object_mc1_awprot = mc1_awprot;
    assign object_mc1_awqos = mc1_awqos;
    assign object_mc1_awcache = mc1_awcache;
    assign object_mc1_awlock = mc1_awlock;
    assign mc1_awready = object_mc1_awready;
    assign object_mc1_wvalid = mc1_wvalid;
    assign object_mc1_wdata = mc1_wdata;
    assign object_mc1_wstrb = mc1_wstrb;
    assign object_mc1_wlast = mc1_wlast;
    assign object_mc1_wuser = mc1_wuser;
    assign mc1_wready = object_mc1_wready;
    assign mc1_bvalid = object_mc1_bvalid;
    assign mc1_bid = object_mc1_bid;
    assign mc1_buser = object_mc1_buser;
    assign mc1_bresp = object_mc1_bresp;
    assign object_mc1_bready = mc1_bready;
    assign object_mc1_arvalid = mc1_arvalid;
    assign object_mc1_arid = mc1_arid;
    assign object_mc1_araddr = mc1_araddr;
    assign object_mc1_arlen = mc1_arlen;
    assign object_mc1_arregion = mc1_arregion;
    assign object_mc1_aruser = mc1_aruser;
    assign object_mc1_arsize = mc1_arsize;
    assign object_mc1_arburst = mc1_arburst;
    assign object_mc1_arprot = mc1_arprot;
    assign object_mc1_arqos = mc1_arqos;
    assign object_mc1_arcache = mc1_arcache;
    assign object_mc1_arlock = mc1_arlock;
    assign mc1_arready = object_mc1_arready;
    assign mc1_rvalid = object_mc1_rvalid;
    assign mc1_rlast = object_mc1_rlast;
    assign mc1_rid = object_mc1_rid;
    assign mc1_rdata = object_mc1_rdata;
    assign mc1_ruser = object_mc1_ruser;
    assign mc1_rresp = object_mc1_rresp;
    assign object_mc1_rready = mc1_rready;
  end

  capability_extension_unit #(.PIPELINE_MMIO(1)) u_ceu (
    .clk                (ip2hdm_clk),
    .rst_n              (capcxl_reset_n[5]),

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
    .avmm_address       (ceu_avmm_address),
    .avmm_read          (ceu_avmm_read && !object_csr_select),
    .avmm_write         (ceu_avmm_write && !object_csr_select),
    .avmm_writedata     (ceu_avmm_writedata),
    .avmm_byteenable    (ceu_avmm_byteenable),
    .avmm_readdata      (legacy_ceu_readdata),
    .avmm_readdatavalid (legacy_ceu_readdatavalid),
    .avmm_waitrequest   (legacy_ceu_waitrequest),

    // SPDM-derived key
    .spdm_derived_key   (ceu_spdm_derived_key),
    .spdm_key_valid     (ceu_spdm_key_valid),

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
  // DDR Memory Controller (mc_top)
  //==========================================================================
  // HDM channels are cache-line stripes selected by HPA bit 6, not PCI PFs.
  // Both channels feed DDR after HDM, SAT and decoded-capability checks.
  //
  // mc_top uses packed arrays indexed by [MCTOP_MC_CHANNEL-1:0].
  // The packed order below is {channel 1, channel 0}.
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

  // Physical 28-bit cacheline address per 16 GiB DIMM, burst=1.
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0]   emif_amm_address;
  logic [1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BURST_WIDTH-1:0]  emif_amm_burstcount;


  generate
    for (genvar ch = 0; ch < 2; ch++) begin : gen_emif_addr
      assign emif_amm_address[ch]    = hdm2emif_address[ch][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0];
      assign emif_amm_burstcount[ch] = {{(ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BURST_WIDTH-1){1'b0}}, 1'b1};
    end
  endgenerate

  mc_top #(.REG_ON_REQFIFO_INPUT_EN(1)) u_mc_top (
    .ipclk                              (ip2hdm_clk),
    .ipresetn                           (capcxl_reset_n[6]),
    .emif_avmm_1_axi_0                  (1'b1), // Board DDR uses Avalon-MM.

    // MC status - mc_top reports actual EMIF calibration state
    .mc_sr_status_ipclk                 ({mc2ip_1_sr_status, mc2ip_0_sr_status}),
    .mc_err_cnt_ipclk                   (),

    // Both cache-line-interleaved channels connect to DDR.
    .ip2hdm_aximm_awvalid               ({object_mc1_awvalid, object_mc0_awvalid}),
    .ip2hdm_aximm_awid                  ({object_mc1_awid, object_mc0_awid}),
    .ip2hdm_aximm_awaddr                ({object_mc1_awaddr, object_mc0_awaddr}),
    .ip2hdm_aximm_awlen                 ({object_mc1_awlen, object_mc0_awlen}),
    .ip2hdm_aximm_awregion              ({object_mc1_awregion, object_mc0_awregion}),
    .ip2hdm_aximm_awuser                ({object_mc1_awuser, object_mc0_awuser}),
    .ip2hdm_aximm_awsize                ({object_mc1_awsize, object_mc0_awsize}),
    .ip2hdm_aximm_awburst               ({object_mc1_awburst, object_mc0_awburst}),
    .ip2hdm_aximm_awprot                ({object_mc1_awprot, object_mc0_awprot}),
    .ip2hdm_aximm_awqos                 ({object_mc1_awqos, object_mc0_awqos}),
    .ip2hdm_aximm_awcache               ({object_mc1_awcache, object_mc0_awcache}),
    .ip2hdm_aximm_awlock                ({object_mc1_awlock, object_mc0_awlock}),
    .hdm2ip_aximm_awready               ({object_mc1_awready, object_mc0_awready}),

    // Channel write data
    .ip2hdm_aximm_wvalid                ({object_mc1_wvalid, object_mc0_wvalid}),
    .ip2hdm_aximm_wdata                 ({object_mc1_wdata, object_mc0_wdata}),
    .ip2hdm_aximm_wstrb                 ({object_mc1_wstrb, object_mc0_wstrb}),
    .ip2hdm_aximm_wlast                 ({object_mc1_wlast, object_mc0_wlast}),
    .ip2hdm_aximm_wuser                 ({object_mc1_wuser, object_mc0_wuser}),
    .hdm2ip_aximm_wready                ({object_mc1_wready, object_mc0_wready}),

    // Channel write response
    .hdm2ip_aximm_bvalid                ({object_mc1_bvalid, object_mc0_bvalid}),
    .hdm2ip_aximm_bid                   ({object_mc1_bid, object_mc0_bid}),
    .hdm2ip_aximm_buser                 ({object_mc1_buser, object_mc0_buser}),
    .hdm2ip_aximm_bresp                 ({object_mc1_bresp, object_mc0_bresp}),
    .ip2hdm_aximm_bready                ({object_mc1_bready, object_mc0_bready}),

    // Channel read address
    .ip2hdm_aximm_arvalid               ({object_mc1_arvalid, object_mc0_arvalid}),
    .ip2hdm_aximm_arid                  ({object_mc1_arid, object_mc0_arid}),
    .ip2hdm_aximm_araddr                ({object_mc1_araddr, object_mc0_araddr}),
    .ip2hdm_aximm_arlen                 ({object_mc1_arlen, object_mc0_arlen}),
    .ip2hdm_aximm_arregion              ({object_mc1_arregion, object_mc0_arregion}),
    .ip2hdm_aximm_aruser                ({object_mc1_aruser, object_mc0_aruser}),
    .ip2hdm_aximm_arsize                ({object_mc1_arsize, object_mc0_arsize}),
    .ip2hdm_aximm_arburst               ({object_mc1_arburst, object_mc0_arburst}),
    .ip2hdm_aximm_arprot                ({object_mc1_arprot, object_mc0_arprot}),
    .ip2hdm_aximm_arqos                 ({object_mc1_arqos, object_mc0_arqos}),
    .ip2hdm_aximm_arcache               ({object_mc1_arcache, object_mc0_arcache}),
    .ip2hdm_aximm_arlock                ({object_mc1_arlock, object_mc0_arlock}),
    .hdm2ip_aximm_arready               ({object_mc1_arready, object_mc0_arready}),

    // Channel read response
    .hdm2ip_aximm_rvalid                ({object_mc1_rvalid, object_mc0_rvalid}),
    .hdm2ip_aximm_rlast                 ({object_mc1_rlast, object_mc0_rlast}),
    .hdm2ip_aximm_rid                   ({object_mc1_rid, object_mc0_rid}),
    .hdm2ip_aximm_rdata                 ({object_mc1_rdata, object_mc0_rdata}),
    .hdm2ip_aximm_ruser                 ({object_mc1_ruser, object_mc0_ruser}),
    .hdm2ip_aximm_rresp                 ({object_mc1_rresp, object_mc0_rresp}),
    .ip2hdm_aximm_rready                ({object_mc1_rready, object_mc0_rready}),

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
