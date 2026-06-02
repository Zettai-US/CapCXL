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
//     Port 0: CXL Type 2 Accelerator (CEU + Shadow Regs)
//     Port 1: CXL Type 3 Memory Expander (SAT + Access Control)
//   Original: PCIe Gen5x16 (R-tile)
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

`ifdef CAPCXL_PCIE_G5_2X8
//---------------------------------------------------------------------------
// PCIe Gen5 2x8 Type2/Type3 Subsystem
//---------------------------------------------------------------------------
// Uses the R-Tile PCIe Gen5 2x8 Endpoint/Endpoint IP. Port 0 is configured
// as Type2 SRAM/no DDR, and port 1 is configured as Type3 memory.
//---------------------------------------------------------------------------

pcie_g4x8x2 u_pcie_g5_2x8 (
  .clk_clk               (USER_CLK),
  .refclk0_clk           (PCIE_REFCLK0),
  .refclk1_clk           (PCIE_REFCLK1),

  .hip_serial_rx_n_in0   (PCIE_RX_N[0]),
  .hip_serial_rx_n_in1   (PCIE_RX_N[1]),
  .hip_serial_rx_n_in2   (PCIE_RX_N[2]),
  .hip_serial_rx_n_in3   (PCIE_RX_N[3]),
  .hip_serial_rx_n_in4   (PCIE_RX_N[4]),
  .hip_serial_rx_n_in5   (PCIE_RX_N[5]),
  .hip_serial_rx_n_in6   (PCIE_RX_N[6]),
  .hip_serial_rx_n_in7   (PCIE_RX_N[7]),
  .hip_serial_rx_n_in8   (PCIE_RX_N[8]),
  .hip_serial_rx_n_in9   (PCIE_RX_N[9]),
  .hip_serial_rx_n_in10  (PCIE_RX_N[10]),
  .hip_serial_rx_n_in11  (PCIE_RX_N[11]),
  .hip_serial_rx_n_in12  (PCIE_RX_N[12]),
  .hip_serial_rx_n_in13  (PCIE_RX_N[13]),
  .hip_serial_rx_n_in14  (PCIE_RX_N[14]),
  .hip_serial_rx_n_in15  (PCIE_RX_N[15]),

  .hip_serial_rx_p_in0   (PCIE_RX_P[0]),
  .hip_serial_rx_p_in1   (PCIE_RX_P[1]),
  .hip_serial_rx_p_in2   (PCIE_RX_P[2]),
  .hip_serial_rx_p_in3   (PCIE_RX_P[3]),
  .hip_serial_rx_p_in4   (PCIE_RX_P[4]),
  .hip_serial_rx_p_in5   (PCIE_RX_P[5]),
  .hip_serial_rx_p_in6   (PCIE_RX_P[6]),
  .hip_serial_rx_p_in7   (PCIE_RX_P[7]),
  .hip_serial_rx_p_in8   (PCIE_RX_P[8]),
  .hip_serial_rx_p_in9   (PCIE_RX_P[9]),
  .hip_serial_rx_p_in10  (PCIE_RX_P[10]),
  .hip_serial_rx_p_in11  (PCIE_RX_P[11]),
  .hip_serial_rx_p_in12  (PCIE_RX_P[12]),
  .hip_serial_rx_p_in13  (PCIE_RX_P[13]),
  .hip_serial_rx_p_in14  (PCIE_RX_P[14]),
  .hip_serial_rx_p_in15  (PCIE_RX_P[15]),

  .hip_serial_tx_n_out0  (PCIE_TX_N[0]),
  .hip_serial_tx_n_out1  (PCIE_TX_N[1]),
  .hip_serial_tx_n_out2  (PCIE_TX_N[2]),
  .hip_serial_tx_n_out3  (PCIE_TX_N[3]),
  .hip_serial_tx_n_out4  (PCIE_TX_N[4]),
  .hip_serial_tx_n_out5  (PCIE_TX_N[5]),
  .hip_serial_tx_n_out6  (PCIE_TX_N[6]),
  .hip_serial_tx_n_out7  (PCIE_TX_N[7]),
  .hip_serial_tx_n_out8  (PCIE_TX_N[8]),
  .hip_serial_tx_n_out9  (PCIE_TX_N[9]),
  .hip_serial_tx_n_out10 (PCIE_TX_N[10]),
  .hip_serial_tx_n_out11 (PCIE_TX_N[11]),
  .hip_serial_tx_n_out12 (PCIE_TX_N[12]),
  .hip_serial_tx_n_out13 (PCIE_TX_N[13]),
  .hip_serial_tx_n_out14 (PCIE_TX_N[14]),
  .hip_serial_tx_n_out15 (PCIE_TX_N[15]),

  .hip_serial_tx_p_out0  (PCIE_TX_P[0]),
  .hip_serial_tx_p_out1  (PCIE_TX_P[1]),
  .hip_serial_tx_p_out2  (PCIE_TX_P[2]),
  .hip_serial_tx_p_out3  (PCIE_TX_P[3]),
  .hip_serial_tx_p_out4  (PCIE_TX_P[4]),
  .hip_serial_tx_p_out5  (PCIE_TX_P[5]),
  .hip_serial_tx_p_out6  (PCIE_TX_P[6]),
  .hip_serial_tx_p_out7  (PCIE_TX_P[7]),
  .hip_serial_tx_p_out8  (PCIE_TX_P[8]),
  .hip_serial_tx_p_out9  (PCIE_TX_P[9]),
  .hip_serial_tx_p_out10 (PCIE_TX_P[10]),
  .hip_serial_tx_p_out11 (PCIE_TX_P[11]),
  .hip_serial_tx_p_out12 (PCIE_TX_P[12]),
  .hip_serial_tx_p_out13 (PCIE_TX_P[13]),
  .hip_serial_tx_p_out14 (PCIE_TX_P[14]),
  .hip_serial_tx_p_out15 (PCIE_TX_P[15]),

  .pin_perst_reset_n     (PERST_L),
  .reset_reset           (~PERST_L)
);

`else

