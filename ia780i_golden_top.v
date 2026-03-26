//------------------------------------------------------------------------------
//
//      This source code is provided to you (the Licensee) under license
//      by BittWare, a Molex Company. To view or use this source code,
//      the Licensee must accept a Software License Agreement (viewable
//      at developer.bittware.com), which is commonly provided as a click-
//      through license agreement. The terms of the Software License
//      Agreement govern all use and distribution of this file unless an
//      alternative superseding license has been executed with BittWare.
//      This source code and its derivatives may not be distributed to
//      third parties in source code form. Software including or derived
//      from this source code, including derivative works thereof created
//      by Licensee, may be distributed to third parties with BittWare
//      hardware only and in executable form only.
//
//      The click-through license is available here:
//        https://developer.bittware.com/software_license.txt
//
//------------------------------------------------------------------------------
//      UNCLASSIFIED//FOR OFFICIAL USE ONLY
//------------------------------------------------------------------------------
// Title       : IA-780i (top level)
// Project     : IA-780i
//------------------------------------------------------------------------------
// Description:
//   This is the top level of the IA-780i.
//   It contains an almost empty architecture and will error if a full
//   compilation is attempted.
//   Example uses for the golden top include as a reference project that
//   contains the FPGA pins, associated I/O constraints and required Quartus
//   settings, as an empty project starting point or for configuring IP from
//   Intels IP Catalog with the correct device.
//
// Main interfaces / groupings:
//   CXL Gen5 x8x2 (R-tile) - CapCXL Security Architecture
//     Port 0: CXL Type 2 Accelerator with CEU (capability tokens)
//     Port 1: CXL Type 3 Memory Expander with SAT (access control)
//   General Clocks
//   F-Tile Clocking, used for the QSFP-DDs
//   Board Management Controller (BMC) Interface
//   LEDs, GPIO, Other
//   2 x 16/32GB SODIMM DDR4 Banks
//   QSFP-DDs (F-tile)
//   1 x 4GB component DDR4 bank (for HPS)
//   HPS
//------------------------------------------------------------------------------
// Known Issues and Omissions:
// If a full compilation is attempted it will error during the fitter plan stage:
//   Error(179000): Design requires 672 user-specified I/O pins -- too many to
//   fit in the 480 user I/O pin locations available in the selected device
//------------------------------------------------------------------------------

