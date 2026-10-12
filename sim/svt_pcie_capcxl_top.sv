`timescale 1 ns / 1 fs

`ifndef SVT_PCIE_ENABLE_GEN5
  `define SVT_PCIE_ENABLE_GEN5
`endif
`ifndef SVT_PCIE_ENABLE_PIPE5
  `define SVT_PCIE_ENABLE_PIPE5
`endif
`ifndef SVT_PCIE_ENABLE_PIPE_LPC_IF
  `define SVT_PCIE_ENABLE_PIPE_LPC_IF
`endif
`ifndef SVT_PCIE_ENABLE_SERDES_ARCH
  `define SVT_PCIE_ENABLE_SERDES_ARCH
`endif
`ifndef SVT_PCIE_CONFIGURE_DUT_MODEL_RTL
  `define SVT_PCIE_CONFIGURE_DUT_MODEL_RTL
`endif
`ifndef SVT_PCIE_MAX_NUM_LINKS
  `define SVT_PCIE_MAX_NUM_LINKS 2
`endif

`ifndef EXPERTIO_PCIESVC_GLOBAL_SHADOW_PATH
  `define EXPERTIO_PCIESVC_GLOBAL_SHADOW_PATH svt_pcie_capcxl_top.global_shadow0
`endif
`ifndef SVC_RANDOM_SEED_SCOPE
  `define SVC_RANDOM_SEED_SCOPE svt_pcie_capcxl_top.global_random_seed
`endif

`include "svt_pcie.uvm.pkg"