//---------------------------------------------------------------------------
// CapCXL Gen5 x8x2 Subsystem
//---------------------------------------------------------------------------
// Port 0 (lanes 0-7):  CXL Type 2 Accelerator (CXL.cache + CXL.mem)
//                       - CEU for capability token verification
//                       - Shadow registers for base+bounds (CHERI-style)
//                       - MMIO doorbell for compiler communication
//
// Port 1 (lanes 8-15): CXL Type 3 Memory Expander (CXL.mem)
//                       - SAT table for inter-host access control
//                       - DCD region management
//                       - Violation logging
//---------------------------------------------------------------------------

wire         p0_fault_irq;
wire         p1_violation_irq;
wire         p0_link_up;
wire         p1_link_up;
wire [3:0]   spdm_state_out;
wire         spdm_session_active;

capcxl_g5x8x2_top u_capcxl (
  .clk              (USER_CLK),
  .rst_n            (1'b1),

  // CXL R-tile clocks and reset
  .refclk0          (PCIE_REFCLK0),
  .refclk1          (PCIE_REFCLK1),
  .refclk4          (USER_CLK),        // Fabric PLL refclk (use USER_CLK for now)
  .pin_perst_n      (PERST_L),
  .nInit_done       (1'b0),            // Active-low init done

  // CXL serial (x16 bifurcated)
  .cxl_rx_p         (PCIE_RX_P),
  .cxl_rx_n         (PCIE_RX_N),
  .cxl_tx_p         (PCIE_TX_P),
  .cxl_tx_n         (PCIE_TX_N),

  // DDR4 (packed [1:0] for 2 channels, matching mc_emif_avmm)
  // TODO: Connect to P0/P1_DDR4_* board pins when DDR is enabled
  .mem_refclk       (2'b0),
  .mem_ck           (),
  .mem_ck_n         (),
  .mem_a            (),
  .mem_act_n        (),
  .mem_ba           (),
  .mem_bg           (),
  .mem_cke          (),
  .mem_cs_n         (),
  .mem_odt          (),
  .mem_reset_n      (),
  .mem_par          (),
  .mem_alert_n      (2'b11),
  .mem_oct_rzqin    (2'b0),
  .mem_dq           (),
  .mem_dqs          (),
  .mem_dqs_n        (),
  .mem_dbi_n        (),

  // PIPE mode ports left unconnected at board level (synthesis uses serial)
  // In simulation, connect these to PIPE BFM via `define CXL_SIM

  // Interrupts
  .p0_fault_irq     (p0_fault_irq),
  .p1_violation_irq (p1_violation_irq),

  // Status
  .p0_link_up       (p0_link_up),
  .p1_link_up       (p1_link_up),
  .spdm_state_out   (spdm_state_out),
  .spdm_session_active (spdm_session_active)
);

`endif

endmodule // ia780i_golden_top
