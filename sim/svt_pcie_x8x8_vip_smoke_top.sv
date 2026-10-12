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
`ifndef SVT_PCIE_MAX_NUM_LINKS
  `define SVT_PCIE_MAX_NUM_LINKS 2
`endif

`ifndef EXPERTIO_PCIESVC_GLOBAL_SHADOW_PATH
  `define EXPERTIO_PCIESVC_GLOBAL_SHADOW_PATH svt_pcie_x8x8_vip_smoke_top.global_shadow0
`endif
`ifndef SVC_RANDOM_SEED_SCOPE
  `define SVC_RANDOM_SEED_SCOPE svt_pcie_x8x8_vip_smoke_top.global_random_seed
`endif

`include "svt_pcie.uvm.pkg"

module svt_pcie_x8x8_vip_smoke_top;
  timeunit 1ns;
  timeprecision 1fs;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  `include "import_pcie_svt_uvm_pkgs.svi"

  bit reset;
  bit SystemClock;
  int unsigned global_random_seed;
  localparam int NUM_LINKS = 2;
  localparam int LANES_PER_LINK = 8;

  `include `SVC_SOURCE_MAP_SUITE_UTIL_V(pcie_svc,PCIE,latest,svc_util_parms)
  `include `SVC_SOURCE_MAP_SUITE_MODEL_MODULE(pcie_svc,Include,latest,pciesvc_parms)
  `include "hdl_interconnect_macros.sv"
  `include "pcie_device_base_test.sv"

  class capcxl_two_x8_vip_smoke_test extends pcie_device_base_test;
    `uvm_component_utils(capcxl_two_x8_vip_smoke_test)

    function new(string name = "capcxl_two_x8_vip_smoke_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void configure_pipe5_x8_gen5(svt_pcie_device_configuration cfg);
      bit [31:0] all_supported_speeds;

      if (cfg == null) begin
        return;
      end

      all_supported_speeds =
        `SVT_PCIE_SPEED_32_0G |
        `SVT_PCIE_SPEED_16_0G |
        `SVT_PCIE_SPEED_8_0G |
        `SVT_PCIE_SPEED_5_0G |
        `SVT_PCIE_SPEED_2_5G;

      cfg.pcie_spec_ver = svt_pcie_device_configuration::PCIE_SPEC_VER_5_0;
      cfg.pipe_spec_ver = svt_pcie_device_configuration::PIPE_SPEC_VER_5_1;
      cfg.pcie_cfg.pl_cfg.set_link_width_values(LANES_PER_LINK, 32'hffff_ffff, LANES_PER_LINK);
      cfg.pcie_cfg.pl_cfg.set_link_speed_values(all_supported_speeds,
                                                `SVT_PCIE_SPEED_32_0G,
                                                `SVT_PCIE_SPEED_32_0G);
      cfg.pcie_cfg.pl_cfg.enable_serdes_arch = 1;

      foreach (cfg.pcie_cfg.pl_cfg.pipe_width[speed]) begin
        cfg.pcie_cfg.pl_cfg.pipe_width[speed] = svt_pcie_pl_configuration::PIPE_32_BITS;
        cfg.pcie_cfg.pl_cfg.pipe_rx_width[speed] = svt_pcie_pl_configuration::PIPE_32_BITS;
      end

      foreach (cfg.pcie_cfg.pl_cfg.pclk_rate[speed]) begin
        case (speed)
          0: cfg.pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_62_5_MHZ;
          1: cfg.pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_125_MHZ;
          2: cfg.pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_250_MHZ;
          3: cfg.pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_500_MHZ;
          default: cfg.pcie_cfg.pl_cfg.pclk_rate[speed] = svt_pcie_pl_configuration::PCLK_1000_MHZ;
        endcase
      end
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      for (int link = 0; link < NUM_LINKS; link++) begin
        configure_pipe5_x8_gen5(rc_cfg[link]);
        configure_pipe5_x8_gen5(ep_cfg[link]);
      end
    endfunction
  endclass

  `SVT_PCIE_ICM_CREATE_PORT_INST(0,0)
  `SVT_PCIE_ICM_CREATE_PORT_INST(0,1)
  `SVT_PCIE_ICM_CREATE_LINK(0,spd_0,spd_1)
  `SVT_PCIE_ICM_PIPE5_PIPE5_LINK(spd_0,spd_1,SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P0)
  `SVT_PCIE_ICM_DO_CONDITIONAL_INTERCONNECT(0,spd_0,1,spd_1)

  `SVT_PCIE_ICM_CREATE_PORT_INST(1,2)
  `SVT_PCIE_ICM_CREATE_PORT_INST(1,3)
  `SVT_PCIE_ICM_CREATE_LINK(1,spd_2,spd_3)
  `SVT_PCIE_ICM_PIPE5_PIPE5_LINK(spd_2,spd_3,SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P2)
  `SVT_PCIE_ICM_DO_CONDITIONAL_INTERCONNECT(2,spd_2,3,spd_3)

  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P0 = LANES_PER_LINK;
  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P1 = LANES_PER_LINK;
  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P2 = LANES_PER_LINK;
  defparam SVT_PCIE_UI_NUM_PHYSICAL_LANES_P3 = LANES_PER_LINK;

  defparam SVT_PCIE_UI_MPIPE_P0 = 0;
  defparam SVT_PCIE_UI_MPIPE_P1 = 1;
  defparam SVT_PCIE_UI_MPIPE_P2 = 0;
  defparam SVT_PCIE_UI_MPIPE_P3 = 1;

  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P0 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P1 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P2 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_PHY_INTERFACE_TYPE_P3 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P0 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P1 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P2 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;
  defparam SVT_PCIE_UI_MON_PHY_INTERFACE_TYPE_P3 = `SVT_PCIE_UI_PHY_INTERFACE_TYPE_PIPE;

  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P0 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P1 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P2 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PCIE_SPEC_VER_P3 = `SVT_PCIE_UI_PCIE_SPEC_VER_5_0;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P0 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P1 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P2 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;
  defparam SVT_PCIE_UI_PIPE_SPEC_VER_P3 = `SVT_PCIE_UI_PIPE_SPEC_VER_5_1;

  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P0 = 1;
  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P1 = SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P0;
  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P2 = 1;
  defparam SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P3 = SVT_PCIE_UI_PIPE_CLK_FROM_MAC_P2;

  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P0 = 1;
  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P1 = 0;
  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P2 = 1;
  defparam SVT_PCIE_UI_DEVICE_IS_ROOT_P3 = 0;

  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P0 = 0;
  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P1 = 0;
  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P2 = 1;
  defparam SVT_PCIE_UI_HIERARCHY_NUMBER_P3 = 1;

  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P0 = 0;
  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P1 = 0;
  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P2 = 0;
  defparam SVT_PCIE_UI_ENABLE_SHADOW_MEMORY_CHECKING_P3 = 0;

  pciesvc_global_shadow #(.DISPLAY_NAME("global_shadow0.")) global_shadow0();
  defparam global_shadow0.MAX_CFG_CPT_TBL_ENTRIES = 512;
  defparam global_shadow0.HIERARCHY_NUMBER = 0;

  pciesvc_global_shadow #(.DISPLAY_NAME("global_shadow1.")) global_shadow1();
  defparam global_shadow1.MAX_CFG_CPT_TBL_ENTRIES = 512;
  defparam global_shadow1.HIERARCHY_NUMBER = 1;

  initial begin
    SystemClock = 1'b0;
    forever #2ns SystemClock = ~SystemClock;
  end

  initial begin
    $timeformat(-9, 5, " ns", 12);
    reset = 1'b1;
    #10us;
    reset = 1'b0;
  end

  initial begin
    `ifdef SVC_RANDOM_SEED
      global_random_seed = `SVC_RANDOM_SEED;
    `else
      global_random_seed = 0;
    `endif
  end

  initial begin
    $display("[CAPCXL_SVT_SMOKE] Synopsys PCIe VIP two-link x8 PIPE5 Gen5 smoke test starting at %0t", $time);
    #500us;
    $display("[CAPCXL_SVT_SMOKE] 500us checkpoint at %0t", $time);
  end

  initial begin
    repeat (100) #0;
    if ($test$plusargs("UVM_TESTNAME")) begin
      run_test();
    end else begin
      run_test("capcxl_two_x8_vip_smoke_test");
    end
  end
endmodule
