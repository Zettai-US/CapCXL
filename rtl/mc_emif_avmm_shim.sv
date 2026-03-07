//------------------------------------------------------------------------------
// mc_emif_avmm shim - provides the mc_emif_avmm port interface without
// instantiating the board-specific EMIF hard IP.
//
// The real mc_emif_avmm (in rtl/mc_top/) instantiates EMIF hard IP blocks
// that require board-specific DDR4 configuration and physical pin connections.
// This shim provides the same port interface for compilation, with simple
// AVMM tie-offs and DDR4 output tie-offs.
//
// Replace this with the real mc_emif_avmm once the EMIF IP is configured
// for the IA780i DDR4 SODIMMs (64-bit DQ, 8 DQS, non-ECC).
//------------------------------------------------------------------------------

module mc_emif_avmm
  import ddr_mc_top_common_pkg::*;
(
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] mem_refclk,

  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] pll_locked,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] local_reset_done,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] local_cal_success,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] local_cal_fail,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] emif_usr_reset_n,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0] emif_usr_clk,

  // DDR4 signals
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CK_WIDTH-1:0]   mem_ck,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CK_WIDTH-1:0]   mem_ck_n,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_ADDR_WIDTH-1:0] mem_a,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         mem_act_n,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_BA_WIDTH-1:0]   mem_ba,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_BG_WIDTH-1:0]   mem_bg,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CKE_WIDTH-1:0]  mem_cke,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_CS_WIDTH-1:0]   mem_cs_n,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_ODT_WIDTH-1:0]  mem_odt,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         mem_reset_n,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         mem_par,
   input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         mem_alert_n,
   input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         mem_oct_rzqin,

  inout wire [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQS_WIDTH-1:0]  mem_dqs,
  inout wire [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQS_WIDTH-1:0]  mem_dqs_n,
  inout wire [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DQ_WIDTH-1:0]   mem_dq,
  inout wire [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_HA_DDR4_DBI_WIDTH-1:0]  mem_dbi_n,

  // AVMM signals
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BURST_WIDTH-1:0] emif_amm_burstcount,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0]  emif_amm_address,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_DATA_WIDTH-1:0]  emif_amm_writedata,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_BE_WIDTH-1:0]    emif_amm_byteenable,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                        emif_amm_write,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                        emif_amm_read,

  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_DATA_WIDTH-1:0] emif_amm_readdata,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       emif_amm_readdatavalid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       emif_amm_ready
);

  // DDR4 output tie-offs
  assign mem_ck       = '0;
  assign mem_ck_n     = '1;
  assign mem_a        = '0;
  assign mem_act_n    = '1;
  assign mem_ba       = '0;
  assign mem_bg       = '0;
  assign mem_cke      = '0;
  assign mem_cs_n     = '1;
  assign mem_odt      = '0;
  assign mem_reset_n  = '0;
  assign mem_par      = '0;

  // EMIF status: report calibration success
  assign pll_locked       = '1;
  assign local_reset_done = '1;
  assign local_cal_success = '1;
  assign local_cal_fail    = '0;
  assign emif_usr_reset_n  = '1;

  // Generate per-channel EMIF user clock from refclk
  assign emif_usr_clk = mem_refclk;

  // AVMM: always ready, return zeros on read
  assign emif_amm_ready          = '1;
  assign emif_amm_readdata       = '0;
  assign emif_amm_readdatavalid  = '0;

endmodule