module svt_pcie_capcxl_top;
  timeunit 1ns;
  timeprecision 1fs;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  `include "import_pcie_svt_uvm_pkgs.svi"

  parameter string PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST = "uvm_test_top";
  integer highest_link_num = 1;
  bit reset;
  bit SystemClock;
  bit SystemReset = 1'b1;
  int unsigned global_random_seed;
  localparam int NUM_LINKS = 2;
  localparam int LANES_PER_LINK = 8;

  `include `SVC_SOURCE_MAP_SUITE_UTIL_V(pcie_svc,PCIE,latest,svc_util_parms)
  `include `SVC_SOURCE_MAP_SUITE_MODEL_MODULE(pcie_svc,Include,latest,pciesvc_parms)
  `include "hdl_interconnect_macros.sv"
  `include "pcie_device_base_test.sv"

  class capcxl_two_x8_pipe5_gen5_test extends pcie_device_base_test;
    `uvm_component_utils(capcxl_two_x8_pipe5_gen5_test)

    function new(string name = "capcxl_two_x8_pipe5_gen5_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      bit [31:0] all_supported_speeds;

      super.build_phase(phase);
      all_supported_speeds =
        `SVT_PCIE_SPEED_32_0G |
        `SVT_PCIE_SPEED_16_0G |
        `SVT_PCIE_SPEED_8_0G |
        `SVT_PCIE_SPEED_5_0G |
        `SVT_PCIE_SPEED_2_5G;

      for (int link = 0; link < NUM_LINKS; link++) begin
        if (vip_cfg[link] != null) begin
          vip_cfg[link].pcie_spec_ver = svt_pcie_device_configuration::PCIE_SPEC_VER_5_0;
          vip_cfg[link].pipe_spec_ver = svt_pcie_device_configuration::PIPE_SPEC_VER_5_1;
          vip_cfg[link].pcie_cfg.pl_cfg.set_link_speed_values(all_supported_speeds, `SVT_PCIE_SPEED_32_0G, `SVT_PCIE_SPEED_32_0G);
          vip_cfg[link].pcie_cfg.pl_cfg.enable_serdes_arch = 1;
          foreach (vip_cfg[link].pcie_cfg.pl_cfg.pipe_width[speed]) begin
            vip_cfg[link].pcie_cfg.pl_cfg.pipe_width[speed] = svt_pcie_pl_configuration::PIPE_32_BITS;
            vip_cfg[link].pcie_cfg.pl_cfg.pipe_rx_width[speed] = svt_pcie_pl_configuration::PIPE_32_BITS;
          end
          foreach (vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed]) begin
            case (speed)
              0: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_62_5_MHZ;
              1: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_125_MHZ;
              2: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_250_MHZ;
              3: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_500_MHZ;
              4: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_1000_MHZ;
              default: vip_cfg[link].pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_1000_MHZ;
            endcase
          end
        end
      end
    endfunction
  endclass

  `SVT_PCIE_ICM_CREATE_PORT_INST(0,0)
  `SVT_PCIE_ICM_CREATE_PORT_INST(1,1)

  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P0 = LANES_PER_LINK;
  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P1 = LANES_PER_LINK;
  defparam SVT_PCIE_UI_MPIPE_P0 = 0;
  defparam SVT_PCIE_UI_MPIPE_P1 = 0;
  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P0 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P1 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P0 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P1 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P0 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P1 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P0 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P1 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;
  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P0 = 1;
  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P1 = 1;
  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P0 = 1;
  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P1 = 1;
  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P0 = 0;
  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P1 = 1;
  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P0 = 0;
  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P1 = 0;

  pciesvc_global_shadow #(.DISPLAY_NAME("global_shadow0.")) global_shadow0();
  defparam global_shadow0.MAX_CFG_CPT_TBL_ENTRIES = 512;
  defparam global_shadow0.HIERARCHY_NUMBER = 0;

  pciesvc_global_shadow #(.DISPLAY_NAME("global_shadow1.")) global_shadow1();
  defparam global_shadow1.MAX_CFG_CPT_TBL_ENTRIES = 512;
  defparam global_shadow1.HIERARCHY_NUMBER = 1;

  // Signals matching every pcie8x8x top-level port. VCS requires all .* ports to exist.
  logic clk_clk;
  logic intel_pcie_rtile_mcdma_0_refclk0_clk;
  logic intel_pcie_rtile_mcdma_0_refclk1_clk;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in0;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in1;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in2;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in3;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in4;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in5;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in6;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in7;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in8;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in9;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in10;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in11;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in12;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in13;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in14;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in15;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in0;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in1;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in2;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in3;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in4;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in5;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in6;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in7;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in8;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in9;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in10;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in11;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in12;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in13;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in14;
  logic intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in15;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out0;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out1;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out2;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out3;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out4;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out5;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out6;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out7;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out8;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out9;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out10;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out11;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out12;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out13;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out14;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out15;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out0;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out1;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out2;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out3;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out4;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out5;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out6;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out7;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out8;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out9;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out10;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out11;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out12;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out13;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out14;
  logic intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out15;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l0_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l1_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l2_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l3_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l4_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l5_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l6_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l7_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l8_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l9_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l10_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l11_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l12_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l13_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l14_pipe_clk;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_l15_pipe_clk;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclkchangeack_o;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_messagebus_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclk_rate_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_powerdown_o;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rate_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxstandby_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxwidth_o;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdatavalid_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdetectrx_loopback_o;
  logic [3:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txelecidle_o;
  logic [1:0] intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_width_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxelecidle_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txcmnmode_disable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxtermination_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_srisenable_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclkchangeack_o;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_pclkchangeok_i;
  logic [7:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_messagebus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_phystatus_i;
  logic [39:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxdata_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxelecidle_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstandbystatus_i;
  logic [2:0] intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstatus_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxvalid_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx0_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx1_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx2_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx3_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx4_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx5_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx6_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx7_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx8_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx9_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx10_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx11_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx12_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx13_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx14_clk_i;
  logic intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx15_clk_i;
  logic intel_pcie_rtile_mcdma_0_pin_perst_reset_n;
  logic reset_reset;

  initial begin
    $timeformat(-9, 3, "ns", 8);
    SystemClock = 1'b0;
    forever #2ns SystemClock = ~SystemClock;
  end

  initial begin
    reset = 1'b1;
    SystemReset = 1'b0;
    #10us;
    reset = 1'b0;
    SystemReset = 1'b1;
  end

  assign clk_clk = SystemClock;
  assign reset_reset = reset;
  assign intel_pcie_rtile_mcdma_0_refclk0_clk = SystemClock;
  assign intel_pcie_rtile_mcdma_0_refclk1_clk = SystemClock;
  assign intel_pcie_rtile_mcdma_0_pin_perst_reset_n = ~reset;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in0 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in0 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in1 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in1 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in2 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in2 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in3 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in3 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in4 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in4 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in5 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in5 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in6 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in6 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in7 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in7 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in8 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in8 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in9 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in9 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in10 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in10 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in11 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in11 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in12 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in12 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in13 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in13 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in14 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in14 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in15 = 1'b0;
  assign intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in15 = 1'b0;

  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.reset = reset;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.reset = reset;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.serdes_arch = 1'b1;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.serdes_arch = 1'b1;

  initial begin
    spd_0.update_if_variables(4'h0, 0, PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST, PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST);
    spd_1.update_if_variables(4'h0, 1, PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST, PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST);
    uvm_config_db#(integer)::set(uvm_root::get(), PARENT_COMPONENT_FOR_PRIMARY_PCIE_UNIFIED_BASE_TEST, "highest_link_num", highest_link_num);
    repeat (100) #0;
    if ($test$plusargs("UVM_TESTNAME")) run_test();
    else run_test("capcxl_two_x8_pipe5_gen5_test");
  end

  pcie8x8x pcie_ed_sim (
    .clk_clk(clk_clk),
    .intel_pcie_rtile_mcdma_0_refclk0_clk(intel_pcie_rtile_mcdma_0_refclk0_clk),
    .intel_pcie_rtile_mcdma_0_refclk1_clk(intel_pcie_rtile_mcdma_0_refclk1_clk),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in0(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in0),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in1(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in1),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in2(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in2),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in3(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in3),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in4(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in4),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in5(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in5),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in6(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in6),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in7(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in7),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in8(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in8),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in9(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in9),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in10(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in10),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in11(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in11),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in12(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in12),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in13(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in13),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in14(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in14),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in15(intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in15),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in0(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in0),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in1(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in1),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in2(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in2),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in3(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in3),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in4(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in4),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in5(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in5),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in6(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in6),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in7(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in7),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in8(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in8),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in9(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in9),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in10(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in10),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in11(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in11),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in12(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in12),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in13(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in13),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in14(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in14),
    .intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in15(intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in15),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out0(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out0),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out1(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out1),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out2(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out2),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out3(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out3),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out4(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out4),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out5(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out5),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out6(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out6),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out7(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out7),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out8(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out8),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out9(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out9),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out10(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out10),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out11(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out11),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out12(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out12),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out13(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out13),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out14(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out14),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out15(intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out15),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out0(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out0),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out1(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out1),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out2(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out2),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out3(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out3),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out4(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out4),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out5(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out5),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out6(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out6),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out7(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out7),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out8(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out8),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out9(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out9),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out10(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out10),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out11(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out11),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out12(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out12),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out13(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out13),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out14(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out14),
    .intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out15(intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out15),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n(intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n(intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l0_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l0_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l1_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l1_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l2_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l2_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l3_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l3_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l4_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l4_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l5_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l5_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l6_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l6_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l7_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l7_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l8_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l8_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l9_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l9_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l10_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l10_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l11_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l11_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l12_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l12_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l13_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l13_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l14_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l14_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_l15_pipe_clk(intel_pcie_rtile_mcdma_0_fastp_pcie_l15_pipe_clk),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_messagebus_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_messagebus_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclk_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclk_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_powerdown_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_powerdown_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rate_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rate_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxstandby_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxstandby_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxwidth_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxwidth_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdatavalid_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdatavalid_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdetectrx_loopback_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdetectrx_loopback_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txelecidle_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txelecidle_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_width_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_width_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxelecidle_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxelecidle_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txcmnmode_disable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txcmnmode_disable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxtermination_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxtermination_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_srisenable_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_srisenable_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclkchangeack_o(intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclkchangeack_o),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_pclkchangeok_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_pclkchangeok_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_messagebus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_messagebus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_phystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_phystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxdata_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxdata_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxelecidle_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxelecidle_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstandbystatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstandbystatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstatus_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstatus_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxvalid_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxvalid_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx0_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx0_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx1_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx1_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx2_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx2_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx3_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx3_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx4_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx4_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx5_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx5_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx6_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx6_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx7_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx7_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx8_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx8_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx9_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx9_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx10_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx10_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx11_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx11_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx12_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx12_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx13_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx13_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx14_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx14_clk_i),
    .intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx15_clk_i(intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx15_clk_i),
    .intel_pcie_rtile_mcdma_0_pin_perst_reset_n(intel_pcie_rtile_mcdma_0_pin_perst_reset_n),
    .reset_reset(reset_reset)
  );

  // Map Intel R-Tile fast PIPE lanes 0-7 to SVT root port 0 and lanes 8-15 to SVT root port 1.

  // Global lane 0 -> SVT port 0 lane 0
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_l0_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_0 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_0[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx0_clk_i = SystemClock;

  // Global lane 1 -> SVT port 0 lane 1
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_l1_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_1[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_1[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_1[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_1[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_1 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_1[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx1_clk_i = SystemClock;

  // Global lane 2 -> SVT port 0 lane 2
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_l2_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_2[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_2[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_2[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_2[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_2 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_2[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx2_clk_i = SystemClock;

  // Global lane 3 -> SVT port 0 lane 3
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_l3_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_3[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_3[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_3[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_3[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_3 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_3[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx3_clk_i = SystemClock;

  // Global lane 4 -> SVT port 0 lane 4
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_l4_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_4[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_4[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_4[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_4[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_4 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_4[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx4_clk_i = SystemClock;

  // Global lane 5 -> SVT port 0 lane 5
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_l5_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_5[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_5[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_5[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_5[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_5 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_5[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx5_clk_i = SystemClock;

  // Global lane 6 -> SVT port 0 lane 6
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_l6_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_6[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_6[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_6[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_6[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_6 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_6[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx6_clk_i = SystemClock;

  // Global lane 7 -> SVT port 0 lane 7
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_l7_pipe_clk;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclk_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_powerdown_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rate_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandby_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxwidth_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_7[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_7[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_7[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[8]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_7[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_7 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o[29]};
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdatavalid_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdetectrx_loopback_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txelecidle_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_width_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txcmnmode_disable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxtermination_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_srisenable_o;
  assign spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_phystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxdata_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_7[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandbystatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstatus_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxvalid_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeok_i = spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx7_clk_i = SystemClock;

  // Global lane 8 -> SVT port 1 lane 0
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_l8_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_0 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_0 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_0[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_0;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx8_clk_i = SystemClock;

  // Global lane 9 -> SVT port 1 lane 1
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_l9_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_1[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_1[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_1[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_1[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_1 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_1 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_1[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_1;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx9_clk_i = SystemClock;

  // Global lane 10 -> SVT port 1 lane 2
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_l10_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_2[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_2[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_2[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_2[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_2 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_2 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_2[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_2;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx10_clk_i = SystemClock;

  // Global lane 11 -> SVT port 1 lane 3
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_l11_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_3[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_3[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_3[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_3[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_3 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_3 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_3[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_3;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx11_clk_i = SystemClock;

  // Global lane 12 -> SVT port 1 lane 4
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_l12_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_4[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_4[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_4[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_4[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_4 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_4 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_4[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_4;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx12_clk_i = SystemClock;

  // Global lane 13 -> SVT port 1 lane 5
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_l13_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_5[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_5[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_5[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_5[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_5 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_5 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_5[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_5;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx13_clk_i = SystemClock;

  // Global lane 14 -> SVT port 1 lane 6
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_l14_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_6[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_6[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_6[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_6[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_6 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_6 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_6[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_6;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx14_clk_i = SystemClock;

  // Global lane 15 -> SVT port 1 lane 7
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_l15_pipe_clk;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_messagebus_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclk_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_powerdown_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rate_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxstandby_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxwidth_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_7[39:0] = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_7[`SVT_PCIE_PIPE_DATA_WIDTH-1:40] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_7[3:0] = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[38], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[28], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[18], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[8]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_7[`SVT_PCIE_PIPE_DATAK_WIDTH-1:4] = '0;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_7 = {intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[39], intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o[29]};
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdatavalid_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdetectrx_loopback_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txelecidle_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_width_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxelecidle_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_commonmode_disable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txcmnmode_disable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxtermination_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.sris_enable_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_srisenable_o;
  assign spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ack_7 = intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclkchangeack_o;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_messagebus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_phystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxdata_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_7[39:0];
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxelecidle_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstandbystatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_standby_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstatus_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxvalid_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_pclkchangeok_i = spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_7;
  assign intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx15_clk_i = SystemClock;

  wire capcxl_ninit_done =
    pcie_ed_sim.s10_user_rst_clkgate_0_ninit_done_reset;
  wire capcxl_dummy_user_avmm_rst =
    pcie_ed_sim.reset_in_out_reset_reset;
  wire capcxl_app_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0_app_nreset_status_reset;
  wire capcxl_pin_perst_n =
    intel_pcie_rtile_mcdma_0_pin_perst_reset_n;
  wire capcxl_rtile_pin_perst_n_o =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.pin_perst_n_o;
  wire capcxl_rtile_coreclkout_hip =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.coreclkout_hip;
  wire capcxl_rtile_p0_reset_status_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.p0_reset_status_n;
  wire capcxl_rtile_p1_reset_status_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.p1_reset_status_n;
  wire capcxl_fastsim_slow_rst_n =
    capcxl_pin_perst_n & capcxl_rtile_p0_reset_status_n & capcxl_rtile_p1_reset_status_n;
  wire capcxl_ast_ninit_done_free_run_sync =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ninit_done_free_run_sync;
  wire capcxl_ast_ninit_done_sync =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ninit_done_sync;
  wire capcxl_ast_hrc_pin_perst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_pin_perst_n;
  wire capcxl_ast_hrc_pin_perst1_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_pin_perst1_n;
  wire capcxl_ast_pldpll_lock_w =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pldpll_lock_w;
  wire capcxl_ast_pldpll_lock_slow =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pldpll_lock_slow;
  wire capcxl_ast_pipepll_0_lock_w =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_0_lock_w;
  wire capcxl_ast_pipepll_0_lock =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_0_lock;
  wire capcxl_ast_pipepll_1_lock_w =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_1_lock_w;
  wire capcxl_ast_pipepll_1_lock =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_1_lock;
  wire [3:0] capcxl_ast_slow_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.slow_rst_n;
  wire [5:0] capcxl_ast_p0_reset_tree =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_reset_tree;
  wire [5:0] capcxl_ast_p1_reset_tree =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_reset_tree;
  wire capcxl_ast_p0_user_mode_to_pld =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_user_mode_to_pld_o;
  wire capcxl_ast_p1_user_mode_to_pld =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_user_mode_to_pld_o;
  wire capcxl_ast_p0_pld_in_use =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_in_use_o;
  wire capcxl_ast_p1_pld_in_use =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_in_use_o;
  wire capcxl_ast_p0_pld_link_req_rst =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_link_req_rst;
  wire capcxl_ast_p1_pld_link_req_rst =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_link_req_rst;
  wire capcxl_ast_p0_pld_warm_rst_rdy =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_warm_rst_rdy_i;
  wire capcxl_ast_p1_pld_warm_rst_rdy =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_warm_rst_rdy_i;
  wire capcxl_ast_p0_user_avmm_warm_rst_rdy =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_user_avmm_warm_rst_rdy;
  wire capcxl_ast_p1_user_avmm_warm_rst_rdy =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_user_avmm_warm_rst_rdy;
  wire capcxl_ast_p0_tx_dsk_done_w =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_tx_dsk_done_w;
  wire capcxl_ast_p1_tx_dsk_done_w =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_tx_dsk_done_w;
  wire capcxl_ast_p0_rx_dsk_valid =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_valid_o;
  wire capcxl_ast_p1_rx_dsk_valid =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_valid_o;
  wire capcxl_ast_p0_rx_dsk_done =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_eval_done_o;
  wire capcxl_ast_p1_rx_dsk_done =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_eval_done_o;
  wire capcxl_ast_p0_rx_dsk_lock_err =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_lock_err_o;
  wire capcxl_ast_p1_rx_dsk_lock_err =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_lock_err_o;
  wire capcxl_ast_hrc_p0_warm_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p0_warm_rst_n;
  wire capcxl_ast_hrc_p1_warm_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p1_warm_rst_n;
  wire capcxl_ast_hrc_p0_cold_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p0_cold_rst_n;
  wire capcxl_ast_hrc_p1_cold_rst_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p1_cold_rst_n;

  bit capcxl_force_rtile_fastsim;

  initial begin
    capcxl_force_rtile_fastsim = !$test$plusargs("NO_CAPCXL_RTILE_FASTSIM_FORCE");
    if (capcxl_force_rtile_fastsim) begin
      $display("%0t [CAPCXL_PCIE_STATUS] enabling R-tile VCS FastSim reset/PLL force shim", $time);
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pldpll_lock_w = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pldpll_lock = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pldpll_lock_slow = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_0_lock_w = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_0_lock = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_1_lock_w = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pipepll_1_lock = 1'b1;
      wait (capcxl_ninit_done === 1'b0);
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ninit_done_free_run_sync = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ninit_done_sync = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_user_mode_to_pld_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_user_mode_to_pld_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_in_use_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_in_use_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_link_req_rst = 1'b0;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_link_req_rst = 1'b0;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_pld_warm_rst_rdy_i = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_pld_warm_rst_rdy_i = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_user_avmm_warm_rst_rdy = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_user_avmm_warm_rst_rdy = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_tx_dsk_done_w = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_tx_dsk_done_w = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_valid_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_valid_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_eval_done_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_eval_done_o = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_rx_dsk_lock_err_o = 1'b0;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_rx_dsk_lock_err_o = 1'b0;
    end
  end

  always @(SystemClock) begin
    if (capcxl_force_rtile_fastsim) begin
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.coreclkout_hip = SystemClock;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.coreclkout_hip = SystemClock;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.coreclkout_hip = SystemClock;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch15_hdpldadapt_pld_pcs_tx_clk_out1_dcm = SystemClock;
    end
  end

  always @(capcxl_force_rtile_fastsim or capcxl_pin_perst_n or capcxl_fastsim_slow_rst_n) begin
    if (capcxl_force_rtile_fastsim) begin
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.pin_perst_n_o = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.pin_perst_n_o = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.pin_perst_n_o = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch13_hdpldadapt_pld_fpll_shared_direct_async_out = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_pin_perst_n = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_pin_perst0_n = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_pin_perst1_n = 1'b1;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p0_warm_rst_n = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p1_warm_rst_n = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p0_cold_rst_n = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.hrc_p1_cold_rst_n = capcxl_pin_perst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.u_rnr_pcie_soft_rx_tx_wrapper.p_slow_rst_n = {4{capcxl_fastsim_slow_rst_n}};
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.u_rnr_pcie_soft_rx_tx_wrapper.p0_csb2wire_slow_rst_n = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.u_rnr_pcie_soft_rx_tx_wrapper.p1_csb2wire_slow_rst_n = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.slow_rst_n = {4{capcxl_fastsim_slow_rst_n}};
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_slow_reset_status_n = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_slow_reset_status_n = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch3_hdpldadapt_hip_aib_fsr_out[2] = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch3_hdpldadapt_hip_aib_fsr_out[3] = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch5_hdpldadapt_hip_aib_fsr_out[2] = capcxl_fastsim_slow_rst_n;
      force pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.ch5_hdpldadapt_hip_aib_fsr_out[3] = capcxl_fastsim_slow_rst_n;
    end
  end

  wire capcxl_p0_slow_reset_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_slow_reset_status_n;
  wire capcxl_p0_link_up =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_link_up_o;
  wire capcxl_p0_dl_up =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_dl_up_o;
  wire capcxl_p0_surprise_down_err =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_surprise_down_err_o;
  wire capcxl_p0_dl_timer_update =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_dl_timer_update_o;
  wire [5:0] capcxl_p0_ltssm =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_ltssm_state_delay_o;
  wire capcxl_p0_ltssm_fifo_overflow =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p0_ltssm_st_hipfifo_ovrflw_o;

  wire capcxl_p1_slow_reset_n =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_slow_reset_status_n;
  wire capcxl_p1_link_up =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_link_up_o;
  wire capcxl_p1_dl_up =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_dl_up_o;
  wire capcxl_p1_surprise_down_err =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_surprise_down_err_o;
  wire capcxl_p1_dl_timer_update =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_dl_timer_update_o;
  wire [5:0] capcxl_p1_ltssm =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_ltssm_state_delay_o;
  wire capcxl_p1_ltssm_fifo_overflow =
    pcie_ed_sim.intel_pcie_rtile_mcdma_0.intel_pcie_rtile_mcdma_0.ast_hip.intel_pcie_rtile_ast_hip.p1_ltssm_st_hipfifo_ovrflw_o;

  task automatic capcxl_print_pcie_status(input string tag);
    $display("%0t [CAPCXL_PCIE_STATUS] %s tb_reset=%0b pin_perst_n=%0b ninit_done=%0b dummy_rst=%0b app_rst_n=%0b rtile_pin_perst_n_o=%0b hrc_perst=%0b hrc_perst1=%0b coreclk=%0b ninit_free=%0b ninit_sync=%0b pldpll_w=%0b pldpll=%0b pipepll0_w=%0b pipepll0=%0b pipepll1_w=%0b pipepll1=%0b p0_rst_n=%0b p0_slow_reset_n=%0b p0_link=%0b p0_dl=%0b p0_ltssm=0x%0h p0_rst_tree=0x%0h p0_sdown=%0b p0_dl_timer=%0b p0_fifo_ovf=%0b p1_rst_n=%0b p1_slow_reset_n=%0b p1_link=%0b p1_dl=%0b p1_ltssm=0x%0h p1_rst_tree=0x%0h p1_sdown=%0b p1_dl_timer=%0b p1_fifo_ovf=%0b slow_rst_n=0x%0h p0_mode=%0b p1_mode=%0b p0_in_use=%0b p1_in_use=%0b p0_link_req_rst=%0b p1_link_req_rst=%0b p0_warm_rdy=%0b p1_warm_rdy=%0b p0_avmm_warm_rdy=%0b p1_avmm_warm_rdy=%0b p0_tx_dsk=%0b p1_tx_dsk=%0b p0_rx_valid=%0b p1_rx_valid=%0b p0_rx_done=%0b p1_rx_done=%0b p0_rx_lock_err=%0b p1_rx_lock_err=%0b p0_hrc_warm=%0b p1_hrc_warm=%0b p0_hrc_cold=%0b p1_hrc_cold=%0b",
             $time, tag,
             reset, capcxl_pin_perst_n, capcxl_ninit_done, capcxl_dummy_user_avmm_rst,
             capcxl_app_rst_n, capcxl_rtile_pin_perst_n_o, capcxl_ast_hrc_pin_perst_n,
             capcxl_ast_hrc_pin_perst1_n, capcxl_rtile_coreclkout_hip,
             capcxl_ast_ninit_done_free_run_sync, capcxl_ast_ninit_done_sync,
             capcxl_ast_pldpll_lock_w, capcxl_ast_pldpll_lock_slow,
             capcxl_ast_pipepll_0_lock_w, capcxl_ast_pipepll_0_lock,
             capcxl_ast_pipepll_1_lock_w, capcxl_ast_pipepll_1_lock,
             capcxl_rtile_p0_reset_status_n,
             capcxl_p0_slow_reset_n, capcxl_p0_link_up, capcxl_p0_dl_up, capcxl_p0_ltssm,
             capcxl_ast_p0_reset_tree, capcxl_p0_surprise_down_err,
             capcxl_p0_dl_timer_update, capcxl_p0_ltssm_fifo_overflow,
             capcxl_rtile_p1_reset_status_n,
             capcxl_p1_slow_reset_n, capcxl_p1_link_up, capcxl_p1_dl_up, capcxl_p1_ltssm,
             capcxl_ast_p1_reset_tree, capcxl_p1_surprise_down_err,
             capcxl_p1_dl_timer_update, capcxl_p1_ltssm_fifo_overflow,
             capcxl_ast_slow_rst_n,
             capcxl_ast_p0_user_mode_to_pld, capcxl_ast_p1_user_mode_to_pld,
             capcxl_ast_p0_pld_in_use, capcxl_ast_p1_pld_in_use,
             capcxl_ast_p0_pld_link_req_rst, capcxl_ast_p1_pld_link_req_rst,
             capcxl_ast_p0_pld_warm_rst_rdy, capcxl_ast_p1_pld_warm_rst_rdy,
             capcxl_ast_p0_user_avmm_warm_rst_rdy, capcxl_ast_p1_user_avmm_warm_rst_rdy,
             capcxl_ast_p0_tx_dsk_done_w, capcxl_ast_p1_tx_dsk_done_w,
             capcxl_ast_p0_rx_dsk_valid, capcxl_ast_p1_rx_dsk_valid,
             capcxl_ast_p0_rx_dsk_done, capcxl_ast_p1_rx_dsk_done,
             capcxl_ast_p0_rx_dsk_lock_err, capcxl_ast_p1_rx_dsk_lock_err,
             capcxl_ast_hrc_p0_warm_rst_n, capcxl_ast_hrc_p1_warm_rst_n,
             capcxl_ast_hrc_p0_cold_rst_n, capcxl_ast_hrc_p1_cold_rst_n);
  endtask

  task automatic capcxl_print_pipe_lane0(input string tag);
    $display("%0t [CAPCXL_PIPE] %s p0l0 dut_to_vip rst_n=%0b pclk=%0b rate=0x%0h pclk_rate=0x%0h pd=0x%0h width=0x%0h rxwidth=0x%0h txvalid=%0b txelecidle=0x%0h txdetect=%0b txdata=0x%010h txk=0x%0h sync=0x%0h m2p=0x%0h rxterm=%0b rx_eid_dis=%0b | vip_to_dut phystatus=%0b rxvalid=%0b rxelecidle=%0b rxstatus=0x%0h rxdata=0x%010h pclk_ok=%0b p2m=0x%0h",
             $time, tag,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[39:0],
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[3:0],
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_0[39:0],
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_0,
             spd_0.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_0);
    $display("%0t [CAPCXL_PIPE] %s p1l0 dut_to_vip rst_n=%0b pclk=%0b rate=0x%0h pclk_rate=0x%0h pd=0x%0h width=0x%0h rxwidth=0x%0h txvalid=%0b txelecidle=0x%0h txdetect=%0b txdata=0x%010h txk=0x%0h sync=0x%0h m2p=0x%0h rxterm=%0b rx_eid_dis=%0b | vip_to_dut phystatus=%0b rxvalid=%0b rxelecidle=%0b rxstatus=0x%0h rxdata=0x%010h pclk_ok=%0b p2m=0x%0h",
             $time, tag,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pipe_reset_n_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rate_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_rate_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.power_down_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.width_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_width_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_valid_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_elec_idle_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.txdetectrx_loopback_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_0[39:0],
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_data_k_0[3:0],
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.tx_sync_header_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.m2p_message_bus_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_termination_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_eidetect_disable_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.phy_status_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_valid_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_elec_idle_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_status_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.rx_data_0[39:0],
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.pclk_change_ok_0,
             spd_1.vip_port_if.`SVT_PCIE_PIPE_LPC_IF_INST.p2m_message_bus_0);
  endtask

  always @(reset or capcxl_pin_perst_n or capcxl_ninit_done or capcxl_dummy_user_avmm_rst or
           capcxl_app_rst_n or capcxl_rtile_pin_perst_n_o or capcxl_ast_hrc_pin_perst_n or
           capcxl_ast_hrc_pin_perst1_n or
           capcxl_ast_ninit_done_free_run_sync or capcxl_ast_ninit_done_sync or
           capcxl_ast_pldpll_lock_w or capcxl_ast_pldpll_lock_slow or
           capcxl_ast_pipepll_0_lock_w or capcxl_ast_pipepll_0_lock or
           capcxl_ast_pipepll_1_lock_w or capcxl_ast_pipepll_1_lock or
           capcxl_ast_slow_rst_n or capcxl_ast_p0_reset_tree or capcxl_ast_p1_reset_tree or
           capcxl_ast_p0_user_mode_to_pld or capcxl_ast_p1_user_mode_to_pld or
           capcxl_ast_p0_pld_in_use or capcxl_ast_p1_pld_in_use or
           capcxl_ast_p0_pld_link_req_rst or capcxl_ast_p1_pld_link_req_rst or
           capcxl_ast_p0_pld_warm_rst_rdy or capcxl_ast_p1_pld_warm_rst_rdy or
           capcxl_ast_p0_user_avmm_warm_rst_rdy or capcxl_ast_p1_user_avmm_warm_rst_rdy or
           capcxl_ast_p0_tx_dsk_done_w or capcxl_ast_p1_tx_dsk_done_w or
           capcxl_ast_p0_rx_dsk_valid or capcxl_ast_p1_rx_dsk_valid or
           capcxl_ast_p0_rx_dsk_done or capcxl_ast_p1_rx_dsk_done or
           capcxl_ast_p0_rx_dsk_lock_err or capcxl_ast_p1_rx_dsk_lock_err or
           capcxl_ast_hrc_p0_warm_rst_n or capcxl_ast_hrc_p1_warm_rst_n or
           capcxl_ast_hrc_p0_cold_rst_n or capcxl_ast_hrc_p1_cold_rst_n or
           capcxl_p0_slow_reset_n or capcxl_p0_link_up or capcxl_p0_dl_up or
           capcxl_p0_ltssm or capcxl_p0_surprise_down_err or
           capcxl_p1_slow_reset_n or capcxl_p1_link_up or capcxl_p1_dl_up or
           capcxl_p1_ltssm or capcxl_p1_surprise_down_err) begin
    capcxl_print_pcie_status("change");
  end

  initial begin
    wait (reset === 1'b0);
    #1ns;
    capcxl_print_pipe_lane0("after_reset_1ns");
    #100ns;
    capcxl_print_pipe_lane0("after_reset_101ns");
    #10us;
    capcxl_print_pipe_lane0("after_reset_10us");
    #80us;
    capcxl_print_pipe_lane0("after_reset_90us");
    #100us;
    capcxl_print_pipe_lane0("after_reset_190us");
  end

  initial begin
    #100us;
    capcxl_print_pcie_status("checkpoint_100us");
    #400us;
    capcxl_print_pcie_status("checkpoint_500us");
    #500us;
    capcxl_print_pcie_status("checkpoint_1ms");
    if (capcxl_p0_link_up && capcxl_p0_dl_up && capcxl_p1_link_up && capcxl_p1_dl_up) begin
      $display("%0t [CAPCXL_PCIE_STATUS] PASS: both PCIe x8 links are up", $time);
    end else begin
      $display("%0t [CAPCXL_PCIE_STATUS] ERROR: PCIe x8 links are not both up", $time);
    end
  end

endmodule