module ia780i_golden_top
  (
  //---------------------------------------------------------------------------
  // PCIe Gen5 x16
  //---------------------------------------------------------------------------
  input              PERST_L,
  input              PCIE_REFCLK0,
  input              PCIE_REFCLK1,
  input       [15:0] PCIE_RX_P,
  input       [15:0] PCIE_RX_N,
  output      [15:0] PCIE_TX_P,
  output      [15:0] PCIE_TX_N,
  //---------------------------------------------------------------------------
  // General Clocks
  //---------------------------------------------------------------------------
  input              USER_CLK
`ifdef not_yet
  ,
  input              U1PPS,
  input              CLKA,
  //---------------------------------------------------------------------------
  // F-Tile Clocking, used for the QSFPDDs
  //---------------------------------------------------------------------------
  input              FTILE_REFCLK_CH2, // Refclk #2
  input              FTILE_REFCLK_CH3, // Refclk #3
  input              FTILE_REFCLK_CH4, // Refclk #4
  input              FTILE_REFCLK_CH5, // Refclk #5
  // Recovered Clocks (output from F-Tile)
  output             RECV0_CLK,        // Refclk #9
  output             RECV1_CLK,        // Refclk #8
  //---------------------------------------------------------------------------
  // Board Management Controller (BMC) Interface
  //---------------------------------------------------------------------------
  // BMC interface present in FPGA design
  output             BMC_IF_PRESENT_L,
  // BMC interface FPGA Ingress SPI and IRQ
  input              FPGA_IG_SPI_SCK,
  input              FPGA_IG_SPI_PCS0,
  input              FPGA_IG_SPI_MOSI,
  output             FPGA_IG_SPI_MISO,
  output             FPGA_TO_BMC_IRQ,
  // BMC interface FPGA Egress SPI and IRQ
  output             FPGA_EG_SPI_SCK,
  output             FPGA_EG_SPI_PCS0,
  output             FPGA_EG_SPI_MOSI,
  input              FPGA_EG_SPI_MISO,
  input              BMC_TO_FPGA_IRQ,
  // BMC GPIO - RESERVED for future use
  output             BMC_GPIO0,
  input              BMC_GPIO1,
  //---------------------------------------------------------------------------
  // Board Management Controller (BMC) reset
  //---------------------------------------------------------------------------
  input              BMC_RST_L,
  //---------------------------------------------------------------------------
  // LEDs, GPIO, Other
  //---------------------------------------------------------------------------
  // LEDs
  output             LED_G_L,
  output             LED_R_L,
  // External GPIO
  inout        [3:0] EXT_GPIO,
  output       [3:0] EXT_GPIO_DIR,
  output             EXT_GPIO_EN_L,
  // Test Point
  inout              DEBUG_TP,
  //---------------------------------------------------------------------------
  // DDR4 SDRAM - Port 0
  //---------------------------------------------------------------------------
  input              P0_DDR4_REFCLK,
  output       [1:0] P0_DDR4_CLK_P,
  output       [1:0] P0_DDR4_CLK_N,
  output      [16:0] P0_DDR4_A,
  output       [0:0] P0_DDR4_ACT_L,
  output       [1:0] P0_DDR4_BA,
  output       [1:0] P0_DDR4_BG,
  output       [1:0] P0_DDR4_CKE,
  output       [1:0] P0_DDR4_CS_L,
  output       [1:0] P0_DDR4_ODT,
  output       [0:0] P0_DDR4_RESET_L,
  output       [0:0] P0_DDR4_PARITY,
  input        [0:0] P0_DDR4_ALERT_L,
  inout        [7:0] P0_DDR4_DM,
  inout        [7:0] P0_DDR4_DQS_P,
  inout        [7:0] P0_DDR4_DQS_N,
  inout       [63:0] P0_DDR4_DQ,
  input              P0_RZQ,
  //---------------------------------------------------------------------------
  // DDR4 SDRAM - Port 1
  //---------------------------------------------------------------------------
  input              P1_DDR4_REFCLK,
  output       [1:0] P1_DDR4_CLK_P,
  output       [1:0] P1_DDR4_CLK_N,
  output      [16:0] P1_DDR4_A,
  output       [0:0] P1_DDR4_ACT_L,
  output       [1:0] P1_DDR4_BA,
  output       [1:0] P1_DDR4_BG,
  output       [1:0] P1_DDR4_CKE,
  output       [1:0] P1_DDR4_CS_L,
  output       [1:0] P1_DDR4_ODT,
  output       [0:0] P1_DDR4_RESET_L,
  output       [0:0] P1_DDR4_PARITY,
  input        [0:0] P1_DDR4_ALERT_L,
  inout        [7:0] P1_DDR4_DM,
  inout        [7:0] P1_DDR4_DQS_P,
  inout        [7:0] P1_DDR4_DQS_N,
  inout       [63:0] P1_DDR4_DQ,
  input              P1_RZQ,
  //---------------------------------------------------------------------------
  // HPS DDR4 SDRAM
  //---------------------------------------------------------------------------
  input              HPS_DDR4_REFCLK,
  output       [0:0] HPS_DDR4_CLK_P,
  output       [0:0] HPS_DDR4_CLK_N,
  output      [16:0] HPS_DDR4_A,
  output       [0:0] HPS_DDR4_ACT_L,
  output       [1:0] HPS_DDR4_BA,
  output       [0:0] HPS_DDR4_BG,
  output       [0:0] HPS_DDR4_CKE,
  output       [0:0] HPS_DDR4_CS_L,
  output       [0:0] HPS_DDR4_ODT,
  output       [0:0] HPS_DDR4_RESET_L,
  output       [0:0] HPS_DDR4_PARITY,
  input        [0:0] HPS_DDR4_ALERT_L,
  inout        [4:0] HPS_DDR4_DM,
  inout        [4:0] HPS_DDR4_DQS_P,
  inout        [4:0] HPS_DDR4_DQS_N,
  inout       [39:0] HPS_DDR4_DQ,
  input              HPS_RZQ,
  //---------------------------------------------------------------------------
  // QSFPDD0
  //---------------------------------------------------------------------------
  output       [7:0] QSFPDD0_TX_P,
  output       [7:0] QSFPDD0_TX_N,
  input        [7:0] QSFPDD0_RX_P,
  input        [7:0] QSFPDD0_RX_N,
  //---------------------------------------------------------------------------
  // QSFPDD1
  //---------------------------------------------------------------------------
  output       [7:0] QSFPDD1_TX_P,
  output       [7:0] QSFPDD1_TX_N,
  input        [7:0] QSFPDD1_RX_P,
  input        [7:0] QSFPDD1_RX_N,
  //---------------------------------------------------------------------------
  // HPS
  //---------------------------------------------------------------------------
  input              HPS_CLK,
  output             HPS_UART_TXD,
  input              HPS_UART_RXD,
  inout        [7:0] HPS_NAND_D,
  output             HPS_NAND_CE_L,
  output             HPS_NAND_CLE,
  output             HPS_NAND_ALE,
  output             HPS_NAND_WE_L,
  output             HPS_NAND_RE_L,
  output             HPS_NAND_WP_L,
  input              HPS_NAND_RB_L,
  // External connections to J13 for Ethernet PHY
  output             ETH_PHY_RESET_L,
  inout              EMAC_MDIO,
  input              EMAC_MDC,
  output             EMAC_TX_CLK,
  output             EMAC_TX_CTL,
  output       [3:0] EMAC_TXD,
  input              EMAC_RX_CLK,
  input              EMAC_RX_CTL,
  input        [3:0] EMAC_RXD
`endif
  );

// The BMC_IF_PRESENT_L must be driven to ensure proper BMC operation.
// When the Bittware BMC FPGA IP is integrated into the design, comment out the statement below (and connect BMC_IF_PRESENT_L to the IP).
assign BMC_IF_PRESENT_L = 1'b1;

//---------------------------------------------------------------------------
// CapCXL Gen5 x8x2 Subsystem
//---------------------------------------------------------------------------
// Port 0 (lanes 0-7):  CXL Type 2 Accelerator with CEU for capability tokens
// Port 1 (lanes 8-15): CXL Type 3 Memory Expander with SAT for access control
//---------------------------------------------------------------------------

wire p0_fault_irq;
wire [63:0] p0_fault_addr;
wire p1_violation_irq;
wire [63:0] p1_violation_addr;
wire [3:0] spdm_state;
wire spdm_session_active;

capcxl_g5x8x2_top u_capcxl (
  .clk(USER_CLK),
  .rst_n(1'b1),                 // Core reset driven by CXL IP internally

  // CXL R-tile clocks and reset
  .refclk0(PCIE_REFCLK0),
  .refclk1(PCIE_REFCLK1),
  .refclk4(USER_CLK),           // Fabric PLL refclk
  .pin_perst_n(PERST_L),        // Dedicated HIP reset
  .nInit_done(1'b0),            // Active-low: 0 = init done

  .cxl_rx_p(PCIE_RX_P),
  .cxl_rx_n(PCIE_RX_N),
  .cxl_tx_p(PCIE_TX_P),
  .cxl_tx_n(PCIE_TX_N),

  // DDR4 Memory Interface (to mc_top - placeholder for now)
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

  // Status/Interrupt Outputs
  .p0_fault_irq(p0_fault_irq),
  .p0_fault_addr(p0_fault_addr),

  .p1_violation_irq(p1_violation_irq),
  .p1_violation_addr(p1_violation_addr),

  .spdm_state_out(spdm_state),
  .spdm_session_active(spdm_session_active)
);

// Optional: Drive LEDs based on status
assign LED_G_L = ~spdm_session_active;  // Green LED on when SPDM key established
assign LED_R_L = ~(p0_fault_irq | p1_violation_irq);  // Red LED on for faults/violations
endmodule // ia780i_golden_top

