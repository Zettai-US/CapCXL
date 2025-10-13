`include "apci_defines.svh"
`define CXL_PIPE_MODE

module apci_top;

import apci_pkg::*;
import apci_pkg_test::*;

apci_device rc;
apci_device ep0;

`define CXL_PIPE_MODE_4x2

`ifdef CXL_PIPE_MODE_4x2
    `define APCI_NUM_LANES 4
`endif

`ifndef APCI_NUM_LANES
    `define APCI_NUM_LANES 8
`endif
`ifndef APCI_COMMON_CLOCK
    `define APCI_COMMON_CLOCK 0
`endif
`ifndef APCI_PCLK_AS_PHY_INPUT
    `define APCI_PCLK_AS_PHY_INPUT 1
`endif
`ifndef APCI_DYNAMIC_PRESET_COEF_UPDATES
    `define APCI_DYNAMIC_PRESET_COEF_UPDATES 0
`endif
`ifndef APCI_SERDES_MODE
    `define APCI_SERDES_MODE 1
`endif
`ifndef APCI_COMMON_MODE_V
    `define APCI_COMMON_MODE_V 'hz
`endif
`ifndef APCI_GEN1_DW
    `define APCI_GEN1_DW APCI_Width_8bit
`endif
`ifndef APCI_GEN2_DW
    `define APCI_GEN2_DW APCI_Width_16bit
`endif
`ifndef APCI_GEN3_DW
    `define APCI_GEN3_DW APCI_Width_32bit
`endif
`ifndef APCI_GEN4_DW
    `define APCI_GEN4_DW APCI_Width_32bit
`endif
`ifndef APCI_GEN5_DW
    `define APCI_GEN5_DW APCI_Width_32bit
`endif
`ifndef APCI_GEN6_DW
    `define APCI_GEN6_DW APCI_Width_32bit
`endif
`ifndef APCI_CCIX_20G_DW
    `define APCI_CCIX_20G_DW APCI_Width_8bit
`endif
`ifndef APCI_CCIX_25G_DW
    `define APCI_CCIX_25G_DW APCI_Width_8bit
`endif
`ifndef APCI_GEN1_CLK
    `define APCI_GEN1_CLK APCI_Pclk_250Mhz
`endif
`ifndef APCI_GEN2_CLK
    `define APCI_GEN2_CLK APCI_Pclk_250Mhz
`endif
`ifndef APCI_GEN3_CLK
    `define APCI_GEN3_CLK APCI_Pclk_250Mhz
`endif
`ifndef APCI_GEN4_CLK
    `define APCI_GEN4_CLK APCI_Pclk_500Mhz
`endif
`ifndef APCI_GEN5_CLK
    `define APCI_GEN5_CLK APCI_Pclk_1000Mhz
`endif
`ifndef APCI_GEN6_CLK
    `define APCI_GEN6_CLK APCI_Pclk_2000Mhz
`endif
`ifndef APCI_CCIX_20G_CLK
    `define APCI_CCIX_20G_CLK APCI_CCIX_Pclk_2500Mhz
`endif
`ifndef APCI_CCIX_25G_CLK
    `define APCI_CCIX_25G_CLK APCI_CCIX_Pclk_3125Mhz
`endif
`ifndef APCI_MAX_DATA_WIDTH
    `define APCI_MAX_DATA_WIDTH APCI_Width_32bit
`endif

`ifdef APCI_FIXED_WIDTH
    parameter GEN1_W   = APCI_Width_32bit;
    parameter GEN2_W   = APCI_Width_32bit;
    parameter GEN3_W   = APCI_Width_32bit;
    parameter GEN4_W   = APCI_Width_32bit;
    parameter GEN5_W   = APCI_Width_32bit;
    parameter GEN6_W   = APCI_Width_32bit;
    parameter CCIX_20G_W = APCI_Width_32bit;
    parameter CCIX_25G_W = APCI_Width_32bit;
    parameter GEN1_CLK = APCI_Pclk_62_5Mhz; // 62.5M
    parameter GEN2_CLK = APCI_Pclk_125Mhz;  // 125M
    parameter GEN3_CLK = APCI_Pclk_250Mhz;  // 250M
    parameter GEN4_CLK = APCI_Pclk_500Mhz;  // 500M
    parameter GEN5_CLK = APCI_Pclk_1000Mhz; // 1000M
    parameter GEN6_CLK = APCI_Pclk_2000Mhz; // 2000M
    parameter CCIX_20G_CLK = APCI_CCIX_Pclk_625Mhz; // 625M
    parameter CCIX_25G_CLK = APCI_CCIX_Pclk_781_25Mhz; // 781.25M
`else // fixed  clock
    parameter GEN1_W   = `APCI_GEN1_DW;
    parameter GEN2_W   = `APCI_GEN2_DW;
    parameter GEN3_W   = `APCI_GEN3_DW;
    parameter GEN4_W   = `APCI_GEN4_DW;
    parameter GEN5_W   = `APCI_GEN5_DW;
    parameter GEN6_W   = `APCI_GEN6_DW;
    parameter CCIX_20G_W = `APCI_CCIX_20G_DW;
    parameter CCIX_25G_W = `APCI_CCIX_25G_DW;
    parameter GEN1_CLK = `APCI_GEN1_CLK; 
    parameter GEN2_CLK = `APCI_GEN2_CLK;
    parameter GEN3_CLK = `APCI_GEN3_CLK;
    parameter GEN4_CLK = `APCI_GEN4_CLK; 
    parameter GEN5_CLK = `APCI_GEN5_CLK; 
    parameter GEN6_CLK = `APCI_GEN6_CLK; 
    parameter CCIX_20G_CLK = `APCI_CCIX_20G_CLK;
    parameter CCIX_25G_CLK = `APCI_CCIX_25G_CLK;
`endif

apci_pipe_intf rc_pif0[`APCI_NUM_LANES]();
apci_pipe_intf rc_pif1[`APCI_NUM_LANES]();
apci_pipe_intf ep_pif0[`APCI_NUM_LANES]();
apci_pipe_intf ep_pif1[`APCI_NUM_LANES]();

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
        wire [15:0]                                                     cxl_rx_n, cxl_rx_p, cxl_tx_n, cxl_tx_p;
        wire [`APCI_NUM_LANES-1:0]                                      tx_data, tx_datan, rx_data, rx_datan;
        wire                                                            clkreq_n;

        //---------------------------------------------------------------------------
        //To RTILE
        //---------------------------------------------------------------------------
        logic                                                           refclk0;
        logic                                                           refclk1;
        logic                                                           refclk2;
        logic                                                           refclk3;
        logic                                                           refclk4;
        logic                                                           resetn;
    
        //---------------------------------------------------------------------------
        //To RTILE: CXL_SIM reduction Pipe Mode 
        //---------------------------------------------------------------------------
        `ifdef CXL_PIPE_MODE
            logic         phy_sys_ial_0__pipe_Reset_l;
            logic         phy_sys_ial_1__pipe_Reset_l;
            logic         phy_sys_ial_2__pipe_Reset_l;
            logic         phy_sys_ial_3__pipe_Reset_l;
            logic         phy_sys_ial_4__pipe_Reset_l;
            logic         phy_sys_ial_5__pipe_Reset_l;
            logic         phy_sys_ial_6__pipe_Reset_l;
            logic         phy_sys_ial_7__pipe_Reset_l;
            logic         phy_sys_ial_8__pipe_Reset_l;
            logic         phy_sys_ial_9__pipe_Reset_l;
            logic         phy_sys_ial_10__pipe_Reset_l;
            logic         phy_sys_ial_11__pipe_Reset_l;
            logic         phy_sys_ial_12__pipe_Reset_l;
            logic         phy_sys_ial_13__pipe_Reset_l;
            logic         phy_sys_ial_14__pipe_Reset_l;
            logic         phy_sys_ial_15__pipe_Reset_l;
            logic         o_phy_0_pipe_TxDataValid;
            logic [39:0]  o_phy_0_pipe_TxData;
            logic         o_phy_0_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_0_pipe_TxElecIdle;
            logic [3:0]   o_phy_0_pipe_PowerDown;
            logic [2:0]   o_phy_0_pipe_Rate;
            logic         o_phy_0_pipe_PclkChangeAck;
            logic [2:0]   o_phy_0_pipe_PCLKRate;
            logic [1:0]   o_phy_0_pipe_Width;
            logic         o_phy_0_pipe_PCLK;
            logic         o_phy_0_pipe_rxelecidle_disable;
            logic         o_phy_0_pipe_txcmnmode_disable;
            logic         o_phy_0_pipe_srisenable;
            logic         o_phy_0_pipe_RxStandby;
            logic         o_phy_0_pipe_RxTermination;
            logic [1:0]   o_phy_0_pipe_RxWidth;
            logic [7:0]   o_phy_0_pipe_M2P_MessageBus;
            logic         o_phy_0_pipe_rxbitslip_req;
            logic [4:0]   o_phy_0_pipe_rxbitslip_va;
            logic         i_phy_0_pipe_RxClk;
            logic         i_phy_0_pipe_RxValid;
            logic [39:0]  i_phy_0_pipe_RxData;
            logic         i_phy_0_pipe_RxElecIdle;
            logic [2:0]   i_phy_0_pipe_RxStatus;
            logic         i_phy_0_pipe_RxStandbyStatus;
            logic         i_phy_0_pipe_PhyStatus;
            logic         i_phy_0_pipe_PclkChangeOk;
            logic [7:0]   i_phy_0_pipe_P2M_MessageBus;
            logic         i_phy_0_pipe_RxBitSlip_Ack;
            logic         o_phy_1_pipe_TxDataValid;
            logic [39:0]  o_phy_1_pipe_TxData;
            logic         o_phy_1_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_1_pipe_TxElecIdle;
            logic [3:0]   o_phy_1_pipe_PowerDown;
            logic [2:0]   o_phy_1_pipe_Rate;
            logic         o_phy_1_pipe_PclkChangeAck;
            logic [2:0]   o_phy_1_pipe_PCLKRate;
            logic [1:0]   o_phy_1_pipe_Width;
            logic         o_phy_1_pipe_PCLK;
            logic         o_phy_1_pipe_rxelecidle_disable;
            logic         o_phy_1_pipe_txcmnmode_disable;
            logic         o_phy_1_pipe_srisenable;
            logic         o_phy_1_pipe_RxStandby;
            logic         o_phy_1_pipe_RxTermination;
            logic [1:0]   o_phy_1_pipe_RxWidth;
            logic [7:0]   o_phy_1_pipe_M2P_MessageBus;
            logic         o_phy_1_pipe_rxbitslip_req;
            logic [4:0]   o_phy_1_pipe_rxbitslip_va;
            logic         i_phy_1_pipe_RxClk;
            logic         i_phy_1_pipe_RxValid;
            logic [39:0]  i_phy_1_pipe_RxData;
            logic         i_phy_1_pipe_RxElecIdle;
            logic [2:0]   i_phy_1_pipe_RxStatus;
            logic         i_phy_1_pipe_RxStandbyStatus;
            logic         i_phy_1_pipe_PhyStatus;
            logic         i_phy_1_pipe_PclkChangeOk;
            logic [7:0]   i_phy_1_pipe_P2M_MessageBus;
            logic         i_phy_1_pipe_RxBitSlip_Ack;
            logic         o_phy_2_pipe_TxDataValid;
            logic [39:0]  o_phy_2_pipe_TxData;
            logic         o_phy_2_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_2_pipe_TxElecIdle;
            logic [3:0]   o_phy_2_pipe_PowerDown;
            logic [2:0]   o_phy_2_pipe_Rate;
            logic         o_phy_2_pipe_PclkChangeAck;
            logic [2:0]   o_phy_2_pipe_PCLKRate;
            logic [1:0]   o_phy_2_pipe_Width;
            logic         o_phy_2_pipe_PCLK;
            logic         o_phy_2_pipe_rxelecidle_disable;
            logic         o_phy_2_pipe_txcmnmode_disable;
            logic         o_phy_2_pipe_srisenable;
            logic         o_phy_2_pipe_RxStandby;
            logic         o_phy_2_pipe_RxTermination;
            logic [1:0]   o_phy_2_pipe_RxWidth;
            logic [7:0]   o_phy_2_pipe_M2P_MessageBus;
            logic         o_phy_2_pipe_rxbitslip_req;
            logic [4:0]   o_phy_2_pipe_rxbitslip_va;
            logic         i_phy_2_pipe_RxClk;
            logic         i_phy_2_pipe_RxValid;
            logic [39:0]  i_phy_2_pipe_RxData;
            logic         i_phy_2_pipe_RxElecIdle;
            logic [2:0]   i_phy_2_pipe_RxStatus;
            logic         i_phy_2_pipe_RxStandbyStatus;
            logic         i_phy_2_pipe_PhyStatus;
            logic         i_phy_2_pipe_PclkChangeOk;
            logic [7:0]   i_phy_2_pipe_P2M_MessageBus;
            logic         i_phy_2_pipe_RxBitSlip_Ack;
            logic         o_phy_3_pipe_TxDataValid;
            logic [39:0]  o_phy_3_pipe_TxData;
            logic         o_phy_3_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_3_pipe_TxElecIdle;
            logic [3:0]   o_phy_3_pipe_PowerDown;
            logic [2:0]   o_phy_3_pipe_Rate;
            logic         o_phy_3_pipe_PclkChangeAck;
            logic [2:0]   o_phy_3_pipe_PCLKRate;
            logic [1:0]   o_phy_3_pipe_Width;
            logic         o_phy_3_pipe_PCLK;
            logic         o_phy_3_pipe_rxelecidle_disable;
            logic         o_phy_3_pipe_txcmnmode_disable;
            logic         o_phy_3_pipe_srisenable;
            logic         o_phy_3_pipe_RxStandby;
            logic         o_phy_3_pipe_RxTermination;
            logic [1:0]   o_phy_3_pipe_RxWidth;
            logic [7:0]   o_phy_3_pipe_M2P_MessageBus;
            logic         o_phy_3_pipe_rxbitslip_req;
            logic [4:0]   o_phy_3_pipe_rxbitslip_va;
            logic         i_phy_3_pipe_RxClk;
            logic         i_phy_3_pipe_RxValid;
            logic [39:0]  i_phy_3_pipe_RxData;
            logic         i_phy_3_pipe_RxElecIdle;
            logic [2:0]   i_phy_3_pipe_RxStatus;
            logic         i_phy_3_pipe_RxStandbyStatus;
            logic         i_phy_3_pipe_PhyStatus;
            logic         i_phy_3_pipe_PclkChangeOk;
            logic [7:0]   i_phy_3_pipe_P2M_MessageBus;
            logic         i_phy_3_pipe_RxBitSlip_Ack;
            logic         o_phy_4_pipe_TxDataValid;
            logic [39:0]  o_phy_4_pipe_TxData;
            logic         o_phy_4_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_4_pipe_TxElecIdle;
            logic [3:0]   o_phy_4_pipe_PowerDown;
            logic [2:0]   o_phy_4_pipe_Rate;
            logic         o_phy_4_pipe_PclkChangeAck;
            logic [2:0]   o_phy_4_pipe_PCLKRate;
            logic [1:0]   o_phy_4_pipe_Width;
            logic         o_phy_4_pipe_PCLK;
            logic         o_phy_4_pipe_rxelecidle_disable;
            logic         o_phy_4_pipe_txcmnmode_disable;
            logic         o_phy_4_pipe_srisenable;
            logic         o_phy_4_pipe_RxStandby;
            logic         o_phy_4_pipe_RxTermination;
            logic [1:0]   o_phy_4_pipe_RxWidth;
            logic [7:0]   o_phy_4_pipe_M2P_MessageBus;
            logic         o_phy_4_pipe_rxbitslip_req;
            logic [4:0]   o_phy_4_pipe_rxbitslip_va;
            logic         i_phy_4_pipe_RxClk;
            logic         i_phy_4_pipe_RxValid;
            logic [39:0]  i_phy_4_pipe_RxData;
            logic         i_phy_4_pipe_RxElecIdle;
            logic [2:0]   i_phy_4_pipe_RxStatus;
            logic         i_phy_4_pipe_RxStandbyStatus;
            logic         i_phy_4_pipe_PhyStatus;
            logic         i_phy_4_pipe_PclkChangeOk;
            logic [7:0]   i_phy_4_pipe_P2M_MessageBus;
            logic         i_phy_4_pipe_RxBitSlip_Ack;
            logic         o_phy_5_pipe_TxDataValid;
            logic [39:0]  o_phy_5_pipe_TxData;
            logic         o_phy_5_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_5_pipe_TxElecIdle;
            logic [3:0]   o_phy_5_pipe_PowerDown;
            logic [2:0]   o_phy_5_pipe_Rate;
            logic         o_phy_5_pipe_PclkChangeAck;
            logic [2:0]   o_phy_5_pipe_PCLKRate;
            logic [1:0]   o_phy_5_pipe_Width;
            logic         o_phy_5_pipe_PCLK;
            logic         o_phy_5_pipe_rxelecidle_disable;
            logic         o_phy_5_pipe_txcmnmode_disable;
            logic         o_phy_5_pipe_srisenable;
            logic         o_phy_5_pipe_RxStandby;
            logic         o_phy_5_pipe_RxTermination;
            logic [1:0]   o_phy_5_pipe_RxWidth;
            logic [7:0]   o_phy_5_pipe_M2P_MessageBus;
            logic         o_phy_5_pipe_rxbitslip_req;
            logic [4:0]   o_phy_5_pipe_rxbitslip_va;
            logic         i_phy_5_pipe_RxClk;
            logic         i_phy_5_pipe_RxValid;
            logic [39:0]  i_phy_5_pipe_RxData;
            logic         i_phy_5_pipe_RxElecIdle;
            logic [2:0]   i_phy_5_pipe_RxStatus;
            logic         i_phy_5_pipe_RxStandbyStatus;
            logic         i_phy_5_pipe_PhyStatus;
            logic         i_phy_5_pipe_PclkChangeOk;
            logic [7:0]   i_phy_5_pipe_P2M_MessageBus;
            logic         i_phy_5_pipe_RxBitSlip_Ack;
            logic         o_phy_6_pipe_TxDataValid;
            logic [39:0]  o_phy_6_pipe_TxData;
            logic         o_phy_6_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_6_pipe_TxElecIdle;
            logic [3:0]   o_phy_6_pipe_PowerDown;
            logic [2:0]   o_phy_6_pipe_Rate;
            logic         o_phy_6_pipe_PclkChangeAck;
            logic [2:0]   o_phy_6_pipe_PCLKRate;
            logic [1:0]   o_phy_6_pipe_Width;
            logic         o_phy_6_pipe_PCLK;
            logic         o_phy_6_pipe_rxelecidle_disable;
            logic         o_phy_6_pipe_txcmnmode_disable;
            logic         o_phy_6_pipe_srisenable;
            logic         o_phy_6_pipe_RxStandby;
            logic         o_phy_6_pipe_RxTermination;
            logic [1:0]   o_phy_6_pipe_RxWidth;
            logic [7:0]   o_phy_6_pipe_M2P_MessageBus;
            logic         o_phy_6_pipe_rxbitslip_req;
            logic [4:0]   o_phy_6_pipe_rxbitslip_va;
            logic         i_phy_6_pipe_RxClk;
            logic         i_phy_6_pipe_RxValid;
            logic [39:0]  i_phy_6_pipe_RxData;
            logic         i_phy_6_pipe_RxElecIdle;
            logic [2:0]   i_phy_6_pipe_RxStatus;
            logic         i_phy_6_pipe_RxStandbyStatus;
            logic         i_phy_6_pipe_PhyStatus;
            logic         i_phy_6_pipe_PclkChangeOk;
            logic [7:0]   i_phy_6_pipe_P2M_MessageBus;
            logic         i_phy_6_pipe_RxBitSlip_Ack;
            logic         o_phy_7_pipe_TxDataValid;
            logic [39:0]  o_phy_7_pipe_TxData;
            logic         o_phy_7_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_7_pipe_TxElecIdle;
            logic [3:0]   o_phy_7_pipe_PowerDown;
            logic [2:0]   o_phy_7_pipe_Rate;
            logic         o_phy_7_pipe_PclkChangeAck;
            logic [2:0]   o_phy_7_pipe_PCLKRate;
            logic [1:0]   o_phy_7_pipe_Width;
            logic         o_phy_7_pipe_PCLK;
            logic         o_phy_7_pipe_rxelecidle_disable;
            logic         o_phy_7_pipe_txcmnmode_disable;
            logic         o_phy_7_pipe_srisenable;
            logic         o_phy_7_pipe_RxStandby;
            logic         o_phy_7_pipe_RxTermination;
            logic [1:0]   o_phy_7_pipe_RxWidth;
            logic [7:0]   o_phy_7_pipe_M2P_MessageBus;
            logic         o_phy_7_pipe_rxbitslip_req;
            logic [4:0]   o_phy_7_pipe_rxbitslip_va;
            logic         i_phy_7_pipe_RxClk;
            logic         i_phy_7_pipe_RxValid;
            logic [39:0]  i_phy_7_pipe_RxData;
            logic         i_phy_7_pipe_RxElecIdle;
            logic [2:0]   i_phy_7_pipe_RxStatus;
            logic         i_phy_7_pipe_RxStandbyStatus;
            logic         i_phy_7_pipe_PhyStatus;
            logic         i_phy_7_pipe_PclkChangeOk;
            logic [7:0]   i_phy_7_pipe_P2M_MessageBus;
            logic         i_phy_7_pipe_RxBitSlip_Ack;
            logic         o_phy_8_pipe_TxDataValid;
            logic [39:0]  o_phy_8_pipe_TxData;
            logic         o_phy_8_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_8_pipe_TxElecIdle;
            logic [3:0]   o_phy_8_pipe_PowerDown;
            logic [2:0]   o_phy_8_pipe_Rate;
            logic         o_phy_8_pipe_PclkChangeAck;
            logic [2:0]   o_phy_8_pipe_PCLKRate;
            logic [1:0]   o_phy_8_pipe_Width;
            logic         o_phy_8_pipe_PCLK;
            logic         o_phy_8_pipe_rxelecidle_disable;
            logic         o_phy_8_pipe_txcmnmode_disable;
            logic         o_phy_8_pipe_srisenable;
            logic         o_phy_8_pipe_RxStandby;
            logic         o_phy_8_pipe_RxTermination;
            logic [1:0]   o_phy_8_pipe_RxWidth;
            logic [7:0]   o_phy_8_pipe_M2P_MessageBus;
            logic         o_phy_8_pipe_rxbitslip_req;
            logic [4:0]   o_phy_8_pipe_rxbitslip_va;
            logic         i_phy_8_pipe_RxClk;
            logic         i_phy_8_pipe_RxValid;
            logic [39:0]  i_phy_8_pipe_RxData;
            logic         i_phy_8_pipe_RxElecIdle;
            logic [2:0]   i_phy_8_pipe_RxStatus;
            logic         i_phy_8_pipe_RxStandbyStatus;
            logic         i_phy_8_pipe_PhyStatus;
            logic         i_phy_8_pipe_PclkChangeOk;
            logic [7:0]   i_phy_8_pipe_P2M_MessageBus;
            logic         i_phy_8_pipe_RxBitSlip_Ack;
            logic         o_phy_9_pipe_TxDataValid;
            logic [39:0]  o_phy_9_pipe_TxData;
            logic         o_phy_9_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_9_pipe_TxElecIdle;
            logic [3:0]   o_phy_9_pipe_PowerDown;
            logic [2:0]   o_phy_9_pipe_Rate;
            logic         o_phy_9_pipe_PclkChangeAck;
            logic [2:0]   o_phy_9_pipe_PCLKRate;
            logic [1:0]   o_phy_9_pipe_Width;
            logic         o_phy_9_pipe_PCLK;
            logic         o_phy_9_pipe_rxelecidle_disable;
            logic         o_phy_9_pipe_txcmnmode_disable;
            logic         o_phy_9_pipe_srisenable;
            logic         o_phy_9_pipe_RxStandby;
            logic         o_phy_9_pipe_RxTermination;
            logic [1:0]   o_phy_9_pipe_RxWidth;
            logic [7:0]   o_phy_9_pipe_M2P_MessageBus;
            logic         o_phy_9_pipe_rxbitslip_req;
            logic [4:0]   o_phy_9_pipe_rxbitslip_va;
            logic         i_phy_9_pipe_RxClk;
            logic         i_phy_9_pipe_RxValid;
            logic [39:0]  i_phy_9_pipe_RxData;
            logic         i_phy_9_pipe_RxElecIdle;
            logic [2:0]   i_phy_9_pipe_RxStatus;
            logic         i_phy_9_pipe_RxStandbyStatus;
            logic         i_phy_9_pipe_PhyStatus;
            logic         i_phy_9_pipe_PclkChangeOk;
            logic [7:0]   i_phy_9_pipe_P2M_MessageBus;
            logic         i_phy_9_pipe_RxBitSlip_Ack;
            logic         o_phy_10_pipe_TxDataValid;
            logic [39:0]  o_phy_10_pipe_TxData;
            logic         o_phy_10_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_10_pipe_TxElecIdle;
            logic [3:0]   o_phy_10_pipe_PowerDown;
            logic [2:0]   o_phy_10_pipe_Rate;
            logic         o_phy_10_pipe_PclkChangeAck;
            logic [2:0]   o_phy_10_pipe_PCLKRate;
            logic [1:0]   o_phy_10_pipe_Width;
            logic         o_phy_10_pipe_PCLK;
            logic         o_phy_10_pipe_rxelecidle_disable;
            logic         o_phy_10_pipe_txcmnmode_disable;
            logic         o_phy_10_pipe_srisenable;
            logic         o_phy_10_pipe_RxStandby;
            logic         o_phy_10_pipe_RxTermination;
            logic [1:0]   o_phy_10_pipe_RxWidth;
            logic [7:0]   o_phy_10_pipe_M2P_MessageBus;
            logic         o_phy_10_pipe_rxbitslip_req;
            logic [4:0]   o_phy_10_pipe_rxbitslip_va;
            logic         i_phy_10_pipe_RxClk;
            logic         i_phy_10_pipe_RxValid;
            logic [39:0]  i_phy_10_pipe_RxData;
            logic         i_phy_10_pipe_RxElecIdle;
            logic [2:0]   i_phy_10_pipe_RxStatus;
            logic         i_phy_10_pipe_RxStandbyStatus;
            logic         i_phy_10_pipe_PhyStatus;
            logic         i_phy_10_pipe_PclkChangeOk;
            logic [7:0]   i_phy_10_pipe_P2M_MessageBus;
            logic         i_phy_10_pipe_RxBitSlip_Ack;
            logic         o_phy_11_pipe_TxDataValid;
            logic [39:0]  o_phy_11_pipe_TxData;
            logic         o_phy_11_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_11_pipe_TxElecIdle;
            logic [3:0]   o_phy_11_pipe_PowerDown;
            logic [2:0]   o_phy_11_pipe_Rate;
            logic         o_phy_11_pipe_PclkChangeAck;
            logic [2:0]   o_phy_11_pipe_PCLKRate;
            logic [1:0]   o_phy_11_pipe_Width;
            logic         o_phy_11_pipe_PCLK;
            logic         o_phy_11_pipe_rxelecidle_disable;
            logic         o_phy_11_pipe_txcmnmode_disable;
            logic         o_phy_11_pipe_srisenable;
            logic         o_phy_11_pipe_RxStandby;
            logic         o_phy_11_pipe_RxTermination;
            logic [1:0]   o_phy_11_pipe_RxWidth;
            logic [7:0]   o_phy_11_pipe_M2P_MessageBus;
            logic         o_phy_11_pipe_rxbitslip_req;
            logic [4:0]   o_phy_11_pipe_rxbitslip_va;
            logic         i_phy_11_pipe_RxClk;
            logic         i_phy_11_pipe_RxValid;
            logic [39:0]  i_phy_11_pipe_RxData;
            logic         i_phy_11_pipe_RxElecIdle;
            logic [2:0]   i_phy_11_pipe_RxStatus;
            logic         i_phy_11_pipe_RxStandbyStatus;
            logic         i_phy_11_pipe_PhyStatus;
            logic         i_phy_11_pipe_PclkChangeOk;
            logic [7:0]   i_phy_11_pipe_P2M_MessageBus;
            logic         i_phy_11_pipe_RxBitSlip_Ack;
            logic         o_phy_12_pipe_TxDataValid;
            logic [39:0]  o_phy_12_pipe_TxData;
            logic         o_phy_12_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_12_pipe_TxElecIdle;
            logic [3:0]   o_phy_12_pipe_PowerDown;
            logic [2:0]   o_phy_12_pipe_Rate;
            logic         o_phy_12_pipe_PclkChangeAck;
            logic [2:0]   o_phy_12_pipe_PCLKRate;
            logic [1:0]   o_phy_12_pipe_Width;
            logic         o_phy_12_pipe_PCLK;
            logic         o_phy_12_pipe_rxelecidle_disable;
            logic         o_phy_12_pipe_txcmnmode_disable;
            logic         o_phy_12_pipe_srisenable;
            logic         o_phy_12_pipe_RxStandby;
            logic         o_phy_12_pipe_RxTermination;
            logic [1:0]   o_phy_12_pipe_RxWidth;
            logic [7:0]   o_phy_12_pipe_M2P_MessageBus;
            logic         o_phy_12_pipe_rxbitslip_req;
            logic [4:0]   o_phy_12_pipe_rxbitslip_va;
            logic         i_phy_12_pipe_RxClk;
            logic         i_phy_12_pipe_RxValid;
            logic [39:0]  i_phy_12_pipe_RxData;
            logic         i_phy_12_pipe_RxElecIdle;
            logic [2:0]   i_phy_12_pipe_RxStatus;
            logic         i_phy_12_pipe_RxStandbyStatus;
            logic         i_phy_12_pipe_PhyStatus;
            logic         i_phy_12_pipe_PclkChangeOk;
            logic [7:0]   i_phy_12_pipe_P2M_MessageBus;
            logic         i_phy_12_pipe_RxBitSlip_Ack;
            logic         o_phy_13_pipe_TxDataValid;
            logic [39:0]  o_phy_13_pipe_TxData;
            logic         o_phy_13_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_13_pipe_TxElecIdle;
            logic [3:0]   o_phy_13_pipe_PowerDown;
            logic [2:0]   o_phy_13_pipe_Rate;
            logic         o_phy_13_pipe_PclkChangeAck;
            logic [2:0]   o_phy_13_pipe_PCLKRate;
            logic [1:0]   o_phy_13_pipe_Width;
            logic         o_phy_13_pipe_PCLK;
            logic         o_phy_13_pipe_rxelecidle_disable;
            logic         o_phy_13_pipe_txcmnmode_disable;
            logic         o_phy_13_pipe_srisenable;
            logic         o_phy_13_pipe_RxStandby;
            logic         o_phy_13_pipe_RxTermination;
            logic [1:0]   o_phy_13_pipe_RxWidth;
            logic [7:0]   o_phy_13_pipe_M2P_MessageBus;
            logic         o_phy_13_pipe_rxbitslip_req;
            logic [4:0]   o_phy_13_pipe_rxbitslip_va;
            logic         i_phy_13_pipe_RxClk;
            logic         i_phy_13_pipe_RxValid;
            logic [39:0]  i_phy_13_pipe_RxData;
            logic         i_phy_13_pipe_RxElecIdle;
            logic [2:0]   i_phy_13_pipe_RxStatus;
            logic         i_phy_13_pipe_RxStandbyStatus;
            logic         i_phy_13_pipe_PhyStatus;
            logic         i_phy_13_pipe_PclkChangeOk;
            logic [7:0]   i_phy_13_pipe_P2M_MessageBus;
            logic         i_phy_13_pipe_RxBitSlip_Ack;
            logic         o_phy_14_pipe_TxDataValid;
            logic [39:0]  o_phy_14_pipe_TxData;
            logic         o_phy_14_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_14_pipe_TxElecIdle;
            logic [3:0]   o_phy_14_pipe_PowerDown;
            logic [2:0]   o_phy_14_pipe_Rate;
            logic         o_phy_14_pipe_PclkChangeAck;
            logic [2:0]   o_phy_14_pipe_PCLKRate;
            logic [1:0]   o_phy_14_pipe_Width;
            logic         o_phy_14_pipe_PCLK;
            logic         o_phy_14_pipe_rxelecidle_disable;
            logic         o_phy_14_pipe_txcmnmode_disable;
            logic         o_phy_14_pipe_srisenable;
            logic         o_phy_14_pipe_RxStandby;
            logic         o_phy_14_pipe_RxTermination;
            logic [1:0]   o_phy_14_pipe_RxWidth;
            logic [7:0]   o_phy_14_pipe_M2P_MessageBus;
            logic         o_phy_14_pipe_rxbitslip_req;
            logic [4:0]   o_phy_14_pipe_rxbitslip_va;
            logic         i_phy_14_pipe_RxClk;
            logic         i_phy_14_pipe_RxValid;
            logic [39:0]  i_phy_14_pipe_RxData;
            logic         i_phy_14_pipe_RxElecIdle;
            logic [2:0]   i_phy_14_pipe_RxStatus;
            logic         i_phy_14_pipe_RxStandbyStatus;
            logic         i_phy_14_pipe_PhyStatus;
            logic         i_phy_14_pipe_PclkChangeOk;
            logic [7:0]   i_phy_14_pipe_P2M_MessageBus;
            logic         i_phy_14_pipe_RxBitSlip_Ack;
            logic         o_phy_15_pipe_TxDataValid;
            logic [39:0]  o_phy_15_pipe_TxData;
            logic         o_phy_15_pipe_TxDetRxLpbk;
            logic [3:0]   o_phy_15_pipe_TxElecIdle;
            logic [3:0]   o_phy_15_pipe_PowerDown;
            logic [2:0]   o_phy_15_pipe_Rate;
            logic         o_phy_15_pipe_PclkChangeAck;
            logic [2:0]   o_phy_15_pipe_PCLKRate;
            logic [1:0]   o_phy_15_pipe_Width;
            logic         o_phy_15_pipe_PCLK;
            logic         o_phy_15_pipe_rxelecidle_disable;
            logic         o_phy_15_pipe_txcmnmode_disable;
            logic         o_phy_15_pipe_srisenable;
            logic         o_phy_15_pipe_RxStandby;
            logic         o_phy_15_pipe_RxTermination;
            logic [1:0]   o_phy_15_pipe_RxWidth;
            logic [7:0]   o_phy_15_pipe_M2P_MessageBus;
            logic         o_phy_15_pipe_rxbitslip_req;
            logic [4:0]   o_phy_15_pipe_rxbitslip_va;
            logic         i_phy_15_pipe_RxClk;
            logic         i_phy_15_pipe_RxValid;
            logic [39:0]  i_phy_15_pipe_RxData;
            logic         i_phy_15_pipe_RxElecIdle;
            logic [2:0]   i_phy_15_pipe_RxStatus;
            logic         i_phy_15_pipe_RxStandbyStatus;
            logic         i_phy_15_pipe_PhyStatus;
            logic         i_phy_15_pipe_PclkChangeOk;
            logic [7:0]   i_phy_15_pipe_P2M_MessageBus;
            logic         i_phy_15_pipe_RxBitSlip_Ack;
        `endif
        //---------------------------------------------------------------------------
        // CXL_RTL FAST Initialize
        //---------------------------------------------------------------------------

        //--------------------------------------
        // Declarations
        //--------------------------------------
        logic        reset_mst;
        logic        tb_clk;
        logic        tb_clk_62_5mhz;
        logic        tb_clk_125mhz;
        logic        tb_clk_250mhz;
        logic        tb_clk_800mhz;
        logic        tb_clk_700mhz;
        logic        tb_clk_1G;
        logic        tb_clk_1600Mhz;
        logic        tb_clk_2G;
        logic        pll_pld_clk;
        logic [31:0] wdata;
        `ifdef TB_DTL_MODE
           bit          start_save;  // For DTL
        `endif

        //--------------------------------------
        // CXL IP Clk definition
        //--------------------------------------
        initial begin
            tb_clk = '0;
            tb_clk_62_5mhz = '0;
            tb_clk_250mhz = '0;
            tb_clk_800mhz = '0;
            tb_clk_700mhz = '0;
            tb_clk_1G = '0;
            tb_clk_1600Mhz = '0;
            tb_clk_2G = '0;

            reset_mst = '1;
            #110ns;
            reset_mst = '0;          
        end

        always #250ps tb_clk_2G = ~tb_clk_2G;
        assign wire_clk_2G = tb_clk_2G;
        always #5ns tb_clk = ~tb_clk;
        always #8ns tb_clk_62_5mhz = ~tb_clk_62_5mhz; // Change to cru_if later
        always #4ns tb_clk_125mhz = ~tb_clk_125mhz;
        always #2ns tb_clk_250mhz = ~tb_clk_250mhz;
        always #625ps tb_clk_800mhz = ~tb_clk_800mhz;
        always #649ps tb_clk_700mhz = ~tb_clk_700mhz;
        always #500ps tb_clk_1G = ~tb_clk_1G;
        always #312.5ps tb_clk_1600Mhz = ~tb_clk_1600Mhz;
        assign wire_clk_1G = tb_clk_1G;
        assign pll_pld_clk = tb_clk_1G;

            //---------------------------------------------------------------------------
           //RTILE and Fabric CLK/Reset connection
           //---------------------------------------------------------------------------
           always begin : CLK_GEN0
               refclk0 = 0;
               forever #5ns refclk0 = ~refclk0;
           end : CLK_GEN0

           always begin : CLK_GEN1
               refclk1 = 0;
               forever #5ns refclk1 = ~refclk1;
           end : CLK_GEN1

           always begin : CLK_GEN4
               refclk4 = 0;
               forever #5ns refclk4 = ~refclk4;
           end : CLK_GEN4
    
           //---------------------------------------------------------------------------
           //Reset definition 
           //---------------------------------------------------------------------------
           initial begin : RESET_DEFN
               resetn = 'h0;
               #10us;
               resetn = 'h1;
           end : RESET_DEFN
    
           //---------------------------------------------------------------------------
           //Connect CXL Signals
           //---------------------------------------------------------------------------
           assign cxl_rx_n = tx_datan; 
           assign cxl_rx_p = tx_data; 
           assign rx_datan = cxl_tx_n;
           assign rx_data  = cxl_tx_p;

        // --------------------------------------
        //PIPE mode connections
        // --------------------------------------
`ifdef CXL_PIPE_MODE_8x2
            assign apci_top.ep_pif0[0].SRISEnable         = o_phy_0_pipe_srisenable               ;
            assign apci_top.ep_pif0[1].SRISEnable         = o_phy_1_pipe_srisenable               ;
            assign apci_top.ep_pif0[2].SRISEnable         = o_phy_2_pipe_srisenable               ;
            assign apci_top.ep_pif0[3].SRISEnable         = o_phy_3_pipe_srisenable               ;
            assign apci_top.ep_pif0[4].SRISEnable         = o_phy_4_pipe_srisenable               ;
            assign apci_top.ep_pif0[5].SRISEnable         = o_phy_5_pipe_srisenable               ;
            assign apci_top.ep_pif0[6].SRISEnable         = o_phy_6_pipe_srisenable               ;
            assign apci_top.ep_pif0[7].SRISEnable         = o_phy_7_pipe_srisenable               ;
            assign apci_top.ep_pif1[0].SRISEnable         = o_phy_8_pipe_srisenable               ;
            assign apci_top.ep_pif1[1].SRISEnable         = o_phy_9_pipe_srisenable               ;
            assign apci_top.ep_pif1[2].SRISEnable        = o_phy_10_pipe_srisenable              ;
            assign apci_top.ep_pif1[3].SRISEnable        = o_phy_11_pipe_srisenable              ;
            assign apci_top.ep_pif1[4].SRISEnable        = o_phy_12_pipe_srisenable              ;
            assign apci_top.ep_pif1[5].SRISEnable        = o_phy_13_pipe_srisenable              ;
            assign apci_top.ep_pif1[6].SRISEnable        = o_phy_14_pipe_srisenable              ;
            assign apci_top.ep_pif1[7].SRISEnable        = o_phy_15_pipe_srisenable              ;
            assign apci_top.ep_pif0[0].M2P_MessageBus     = o_phy_0_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[1].M2P_MessageBus     = o_phy_1_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[2].M2P_MessageBus     = o_phy_2_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[3].M2P_MessageBus     = o_phy_3_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[4].M2P_MessageBus     = o_phy_4_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[5].M2P_MessageBus     = o_phy_5_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[6].M2P_MessageBus     = o_phy_6_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[7].M2P_MessageBus     = o_phy_7_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[0].M2P_MessageBus     = o_phy_8_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[1].M2P_MessageBus     = o_phy_9_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[2].M2P_MessageBus    = o_phy_10_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[3].M2P_MessageBus    = o_phy_11_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[4].M2P_MessageBus    = o_phy_12_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[5].M2P_MessageBus    = o_phy_13_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[6].M2P_MessageBus    = o_phy_14_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[7].M2P_MessageBus    = o_phy_15_pipe_M2P_MessageBus          ;
            assign i_phy_0_pipe_P2M_MessageBus             = apci_top.ep_pif0[0].P2M_MessageBus   ;
            assign i_phy_1_pipe_P2M_MessageBus             = apci_top.ep_pif0[1].P2M_MessageBus   ;
            assign i_phy_2_pipe_P2M_MessageBus             = apci_top.ep_pif0[2].P2M_MessageBus   ;
            assign i_phy_3_pipe_P2M_MessageBus             = apci_top.ep_pif0[3].P2M_MessageBus   ;
            assign i_phy_4_pipe_P2M_MessageBus             = apci_top.ep_pif0[4].P2M_MessageBus   ;
            assign i_phy_5_pipe_P2M_MessageBus             = apci_top.ep_pif0[5].P2M_MessageBus   ;
            assign i_phy_6_pipe_P2M_MessageBus             = apci_top.ep_pif0[6].P2M_MessageBus   ;
            assign i_phy_7_pipe_P2M_MessageBus             = apci_top.ep_pif0[7].P2M_MessageBus   ;
            assign i_phy_8_pipe_P2M_MessageBus             = apci_top.ep_pif1[0].P2M_MessageBus   ;
            assign i_phy_9_pipe_P2M_MessageBus             = apci_top.ep_pif1[1].P2M_MessageBus   ;
            assign i_phy_10_pipe_P2M_MessageBus            = apci_top.ep_pif1[2].P2M_MessageBus  ;
            assign i_phy_11_pipe_P2M_MessageBus            = apci_top.ep_pif1[3].P2M_MessageBus  ;
            assign i_phy_12_pipe_P2M_MessageBus            = apci_top.ep_pif1[4].P2M_MessageBus  ;
            assign i_phy_13_pipe_P2M_MessageBus            = apci_top.ep_pif1[5].P2M_MessageBus  ;
            assign i_phy_14_pipe_P2M_MessageBus            = apci_top.ep_pif1[6].P2M_MessageBus  ;
            assign i_phy_15_pipe_P2M_MessageBus            = apci_top.ep_pif1[7].P2M_MessageBus  ;
            assign apci_top.ep_pif0[0].RxEIDetectDisable  = o_phy_0_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[1].RxEIDetectDisable  = o_phy_1_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[2].RxEIDetectDisable  = o_phy_2_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[3].RxEIDetectDisable  = o_phy_3_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[4].RxEIDetectDisable  = o_phy_4_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[5].RxEIDetectDisable  = o_phy_5_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[6].RxEIDetectDisable  = o_phy_6_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[7].RxEIDetectDisable  = o_phy_7_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[0].RxEIDetectDisable  = o_phy_8_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[1].RxEIDetectDisable  = o_phy_9_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[2].RxEIDetectDisable = o_phy_10_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[3].RxEIDetectDisable = o_phy_11_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[4].RxEIDetectDisable = o_phy_12_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[5].RxEIDetectDisable = o_phy_13_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[6].RxEIDetectDisable = o_phy_14_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[7].RxEIDetectDisable = o_phy_15_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif0[0].Width              = o_phy_0_pipe_Width                    ;
            assign apci_top.ep_pif0[1].Width              = o_phy_1_pipe_Width                    ;
            assign apci_top.ep_pif0[2].Width              = o_phy_2_pipe_Width                    ;
            assign apci_top.ep_pif0[3].Width              = o_phy_3_pipe_Width                    ;
            assign apci_top.ep_pif0[4].Width              = o_phy_4_pipe_Width                    ;
            assign apci_top.ep_pif0[5].Width              = o_phy_5_pipe_Width                    ;
            assign apci_top.ep_pif0[6].Width              = o_phy_6_pipe_Width                    ;
            assign apci_top.ep_pif0[7].Width              = o_phy_7_pipe_Width                    ;
            assign apci_top.ep_pif1[0].Width              = o_phy_8_pipe_Width                    ;
            assign apci_top.ep_pif1[1].Width              = o_phy_9_pipe_Width                    ;
            assign apci_top.ep_pif1[2].Width             = o_phy_10_pipe_Width                   ;
            assign apci_top.ep_pif1[3].Width             = o_phy_11_pipe_Width                   ;
            assign apci_top.ep_pif1[4].Width             = o_phy_12_pipe_Width                   ;
            assign apci_top.ep_pif1[5].Width             = o_phy_13_pipe_Width                   ;
            assign apci_top.ep_pif1[6].Width             = o_phy_14_pipe_Width                   ;
            assign apci_top.ep_pif1[7].Width             = o_phy_15_pipe_Width                   ;
            assign apci_top.ep_pif0[0].PclkRate           = o_phy_0_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[1].PclkRate           = o_phy_1_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[2].PclkRate           = o_phy_2_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[3].PclkRate           = o_phy_3_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[4].PclkRate           = o_phy_4_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[5].PclkRate           = o_phy_5_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[6].PclkRate           = o_phy_6_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[7].PclkRate           = o_phy_7_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[0].PclkRate           = o_phy_8_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[1].PclkRate           = o_phy_9_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[2].PclkRate          = o_phy_10_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[3].PclkRate          = o_phy_11_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[4].PclkRate          = o_phy_12_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[5].PclkRate          = o_phy_13_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[6].PclkRate          = o_phy_14_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[7].PclkRate          = o_phy_15_pipe_PCLKRate                ;
            assign apci_top.ep_pif0[0].Pclk               = o_phy_0_pipe_PCLK                     ;
            assign apci_top.ep_pif0[1].Pclk               = o_phy_1_pipe_PCLK                     ;
            assign apci_top.ep_pif0[2].Pclk               = o_phy_2_pipe_PCLK                     ;
            assign apci_top.ep_pif0[3].Pclk               = o_phy_3_pipe_PCLK                     ;
            assign apci_top.ep_pif0[4].Pclk               = o_phy_4_pipe_PCLK                     ;
            assign apci_top.ep_pif0[5].Pclk               = o_phy_5_pipe_PCLK                     ;
            assign apci_top.ep_pif0[6].Pclk               = o_phy_6_pipe_PCLK                     ;
            assign apci_top.ep_pif0[7].Pclk               = o_phy_7_pipe_PCLK                     ;
            assign apci_top.ep_pif1[0].Pclk               = o_phy_8_pipe_PCLK                     ;
            assign apci_top.ep_pif1[1].Pclk               = o_phy_9_pipe_PCLK                     ;
            assign apci_top.ep_pif1[2].Pclk              = o_phy_10_pipe_PCLK                    ;
            assign apci_top.ep_pif1[3].Pclk              = o_phy_11_pipe_PCLK                    ;
            assign apci_top.ep_pif1[4].Pclk              = o_phy_12_pipe_PCLK                    ;
            assign apci_top.ep_pif1[5].Pclk              = o_phy_13_pipe_PCLK                    ;
            assign apci_top.ep_pif1[6].Pclk              = o_phy_14_pipe_PCLK                    ;
            assign apci_top.ep_pif1[7].Pclk              = o_phy_15_pipe_PCLK                    ;
            assign apci_top.ep_pif0[0].RxStandby          = o_phy_0_pipe_RxStandby                ;
            assign apci_top.ep_pif0[1].RxStandby          = o_phy_1_pipe_RxStandby                ;
            assign apci_top.ep_pif0[2].RxStandby          = o_phy_2_pipe_RxStandby                ;
            assign apci_top.ep_pif0[3].RxStandby          = o_phy_3_pipe_RxStandby                ;
            assign apci_top.ep_pif0[4].RxStandby          = o_phy_4_pipe_RxStandby                ;
            assign apci_top.ep_pif0[5].RxStandby          = o_phy_5_pipe_RxStandby                ;
            assign apci_top.ep_pif0[6].RxStandby          = o_phy_6_pipe_RxStandby                ;
            assign apci_top.ep_pif0[7].RxStandby          = o_phy_7_pipe_RxStandby                ;
            assign apci_top.ep_pif1[0].RxStandby          = o_phy_8_pipe_RxStandby                ;
            assign apci_top.ep_pif1[1].RxStandby          = o_phy_9_pipe_RxStandby                ;
            assign apci_top.ep_pif1[2].RxStandby         = o_phy_10_pipe_RxStandby               ;
            assign apci_top.ep_pif1[3].RxStandby         = o_phy_11_pipe_RxStandby               ;
            assign apci_top.ep_pif1[4].RxStandby         = o_phy_12_pipe_RxStandby               ;
            assign apci_top.ep_pif1[5].RxStandby         = o_phy_13_pipe_RxStandby               ;
            assign apci_top.ep_pif1[6].RxStandby         = o_phy_14_pipe_RxStandby               ;
            assign apci_top.ep_pif1[7].RxStandby         = o_phy_15_pipe_RxStandby               ;
            assign apci_top.ep_pif0[0].RxTermination      = o_phy_0_pipe_RxTermination            ;
            assign apci_top.ep_pif0[1].RxTermination      = o_phy_1_pipe_RxTermination            ;
            assign apci_top.ep_pif0[2].RxTermination      = o_phy_2_pipe_RxTermination            ;
            assign apci_top.ep_pif0[3].RxTermination      = o_phy_3_pipe_RxTermination            ;
            assign apci_top.ep_pif0[4].RxTermination      = o_phy_4_pipe_RxTermination            ;
            assign apci_top.ep_pif0[5].RxTermination      = o_phy_5_pipe_RxTermination            ;
            assign apci_top.ep_pif0[6].RxTermination      = o_phy_6_pipe_RxTermination            ;
            assign apci_top.ep_pif0[7].RxTermination      = o_phy_7_pipe_RxTermination            ;
            assign apci_top.ep_pif1[0].RxTermination      = o_phy_8_pipe_RxTermination            ;
            assign apci_top.ep_pif1[1].RxTermination      = o_phy_9_pipe_RxTermination            ;
            assign apci_top.ep_pif1[2].RxTermination     = o_phy_10_pipe_RxTermination           ;
            assign apci_top.ep_pif1[3].RxTermination     = o_phy_11_pipe_RxTermination           ;
            assign apci_top.ep_pif1[4].RxTermination     = o_phy_12_pipe_RxTermination           ;
            assign apci_top.ep_pif1[5].RxTermination     = o_phy_13_pipe_RxTermination           ;
            assign apci_top.ep_pif1[6].RxTermination     = o_phy_14_pipe_RxTermination           ;
            assign apci_top.ep_pif1[7].RxTermination     = o_phy_15_pipe_RxTermination           ;
            assign i_phy_0_pipe_RxStandbyStatus            = apci_top.ep_pif0[0].RxStandbyStatus  ;
            assign i_phy_1_pipe_RxStandbyStatus            = apci_top.ep_pif0[1].RxStandbyStatus  ;
            assign i_phy_2_pipe_RxStandbyStatus            = apci_top.ep_pif0[2].RxStandbyStatus  ;
            assign i_phy_3_pipe_RxStandbyStatus            = apci_top.ep_pif0[3].RxStandbyStatus  ;
            assign i_phy_4_pipe_RxStandbyStatus            = apci_top.ep_pif0[4].RxStandbyStatus  ;
            assign i_phy_5_pipe_RxStandbyStatus            = apci_top.ep_pif0[5].RxStandbyStatus  ;
            assign i_phy_6_pipe_RxStandbyStatus            = apci_top.ep_pif0[6].RxStandbyStatus  ;
            assign i_phy_7_pipe_RxStandbyStatus            = apci_top.ep_pif0[7].RxStandbyStatus  ;
            assign i_phy_8_pipe_RxStandbyStatus            = apci_top.ep_pif1[0].RxStandbyStatus  ;
            assign i_phy_9_pipe_RxStandbyStatus            = apci_top.ep_pif1[1].RxStandbyStatus  ;
            assign i_phy_10_pipe_RxStandbyStatus           = apci_top.ep_pif1[2].RxStandbyStatus ;
            assign i_phy_11_pipe_RxStandbyStatus           = apci_top.ep_pif1[3].RxStandbyStatus ;
            assign i_phy_12_pipe_RxStandbyStatus           = apci_top.ep_pif1[4].RxStandbyStatus ;
            assign i_phy_13_pipe_RxStandbyStatus           = apci_top.ep_pif1[5].RxStandbyStatus ;
            assign i_phy_14_pipe_RxStandbyStatus           = apci_top.ep_pif1[6].RxStandbyStatus ;
            assign i_phy_15_pipe_RxStandbyStatus           = apci_top.ep_pif1[7].RxStandbyStatus ;
            assign i_phy_0_pipe_PclkChangeOk               = apci_top.ep_pif0[0].PclkChangeOk     ;
            assign i_phy_1_pipe_PclkChangeOk               = apci_top.ep_pif0[1].PclkChangeOk     ;
            assign i_phy_2_pipe_PclkChangeOk               = apci_top.ep_pif0[2].PclkChangeOk     ;
            assign i_phy_3_pipe_PclkChangeOk               = apci_top.ep_pif0[3].PclkChangeOk     ;
            assign i_phy_4_pipe_PclkChangeOk               = apci_top.ep_pif0[4].PclkChangeOk     ;
            assign i_phy_5_pipe_PclkChangeOk               = apci_top.ep_pif0[5].PclkChangeOk     ;
            assign i_phy_6_pipe_PclkChangeOk               = apci_top.ep_pif0[6].PclkChangeOk     ;
            assign i_phy_7_pipe_PclkChangeOk               = apci_top.ep_pif0[7].PclkChangeOk     ;
            assign i_phy_8_pipe_PclkChangeOk               = apci_top.ep_pif1[0].PclkChangeOk     ;
            assign i_phy_9_pipe_PclkChangeOk               = apci_top.ep_pif1[1].PclkChangeOk     ;
            assign i_phy_10_pipe_PclkChangeOk              = apci_top.ep_pif1[2].PclkChangeOk    ;
            assign i_phy_11_pipe_PclkChangeOk              = apci_top.ep_pif1[3].PclkChangeOk    ;
            assign i_phy_12_pipe_PclkChangeOk              = apci_top.ep_pif1[4].PclkChangeOk    ;
            assign i_phy_13_pipe_PclkChangeOk              = apci_top.ep_pif1[5].PclkChangeOk    ;
            assign i_phy_14_pipe_PclkChangeOk              = apci_top.ep_pif1[6].PclkChangeOk    ;
            assign i_phy_15_pipe_PclkChangeOk              = apci_top.ep_pif1[7].PclkChangeOk    ;
            assign apci_top.ep_pif0[0].PclkChangeAck      = o_phy_0_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[1].PclkChangeAck      = o_phy_1_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[2].PclkChangeAck      = o_phy_2_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[3].PclkChangeAck      = o_phy_3_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[4].PclkChangeAck      = o_phy_4_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[5].PclkChangeAck      = o_phy_5_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[6].PclkChangeAck      = o_phy_6_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[7].PclkChangeAck      = o_phy_7_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[0].PclkChangeAck      = o_phy_8_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[1].PclkChangeAck      = o_phy_9_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[2].PclkChangeAck     = o_phy_10_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[3].PclkChangeAck     = o_phy_11_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[4].PclkChangeAck     = o_phy_12_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[5].PclkChangeAck     = o_phy_13_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[6].PclkChangeAck     = o_phy_14_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[7].PclkChangeAck     = o_phy_15_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif0[0].TxElecIdle         = o_phy_0_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[1].TxElecIdle         = o_phy_1_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[2].TxElecIdle         = o_phy_2_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[3].TxElecIdle         = o_phy_3_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[4].TxElecIdle         = o_phy_4_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[5].TxElecIdle         = o_phy_5_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[6].TxElecIdle         = o_phy_6_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[7].TxElecIdle         = o_phy_7_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[0].TxElecIdle         = o_phy_8_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[1].TxElecIdle         = o_phy_9_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[2].TxElecIdle        = o_phy_10_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[3].TxElecIdle        = o_phy_11_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[4].TxElecIdle        = o_phy_12_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[5].TxElecIdle        = o_phy_13_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[6].TxElecIdle        = o_phy_14_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[7].TxElecIdle        = o_phy_15_pipe_TxElecIdle              ;
            assign apci_top.ep_pif0[0].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[1].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[2].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[3].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[4].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[5].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[6].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[7].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[0].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[1].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[2].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[3].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[4].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[5].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[6].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[7].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[0].PowerDown          = o_phy_0_pipe_PowerDown                ;
            assign apci_top.ep_pif0[1].PowerDown          = o_phy_1_pipe_PowerDown                ;
            assign apci_top.ep_pif0[2].PowerDown          = o_phy_2_pipe_PowerDown                ;
            assign apci_top.ep_pif0[3].PowerDown          = o_phy_3_pipe_PowerDown                ;
            assign apci_top.ep_pif0[4].PowerDown          = o_phy_4_pipe_PowerDown                ;
            assign apci_top.ep_pif0[5].PowerDown          = o_phy_5_pipe_PowerDown                ;
            assign apci_top.ep_pif0[6].PowerDown          = o_phy_6_pipe_PowerDown                ;
            assign apci_top.ep_pif0[7].PowerDown          = o_phy_7_pipe_PowerDown                ;
            assign apci_top.ep_pif1[0].PowerDown          = o_phy_8_pipe_PowerDown                ;
            assign apci_top.ep_pif1[1].PowerDown          = o_phy_9_pipe_PowerDown                ;
            assign apci_top.ep_pif1[2].PowerDown         = o_phy_10_pipe_PowerDown               ;
            assign apci_top.ep_pif1[3].PowerDown         = o_phy_11_pipe_PowerDown               ;
            assign apci_top.ep_pif1[4].PowerDown         = o_phy_12_pipe_PowerDown               ;
            assign apci_top.ep_pif1[5].PowerDown         = o_phy_13_pipe_PowerDown               ;
            assign apci_top.ep_pif1[6].PowerDown         = o_phy_14_pipe_PowerDown               ;
            assign apci_top.ep_pif1[7].PowerDown         = o_phy_15_pipe_PowerDown               ;
            assign apci_top.ep_pif0[0].TxDetectRx         = o_phy_0_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[1].TxDetectRx         = o_phy_1_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[2].TxDetectRx         = o_phy_2_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[3].TxDetectRx         = o_phy_3_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[4].TxDetectRx         = o_phy_4_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[5].TxDetectRx         = o_phy_5_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[6].TxDetectRx         = o_phy_6_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[7].TxDetectRx         = o_phy_7_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[0].TxDetectRx         = o_phy_8_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[1].TxDetectRx         = o_phy_9_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[2].TxDetectRx        = o_phy_10_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[3].TxDetectRx        = o_phy_11_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[4].TxDetectRx        = o_phy_12_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[5].TxDetectRx        = o_phy_13_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[6].TxDetectRx        = o_phy_14_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[7].TxDetectRx        = o_phy_15_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif0[0].Rate               = o_phy_0_pipe_Rate                     ;
            assign apci_top.ep_pif0[1].Rate               = o_phy_1_pipe_Rate                     ;
            assign apci_top.ep_pif0[2].Rate               = o_phy_2_pipe_Rate                     ;
            assign apci_top.ep_pif0[3].Rate               = o_phy_3_pipe_Rate                     ;
            assign apci_top.ep_pif0[4].Rate               = o_phy_4_pipe_Rate                     ;
            assign apci_top.ep_pif0[5].Rate               = o_phy_5_pipe_Rate                     ;
            assign apci_top.ep_pif0[6].Rate               = o_phy_6_pipe_Rate                     ;
            assign apci_top.ep_pif0[7].Rate               = o_phy_7_pipe_Rate                     ;
            assign apci_top.ep_pif1[0].Rate               = o_phy_8_pipe_Rate                     ;
            assign apci_top.ep_pif1[1].Rate               = o_phy_9_pipe_Rate                     ;
            assign apci_top.ep_pif1[2].Rate              = o_phy_10_pipe_Rate                    ;
            assign apci_top.ep_pif1[3].Rate              = o_phy_11_pipe_Rate                    ;
            assign apci_top.ep_pif1[4].Rate              = o_phy_12_pipe_Rate                    ;
            assign apci_top.ep_pif1[5].Rate              = o_phy_13_pipe_Rate                    ;
            assign apci_top.ep_pif1[6].Rate              = o_phy_14_pipe_Rate                    ;
            assign apci_top.ep_pif1[7].Rate              = o_phy_15_pipe_Rate                    ;
            assign i_phy_0_pipe_RxValid                    = apci_top.ep_pif0[0].RxValid          ;
            assign i_phy_1_pipe_RxValid                    = apci_top.ep_pif0[1].RxValid          ;
            assign i_phy_2_pipe_RxValid                    = apci_top.ep_pif0[2].RxValid          ;
            assign i_phy_3_pipe_RxValid                    = apci_top.ep_pif0[3].RxValid          ;
            assign i_phy_4_pipe_RxValid                    = apci_top.ep_pif0[4].RxValid          ;
            assign i_phy_5_pipe_RxValid                    = apci_top.ep_pif0[5].RxValid          ;
            assign i_phy_6_pipe_RxValid                    = apci_top.ep_pif0[6].RxValid          ;
            assign i_phy_7_pipe_RxValid                    = apci_top.ep_pif0[7].RxValid          ;
            assign i_phy_8_pipe_RxValid                    = apci_top.ep_pif1[0].RxValid          ;
            assign i_phy_9_pipe_RxValid                    = apci_top.ep_pif1[1].RxValid          ;
            assign i_phy_10_pipe_RxValid                   = apci_top.ep_pif1[2].RxValid         ;
            assign i_phy_11_pipe_RxValid                   = apci_top.ep_pif1[3].RxValid         ;
            assign i_phy_12_pipe_RxValid                   = apci_top.ep_pif1[4].RxValid         ;
            assign i_phy_13_pipe_RxValid                   = apci_top.ep_pif1[5].RxValid         ;
            assign i_phy_14_pipe_RxValid                   = apci_top.ep_pif1[6].RxValid         ;
            assign i_phy_15_pipe_RxValid                   = apci_top.ep_pif1[7].RxValid         ;
            assign i_phy_0_pipe_PhyStatus                  = apci_top.ep_pif0[0].PhyStatus        ;
            assign i_phy_1_pipe_PhyStatus                  = apci_top.ep_pif0[1].PhyStatus        ;
            assign i_phy_2_pipe_PhyStatus                  = apci_top.ep_pif0[2].PhyStatus        ;
            assign i_phy_3_pipe_PhyStatus                  = apci_top.ep_pif0[3].PhyStatus        ;
            assign i_phy_4_pipe_PhyStatus                  = apci_top.ep_pif0[4].PhyStatus        ;
            assign i_phy_5_pipe_PhyStatus                  = apci_top.ep_pif0[5].PhyStatus        ;
            assign i_phy_6_pipe_PhyStatus                  = apci_top.ep_pif0[6].PhyStatus        ;
            assign i_phy_7_pipe_PhyStatus                  = apci_top.ep_pif0[7].PhyStatus        ;
            assign i_phy_8_pipe_PhyStatus                  = apci_top.ep_pif1[0].PhyStatus        ;
            assign i_phy_9_pipe_PhyStatus                  = apci_top.ep_pif1[1].PhyStatus        ;
            assign i_phy_10_pipe_PhyStatus                 = apci_top.ep_pif1[2].PhyStatus       ;
            assign i_phy_11_pipe_PhyStatus                 = apci_top.ep_pif1[3].PhyStatus       ;
            assign i_phy_12_pipe_PhyStatus                 = apci_top.ep_pif1[4].PhyStatus       ;
            assign i_phy_13_pipe_PhyStatus                 = apci_top.ep_pif1[5].PhyStatus       ;
            assign i_phy_14_pipe_PhyStatus                 = apci_top.ep_pif1[6].PhyStatus       ;
            assign i_phy_15_pipe_PhyStatus                 = apci_top.ep_pif1[7].PhyStatus       ;
            assign i_phy_0_pipe_RxElecIdle                 = apci_top.ep_pif0[0].RxElecIdle       ;
            assign i_phy_1_pipe_RxElecIdle                 = apci_top.ep_pif0[1].RxElecIdle       ;
            assign i_phy_2_pipe_RxElecIdle                 = apci_top.ep_pif0[2].RxElecIdle       ;
            assign i_phy_3_pipe_RxElecIdle                 = apci_top.ep_pif0[3].RxElecIdle       ;
            assign i_phy_4_pipe_RxElecIdle                 = apci_top.ep_pif0[4].RxElecIdle       ;
            assign i_phy_5_pipe_RxElecIdle                 = apci_top.ep_pif0[5].RxElecIdle       ;
            assign i_phy_6_pipe_RxElecIdle                 = apci_top.ep_pif0[6].RxElecIdle       ;
            assign i_phy_7_pipe_RxElecIdle                 = apci_top.ep_pif0[7].RxElecIdle       ;
            assign i_phy_8_pipe_RxElecIdle                 = apci_top.ep_pif1[0].RxElecIdle       ;
            assign i_phy_9_pipe_RxElecIdle                 = apci_top.ep_pif1[1].RxElecIdle       ;
            assign i_phy_10_pipe_RxElecIdle                = apci_top.ep_pif1[2].RxElecIdle      ;
            assign i_phy_11_pipe_RxElecIdle                = apci_top.ep_pif1[3].RxElecIdle      ;
            assign i_phy_12_pipe_RxElecIdle                = apci_top.ep_pif1[4].RxElecIdle      ;
            assign i_phy_13_pipe_RxElecIdle                = apci_top.ep_pif1[5].RxElecIdle      ;
            assign i_phy_14_pipe_RxElecIdle                = apci_top.ep_pif1[6].RxElecIdle      ;
            assign i_phy_15_pipe_RxElecIdle                = apci_top.ep_pif1[7].RxElecIdle      ;
            assign i_phy_0_pipe_RxStatus                   = apci_top.ep_pif0[0].RxStatus         ;
            assign i_phy_1_pipe_RxStatus                   = apci_top.ep_pif0[1].RxStatus         ;
            assign i_phy_2_pipe_RxStatus                   = apci_top.ep_pif0[2].RxStatus         ;
            assign i_phy_3_pipe_RxStatus                   = apci_top.ep_pif0[3].RxStatus         ;
            assign i_phy_4_pipe_RxStatus                   = apci_top.ep_pif0[4].RxStatus         ;
            assign i_phy_5_pipe_RxStatus                   = apci_top.ep_pif0[5].RxStatus         ;
            assign i_phy_6_pipe_RxStatus                   = apci_top.ep_pif0[6].RxStatus         ;
            assign i_phy_7_pipe_RxStatus                   = apci_top.ep_pif0[7].RxStatus         ;
            assign i_phy_8_pipe_RxStatus                   = apci_top.ep_pif1[0].RxStatus         ;
            assign i_phy_9_pipe_RxStatus                   = apci_top.ep_pif1[1].RxStatus         ;
            assign i_phy_10_pipe_RxStatus                  = apci_top.ep_pif1[2].RxStatus        ;
            assign i_phy_11_pipe_RxStatus                  = apci_top.ep_pif1[3].RxStatus        ;
            assign i_phy_12_pipe_RxStatus                  = apci_top.ep_pif1[4].RxStatus        ;
            assign i_phy_13_pipe_RxStatus                  = apci_top.ep_pif1[5].RxStatus        ;
            assign i_phy_14_pipe_RxStatus                  = apci_top.ep_pif1[6].RxStatus        ;
            assign i_phy_15_pipe_RxStatus                  = apci_top.ep_pif1[7].RxStatus        ;
            assign i_phy_0_pipe_RxClk                      = apci_top.ep_pif0[0].RxCLK            ;
            assign i_phy_1_pipe_RxClk                      = apci_top.ep_pif0[1].RxCLK            ;
            assign i_phy_2_pipe_RxClk                      = apci_top.ep_pif0[2].RxCLK            ;
            assign i_phy_3_pipe_RxClk                      = apci_top.ep_pif0[3].RxCLK            ;
            assign i_phy_4_pipe_RxClk                      = apci_top.ep_pif0[4].RxCLK            ;
            assign i_phy_5_pipe_RxClk                      = apci_top.ep_pif0[5].RxCLK            ;
            assign i_phy_6_pipe_RxClk                      = apci_top.ep_pif0[6].RxCLK            ;
            assign i_phy_7_pipe_RxClk                      = apci_top.ep_pif0[7].RxCLK            ;
            assign i_phy_8_pipe_RxClk                      = apci_top.ep_pif1[0].RxCLK            ;
            assign i_phy_9_pipe_RxClk                      = apci_top.ep_pif1[1].RxCLK            ;
            assign i_phy_10_pipe_RxClk                     = apci_top.ep_pif1[2].RxCLK           ;
            assign i_phy_11_pipe_RxClk                     = apci_top.ep_pif1[3].RxCLK           ;
            assign i_phy_12_pipe_RxClk                     = apci_top.ep_pif1[4].RxCLK           ;
            assign i_phy_13_pipe_RxClk                     = apci_top.ep_pif1[5].RxCLK           ;
            assign i_phy_14_pipe_RxClk                     = apci_top.ep_pif1[6].RxCLK           ;
            assign i_phy_15_pipe_RxClk                     = apci_top.ep_pif1[7].RxCLK           ;
            assign apci_top.ep_pif0[0].RxWidth            = o_phy_0_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[1].RxWidth            = o_phy_1_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[2].RxWidth            = o_phy_2_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[3].RxWidth            = o_phy_3_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[4].RxWidth            = o_phy_4_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[5].RxWidth            = o_phy_5_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[6].RxWidth            = o_phy_6_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[7].RxWidth            = o_phy_7_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[0].RxWidth            = o_phy_8_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[1].RxWidth            = o_phy_9_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[2].RxWidth           = o_phy_10_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[3].RxWidth           = o_phy_11_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[4].RxWidth           = o_phy_12_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[5].RxWidth           = o_phy_13_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[6].RxWidth           = o_phy_14_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[7].RxWidth           = o_phy_15_pipe_RxWidth                 ;
            assign apci_top.ep_pif0[0].TxDataValid        = o_phy_0_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[1].TxDataValid        = o_phy_1_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[2].TxDataValid        = o_phy_2_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[3].TxDataValid        = o_phy_3_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[4].TxDataValid        = o_phy_4_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[5].TxDataValid        = o_phy_5_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[6].TxDataValid        = o_phy_6_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[7].TxDataValid        = o_phy_7_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[0].TxDataValid        = o_phy_8_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[1].TxDataValid        = o_phy_9_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[2].TxDataValid       = o_phy_10_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[3].TxDataValid       = o_phy_11_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[4].TxDataValid       = o_phy_12_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[5].TxDataValid       = o_phy_13_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[6].TxDataValid       = o_phy_14_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[7].TxDataValid       = o_phy_15_pipe_TxDataValid             ;

            assign {apci_top.ep_pif0[0].TxData9[0],apci_top.ep_pif0[0].TxDataK[0],apci_top.ep_pif0[0].TxData[7:0]}        = o_phy_0_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[0].TxData9[1],apci_top.ep_pif0[0].TxDataK[1],apci_top.ep_pif0[0].TxData[15:8]}       = o_phy_0_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[0].TxData9[2],apci_top.ep_pif0[0].TxDataK[2],apci_top.ep_pif0[0].TxData[23:16]}      = o_phy_0_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[0].TxData9[3],apci_top.ep_pif0[0].TxDataK[3],apci_top.ep_pif0[0].TxData[31:24]}      = o_phy_0_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[1].TxData9[0], apci_top.ep_pif0[1].TxDataK[0], apci_top.ep_pif0[1].TxData[7:0]}      = o_phy_1_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[1].TxData9[1], apci_top.ep_pif0[1].TxDataK[1], apci_top.ep_pif0[1].TxData[15:8]}     = o_phy_1_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[1].TxData9[2], apci_top.ep_pif0[1].TxDataK[2], apci_top.ep_pif0[1].TxData[23:16]}    = o_phy_1_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[1].TxData9[3], apci_top.ep_pif0[1].TxDataK[3], apci_top.ep_pif0[1].TxData[31:24]}    = o_phy_1_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[2].TxData9[0], apci_top.ep_pif0[2].TxDataK[0], apci_top.ep_pif0[2].TxData[7:0]}      = o_phy_2_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[2].TxData9[1], apci_top.ep_pif0[2].TxDataK[1], apci_top.ep_pif0[2].TxData[15:8]}     = o_phy_2_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[2].TxData9[2], apci_top.ep_pif0[2].TxDataK[2], apci_top.ep_pif0[2].TxData[23:16]}    = o_phy_2_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[2].TxData9[3], apci_top.ep_pif0[2].TxDataK[3], apci_top.ep_pif0[2].TxData[31:24]}    = o_phy_2_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[3].TxData9[0], apci_top.ep_pif0[3].TxDataK[0], apci_top.ep_pif0[3].TxData[7:0]}      = o_phy_3_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[3].TxData9[1], apci_top.ep_pif0[3].TxDataK[1], apci_top.ep_pif0[3].TxData[15:8]}     = o_phy_3_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[3].TxData9[2], apci_top.ep_pif0[3].TxDataK[2], apci_top.ep_pif0[3].TxData[23:16]}    = o_phy_3_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[3].TxData9[3], apci_top.ep_pif0[3].TxDataK[3], apci_top.ep_pif0[3].TxData[31:24]}    = o_phy_3_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[4].TxData9[0], apci_top.ep_pif0[4].TxDataK[0], apci_top.ep_pif0[4].TxData[7:0]}      = o_phy_4_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[4].TxData9[1], apci_top.ep_pif0[4].TxDataK[1], apci_top.ep_pif0[4].TxData[15:8]}     = o_phy_4_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[4].TxData9[2], apci_top.ep_pif0[4].TxDataK[2], apci_top.ep_pif0[4].TxData[23:16]}    = o_phy_4_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[4].TxData9[3], apci_top.ep_pif0[4].TxDataK[3], apci_top.ep_pif0[4].TxData[31:24]}    = o_phy_4_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[5].TxData9[0], apci_top.ep_pif0[5].TxDataK[0], apci_top.ep_pif0[5].TxData[7:0]}      = o_phy_5_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[5].TxData9[1], apci_top.ep_pif0[5].TxDataK[1], apci_top.ep_pif0[5].TxData[15:8]}     = o_phy_5_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[5].TxData9[2], apci_top.ep_pif0[5].TxDataK[2], apci_top.ep_pif0[5].TxData[23:16]}    = o_phy_5_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[5].TxData9[3], apci_top.ep_pif0[5].TxDataK[3], apci_top.ep_pif0[5].TxData[31:24]}    = o_phy_5_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[6].TxData9[0], apci_top.ep_pif0[6].TxDataK[0], apci_top.ep_pif0[6].TxData[7:0]}      = o_phy_6_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[6].TxData9[1], apci_top.ep_pif0[6].TxDataK[1], apci_top.ep_pif0[6].TxData[15:8]}     = o_phy_6_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[6].TxData9[2], apci_top.ep_pif0[6].TxDataK[2], apci_top.ep_pif0[6].TxData[23:16]}    = o_phy_6_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[6].TxData9[3], apci_top.ep_pif0[6].TxDataK[3], apci_top.ep_pif0[6].TxData[31:24]}    = o_phy_6_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[7].TxData9[0], apci_top.ep_pif0[7].TxDataK[0], apci_top.ep_pif0[7].TxData[7:0]}      = o_phy_7_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[7].TxData9[1], apci_top.ep_pif0[7].TxDataK[1], apci_top.ep_pif0[7].TxData[15:8]}     = o_phy_7_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[7].TxData9[2], apci_top.ep_pif0[7].TxDataK[2], apci_top.ep_pif0[7].TxData[23:16]}    = o_phy_7_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[7].TxData9[3], apci_top.ep_pif0[7].TxDataK[3], apci_top.ep_pif0[7].TxData[31:24]}    = o_phy_7_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[0].TxData9[0], apci_top.ep_pif1[0].TxDataK[0], apci_top.ep_pif1[0].TxData[7:0]}      = o_phy_8_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif1[0].TxData9[1], apci_top.ep_pif1[0].TxDataK[1], apci_top.ep_pif1[0].TxData[15:8]}     = o_phy_8_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif1[0].TxData9[2], apci_top.ep_pif1[0].TxDataK[2], apci_top.ep_pif1[0].TxData[23:16]}    = o_phy_8_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif1[0].TxData9[3], apci_top.ep_pif1[0].TxDataK[3], apci_top.ep_pif1[0].TxData[31:24]}    = o_phy_8_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[1].TxData9[0], apci_top.ep_pif1[1].TxDataK[0], apci_top.ep_pif1[1].TxData[7:0]}      = o_phy_9_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif1[1].TxData9[1], apci_top.ep_pif1[1].TxDataK[1], apci_top.ep_pif1[1].TxData[15:8]}     = o_phy_9_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif1[1].TxData9[2], apci_top.ep_pif1[1].TxDataK[2], apci_top.ep_pif1[1].TxData[23:16]}    = o_phy_9_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif1[1].TxData9[3], apci_top.ep_pif1[1].TxDataK[3], apci_top.ep_pif1[1].TxData[31:24]}    = o_phy_9_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[2].TxData9[0], apci_top.ep_pif1[2].TxDataK[0], apci_top.ep_pif1[2].TxData[7:0]}   = o_phy_10_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[2].TxData9[1], apci_top.ep_pif1[2].TxDataK[1], apci_top.ep_pif1[2].TxData[15:8]}  = o_phy_10_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[2].TxData9[2], apci_top.ep_pif1[2].TxDataK[2], apci_top.ep_pif1[2].TxData[23:16]} = o_phy_10_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[2].TxData9[3], apci_top.ep_pif1[2].TxDataK[3], apci_top.ep_pif1[2].TxData[31:24]} = o_phy_10_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[3].TxData9[0], apci_top.ep_pif1[3].TxDataK[0], apci_top.ep_pif1[3].TxData[7:0]}   = o_phy_11_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[3].TxData9[1], apci_top.ep_pif1[3].TxDataK[1], apci_top.ep_pif1[3].TxData[15:8]}  = o_phy_11_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[3].TxData9[2], apci_top.ep_pif1[3].TxDataK[2], apci_top.ep_pif1[3].TxData[23:16]} = o_phy_11_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[3].TxData9[3], apci_top.ep_pif1[3].TxDataK[3], apci_top.ep_pif1[3].TxData[31:24]} = o_phy_11_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[4].TxData9[0], apci_top.ep_pif1[4].TxDataK[0], apci_top.ep_pif1[4].TxData[7:0]}   = o_phy_12_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[4].TxData9[1], apci_top.ep_pif1[4].TxDataK[1], apci_top.ep_pif1[4].TxData[15:8]}  = o_phy_12_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[4].TxData9[2], apci_top.ep_pif1[4].TxDataK[2], apci_top.ep_pif1[4].TxData[23:16]} = o_phy_12_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[4].TxData9[3], apci_top.ep_pif1[4].TxDataK[3], apci_top.ep_pif1[4].TxData[31:24]} = o_phy_12_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[5].TxData9[0], apci_top.ep_pif1[5].TxDataK[0], apci_top.ep_pif1[5].TxData[7:0]}   = o_phy_13_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[5].TxData9[1], apci_top.ep_pif1[5].TxDataK[1], apci_top.ep_pif1[5].TxData[15:8]}  = o_phy_13_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[5].TxData9[2], apci_top.ep_pif1[5].TxDataK[2], apci_top.ep_pif1[5].TxData[23:16]} = o_phy_13_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[5].TxData9[3], apci_top.ep_pif1[5].TxDataK[3], apci_top.ep_pif1[5].TxData[31:24]} = o_phy_13_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[6].TxData9[0], apci_top.ep_pif1[6].TxDataK[0], apci_top.ep_pif1[6].TxData[7:0]}   = o_phy_14_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[6].TxData9[1], apci_top.ep_pif1[6].TxDataK[1], apci_top.ep_pif1[6].TxData[15:8]}  = o_phy_14_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[6].TxData9[2], apci_top.ep_pif1[6].TxDataK[2], apci_top.ep_pif1[6].TxData[23:16]} = o_phy_14_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[6].TxData9[3], apci_top.ep_pif1[6].TxDataK[3], apci_top.ep_pif1[6].TxData[31:24]} = o_phy_14_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[7].TxData9[0], apci_top.ep_pif1[7].TxDataK[0], apci_top.ep_pif1[7].TxData[7:0]}   = o_phy_15_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[7].TxData9[1], apci_top.ep_pif1[7].TxDataK[1], apci_top.ep_pif1[7].TxData[15:8]}  = o_phy_15_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[7].TxData9[2], apci_top.ep_pif1[7].TxDataK[2], apci_top.ep_pif1[7].TxData[23:16]} = o_phy_15_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[7].TxData9[3], apci_top.ep_pif1[7].TxDataK[3], apci_top.ep_pif1[7].TxData[31:24]} = o_phy_15_pipe_TxData[39:30] ;

            assign i_phy_0_pipe_RxData[9:0]    = {apci_top.ep_pif0[0].RxData9[0], apci_top.ep_pif0[0].RxDataK[0], apci_top.ep_pif0[0].RxData[7:0]}      ;
            assign i_phy_0_pipe_RxData[19:10]  = {apci_top.ep_pif0[0].RxData9[1], apci_top.ep_pif0[0].RxDataK[1], apci_top.ep_pif0[0].RxData[15:8]}     ;
            assign i_phy_0_pipe_RxData[29:20]  = {apci_top.ep_pif0[0].RxData9[2], apci_top.ep_pif0[0].RxDataK[2], apci_top.ep_pif0[0].RxData[23:16]}    ;
            assign i_phy_0_pipe_RxData[39:30]  = {apci_top.ep_pif0[0].RxData9[3], apci_top.ep_pif0[0].RxDataK[3], apci_top.ep_pif0[0].RxData[31:24]}    ;
            assign i_phy_1_pipe_RxData[9:0]    = {apci_top.ep_pif0[1].RxData9[0], apci_top.ep_pif0[1].RxDataK[0], apci_top.ep_pif0[1].RxData[7:0]}      ;
            assign i_phy_1_pipe_RxData[19:10]  = {apci_top.ep_pif0[1].RxData9[1], apci_top.ep_pif0[1].RxDataK[1], apci_top.ep_pif0[1].RxData[15:8]}     ;
            assign i_phy_1_pipe_RxData[29:20]  = {apci_top.ep_pif0[1].RxData9[2], apci_top.ep_pif0[1].RxDataK[2], apci_top.ep_pif0[1].RxData[23:16]}    ;
            assign i_phy_1_pipe_RxData[39:30]  = {apci_top.ep_pif0[1].RxData9[3], apci_top.ep_pif0[1].RxDataK[3], apci_top.ep_pif0[1].RxData[31:24]}    ;
            assign i_phy_2_pipe_RxData[9:0]    = {apci_top.ep_pif0[2].RxData9[0], apci_top.ep_pif0[2].RxDataK[0], apci_top.ep_pif0[2].RxData[7:0]}      ;
            assign i_phy_2_pipe_RxData[19:10]  = {apci_top.ep_pif0[2].RxData9[1], apci_top.ep_pif0[2].RxDataK[1], apci_top.ep_pif0[2].RxData[15:8]}     ;
            assign i_phy_2_pipe_RxData[29:20]  = {apci_top.ep_pif0[2].RxData9[2], apci_top.ep_pif0[2].RxDataK[2], apci_top.ep_pif0[2].RxData[23:16]}    ;
            assign i_phy_2_pipe_RxData[39:30]  = {apci_top.ep_pif0[2].RxData9[3], apci_top.ep_pif0[2].RxDataK[3], apci_top.ep_pif0[2].RxData[31:24]}    ;
            assign i_phy_3_pipe_RxData[9:0]    = {apci_top.ep_pif0[3].RxData9[0], apci_top.ep_pif0[3].RxDataK[0], apci_top.ep_pif0[3].RxData[7:0]}      ;
            assign i_phy_3_pipe_RxData[19:10]  = {apci_top.ep_pif0[3].RxData9[1], apci_top.ep_pif0[3].RxDataK[1], apci_top.ep_pif0[3].RxData[15:8]}     ;
            assign i_phy_3_pipe_RxData[29:20]  = {apci_top.ep_pif0[3].RxData9[2], apci_top.ep_pif0[3].RxDataK[2], apci_top.ep_pif0[3].RxData[23:16]}    ;
            assign i_phy_3_pipe_RxData[39:30]  = {apci_top.ep_pif0[3].RxData9[3], apci_top.ep_pif0[3].RxDataK[3], apci_top.ep_pif0[3].RxData[31:24]}    ;
            assign i_phy_4_pipe_RxData[9:0]    = {apci_top.ep_pif0[4].RxData9[0], apci_top.ep_pif0[4].RxDataK[0], apci_top.ep_pif0[4].RxData[7:0]}      ;
            assign i_phy_4_pipe_RxData[19:10]  = {apci_top.ep_pif0[4].RxData9[1], apci_top.ep_pif0[4].RxDataK[1], apci_top.ep_pif0[4].RxData[15:8]}     ;
            assign i_phy_4_pipe_RxData[29:20]  = {apci_top.ep_pif0[4].RxData9[2], apci_top.ep_pif0[4].RxDataK[2], apci_top.ep_pif0[4].RxData[23:16]}    ;
            assign i_phy_4_pipe_RxData[39:30]  = {apci_top.ep_pif0[4].RxData9[3], apci_top.ep_pif0[4].RxDataK[3], apci_top.ep_pif0[4].RxData[31:24]}    ;
            assign i_phy_5_pipe_RxData[9:0]    = {apci_top.ep_pif0[5].RxData9[0], apci_top.ep_pif0[5].RxDataK[0], apci_top.ep_pif0[5].RxData[7:0]}      ;
            assign i_phy_5_pipe_RxData[19:10]  = {apci_top.ep_pif0[5].RxData9[1], apci_top.ep_pif0[5].RxDataK[1], apci_top.ep_pif0[5].RxData[15:8]}     ;
            assign i_phy_5_pipe_RxData[29:20]  = {apci_top.ep_pif0[5].RxData9[2], apci_top.ep_pif0[5].RxDataK[2], apci_top.ep_pif0[5].RxData[23:16]}    ;
            assign i_phy_5_pipe_RxData[39:30]  = {apci_top.ep_pif0[5].RxData9[3], apci_top.ep_pif0[5].RxDataK[3], apci_top.ep_pif0[5].RxData[31:24]}    ;
            assign i_phy_6_pipe_RxData[9:0]    = {apci_top.ep_pif0[6].RxData9[0], apci_top.ep_pif0[6].RxDataK[0], apci_top.ep_pif0[6].RxData[7:0]}      ;
            assign i_phy_6_pipe_RxData[19:10]  = {apci_top.ep_pif0[6].RxData9[1], apci_top.ep_pif0[6].RxDataK[1], apci_top.ep_pif0[6].RxData[15:8]}     ;
            assign i_phy_6_pipe_RxData[29:20]  = {apci_top.ep_pif0[6].RxData9[2], apci_top.ep_pif0[6].RxDataK[2], apci_top.ep_pif0[6].RxData[23:16]}    ;
            assign i_phy_6_pipe_RxData[39:30]  = {apci_top.ep_pif0[6].RxData9[3], apci_top.ep_pif0[6].RxDataK[3], apci_top.ep_pif0[6].RxData[31:24]}    ;
            assign i_phy_7_pipe_RxData[9:0]    = {apci_top.ep_pif0[7].RxData9[0], apci_top.ep_pif0[7].RxDataK[0], apci_top.ep_pif0[7].RxData[7:0]}      ;
            assign i_phy_7_pipe_RxData[19:10]  = {apci_top.ep_pif0[7].RxData9[1], apci_top.ep_pif0[7].RxDataK[1], apci_top.ep_pif0[7].RxData[15:8]}     ;
            assign i_phy_7_pipe_RxData[29:20]  = {apci_top.ep_pif0[7].RxData9[2], apci_top.ep_pif0[7].RxDataK[2], apci_top.ep_pif0[7].RxData[23:16]}    ;
            assign i_phy_7_pipe_RxData[39:30]  = {apci_top.ep_pif0[7].RxData9[3], apci_top.ep_pif0[7].RxDataK[3], apci_top.ep_pif0[7].RxData[31:24]}    ;
            assign i_phy_8_pipe_RxData[9:0]    = {apci_top.ep_pif1[0].RxData9[0], apci_top.ep_pif1[0].RxDataK[0], apci_top.ep_pif1[0].RxData[7:0]}      ;
            assign i_phy_8_pipe_RxData[19:10]  = {apci_top.ep_pif1[0].RxData9[1], apci_top.ep_pif1[0].RxDataK[1], apci_top.ep_pif1[0].RxData[15:8]}     ;
            assign i_phy_8_pipe_RxData[29:20]  = {apci_top.ep_pif1[0].RxData9[2], apci_top.ep_pif1[0].RxDataK[2], apci_top.ep_pif1[0].RxData[23:16]}    ;
            assign i_phy_8_pipe_RxData[39:30]  = {apci_top.ep_pif1[0].RxData9[3], apci_top.ep_pif1[0].RxDataK[3], apci_top.ep_pif1[0].RxData[31:24]}    ;
            assign i_phy_9_pipe_RxData[9:0]    = {apci_top.ep_pif1[1].RxData9[0], apci_top.ep_pif1[1].RxDataK[0], apci_top.ep_pif1[1].RxData[7:0]}      ;
            assign i_phy_9_pipe_RxData[19:10]  = {apci_top.ep_pif1[1].RxData9[1], apci_top.ep_pif1[1].RxDataK[1], apci_top.ep_pif1[1].RxData[15:8]}     ;
            assign i_phy_9_pipe_RxData[29:20]  = {apci_top.ep_pif1[1].RxData9[2], apci_top.ep_pif1[1].RxDataK[2], apci_top.ep_pif1[1].RxData[23:16]}    ;
            assign i_phy_9_pipe_RxData[39:30]  = {apci_top.ep_pif1[1].RxData9[3], apci_top.ep_pif1[1].RxDataK[3], apci_top.ep_pif1[1].RxData[31:24]}    ;
            assign i_phy_10_pipe_RxData[9:0]   = {apci_top.ep_pif1[2].RxData9[0], apci_top.ep_pif1[2].RxDataK[0], apci_top.ep_pif1[2].RxData[7:0]}   ;
            assign i_phy_10_pipe_RxData[19:10] = {apci_top.ep_pif1[2].RxData9[1], apci_top.ep_pif1[2].RxDataK[1], apci_top.ep_pif1[2].RxData[15:8]}  ;
            assign i_phy_10_pipe_RxData[29:20] = {apci_top.ep_pif1[2].RxData9[2], apci_top.ep_pif1[2].RxDataK[2], apci_top.ep_pif1[2].RxData[23:16]} ;
            assign i_phy_10_pipe_RxData[39:30] = {apci_top.ep_pif1[2].RxData9[3], apci_top.ep_pif1[2].RxDataK[3], apci_top.ep_pif1[2].RxData[31:24]} ;
            assign i_phy_11_pipe_RxData[9:0]   = {apci_top.ep_pif1[3].RxData9[0], apci_top.ep_pif1[3].RxDataK[0], apci_top.ep_pif1[3].RxData[7:0]}   ;
            assign i_phy_11_pipe_RxData[19:10] = {apci_top.ep_pif1[3].RxData9[1], apci_top.ep_pif1[3].RxDataK[1], apci_top.ep_pif1[3].RxData[15:8]}  ;
            assign i_phy_11_pipe_RxData[29:20] = {apci_top.ep_pif1[3].RxData9[2], apci_top.ep_pif1[3].RxDataK[2], apci_top.ep_pif1[3].RxData[23:16]} ;
            assign i_phy_11_pipe_RxData[39:30] = {apci_top.ep_pif1[3].RxData9[3], apci_top.ep_pif1[3].RxDataK[3], apci_top.ep_pif1[3].RxData[31:24]} ;
            assign i_phy_12_pipe_RxData[9:0]   = {apci_top.ep_pif1[4].RxData9[0], apci_top.ep_pif1[4].RxDataK[0], apci_top.ep_pif1[4].RxData[7:0]}   ;
            assign i_phy_12_pipe_RxData[19:10] = {apci_top.ep_pif1[4].RxData9[1], apci_top.ep_pif1[4].RxDataK[1], apci_top.ep_pif1[4].RxData[15:8]}  ;
            assign i_phy_12_pipe_RxData[29:20] = {apci_top.ep_pif1[4].RxData9[2], apci_top.ep_pif1[4].RxDataK[2], apci_top.ep_pif1[4].RxData[23:16]} ;
            assign i_phy_12_pipe_RxData[39:30] = {apci_top.ep_pif1[4].RxData9[3], apci_top.ep_pif1[4].RxDataK[3], apci_top.ep_pif1[4].RxData[31:24]} ;
            assign i_phy_13_pipe_RxData[9:0]   = {apci_top.ep_pif1[5].RxData9[0], apci_top.ep_pif1[5].RxDataK[0], apci_top.ep_pif1[5].RxData[7:0]}   ;
            assign i_phy_13_pipe_RxData[19:10] = {apci_top.ep_pif1[5].RxData9[1], apci_top.ep_pif1[5].RxDataK[1], apci_top.ep_pif1[5].RxData[15:8]}  ;
            assign i_phy_13_pipe_RxData[29:20] = {apci_top.ep_pif1[5].RxData9[2], apci_top.ep_pif1[5].RxDataK[2], apci_top.ep_pif1[5].RxData[23:16]} ;
            assign i_phy_13_pipe_RxData[39:30] = {apci_top.ep_pif1[5].RxData9[3], apci_top.ep_pif1[5].RxDataK[3], apci_top.ep_pif1[5].RxData[31:24]} ;
            assign i_phy_14_pipe_RxData[9:0]   = {apci_top.ep_pif1[6].RxData9[0], apci_top.ep_pif1[6].RxDataK[0], apci_top.ep_pif1[6].RxData[7:0]}   ;
            assign i_phy_14_pipe_RxData[19:10] = {apci_top.ep_pif1[6].RxData9[1], apci_top.ep_pif1[6].RxDataK[1], apci_top.ep_pif1[6].RxData[15:8]}  ;
            assign i_phy_14_pipe_RxData[29:20] = {apci_top.ep_pif1[6].RxData9[2], apci_top.ep_pif1[6].RxDataK[2], apci_top.ep_pif1[6].RxData[23:16]} ;
            assign i_phy_14_pipe_RxData[39:30] = {apci_top.ep_pif1[6].RxData9[3], apci_top.ep_pif1[6].RxDataK[3], apci_top.ep_pif1[6].RxData[31:24]} ;
            assign i_phy_15_pipe_RxData[9:0]   = {apci_top.ep_pif1[7].RxData9[0], apci_top.ep_pif1[7].RxDataK[0], apci_top.ep_pif1[7].RxData[7:0]}   ;
            assign i_phy_15_pipe_RxData[19:10] = {apci_top.ep_pif1[7].RxData9[1], apci_top.ep_pif1[7].RxDataK[1], apci_top.ep_pif1[7].RxData[15:8]}  ;
            assign i_phy_15_pipe_RxData[29:20] = {apci_top.ep_pif1[7].RxData9[2], apci_top.ep_pif1[7].RxDataK[2], apci_top.ep_pif1[7].RxData[23:16]} ;
            assign i_phy_15_pipe_RxData[39:30] = {apci_top.ep_pif1[7].RxData9[3], apci_top.ep_pif1[7].RxDataK[3], apci_top.ep_pif1[7].RxData[31:24]} ;
    

            initial
            begin
                force apci_top.ep_pif0[0].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[1].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[2].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[3].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[4].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[5].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[6].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[7].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[0].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[1].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[2].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[3].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[4].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[5].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[6].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[7].PclkChangeOk_for_Width =  1;
            end
`endif

`ifdef CXL_PIPE_MODE_4x2
            assign apci_top.ep_pif0[0].SRISEnable         = o_phy_0_pipe_srisenable               ;
            assign apci_top.ep_pif0[1].SRISEnable         = o_phy_1_pipe_srisenable               ;
            assign apci_top.ep_pif0[2].SRISEnable         = o_phy_2_pipe_srisenable               ;
            assign apci_top.ep_pif0[3].SRISEnable         = o_phy_3_pipe_srisenable               ;
            assign apci_top.ep_pif0[4].SRISEnable         = o_phy_4_pipe_srisenable               ;
            assign apci_top.ep_pif0[5].SRISEnable         = o_phy_5_pipe_srisenable               ;
            assign apci_top.ep_pif0[6].SRISEnable         = o_phy_6_pipe_srisenable               ;
            assign apci_top.ep_pif0[7].SRISEnable         = o_phy_7_pipe_srisenable               ;
            assign apci_top.ep_pif1[0].SRISEnable         = o_phy_8_pipe_srisenable               ;
            assign apci_top.ep_pif1[1].SRISEnable         = o_phy_9_pipe_srisenable               ;
            assign apci_top.ep_pif1[2].SRISEnable        = o_phy_10_pipe_srisenable              ;
            assign apci_top.ep_pif1[3].SRISEnable        = o_phy_11_pipe_srisenable              ;
            assign apci_top.ep_pif1[4].SRISEnable        = o_phy_12_pipe_srisenable              ;
            assign apci_top.ep_pif1[5].SRISEnable        = o_phy_13_pipe_srisenable              ;
            assign apci_top.ep_pif1[6].SRISEnable        = o_phy_14_pipe_srisenable              ;
            assign apci_top.ep_pif1[7].SRISEnable        = o_phy_15_pipe_srisenable              ;
            assign apci_top.ep_pif0[0].M2P_MessageBus     = o_phy_0_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[1].M2P_MessageBus     = o_phy_1_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[2].M2P_MessageBus     = o_phy_2_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[3].M2P_MessageBus     = o_phy_3_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[4].M2P_MessageBus     = o_phy_4_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[5].M2P_MessageBus     = o_phy_5_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[6].M2P_MessageBus     = o_phy_6_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif0[7].M2P_MessageBus     = o_phy_7_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[0].M2P_MessageBus     = o_phy_8_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[1].M2P_MessageBus     = o_phy_9_pipe_M2P_MessageBus           ;
            assign apci_top.ep_pif1[2].M2P_MessageBus    = o_phy_10_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[3].M2P_MessageBus    = o_phy_11_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[4].M2P_MessageBus    = o_phy_12_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[5].M2P_MessageBus    = o_phy_13_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[6].M2P_MessageBus    = o_phy_14_pipe_M2P_MessageBus          ;
            assign apci_top.ep_pif1[7].M2P_MessageBus    = o_phy_15_pipe_M2P_MessageBus          ;
            assign i_phy_0_pipe_P2M_MessageBus             = apci_top.ep_pif0[0].P2M_MessageBus   ;
            assign i_phy_1_pipe_P2M_MessageBus             = apci_top.ep_pif0[1].P2M_MessageBus   ;
            assign i_phy_2_pipe_P2M_MessageBus             = apci_top.ep_pif0[2].P2M_MessageBus   ;
            assign i_phy_3_pipe_P2M_MessageBus             = apci_top.ep_pif0[3].P2M_MessageBus   ;
            assign i_phy_4_pipe_P2M_MessageBus             = apci_top.ep_pif0[4].P2M_MessageBus   ;
            assign i_phy_5_pipe_P2M_MessageBus             = apci_top.ep_pif0[5].P2M_MessageBus   ;
            assign i_phy_6_pipe_P2M_MessageBus             = apci_top.ep_pif0[6].P2M_MessageBus   ;
            assign i_phy_7_pipe_P2M_MessageBus             = apci_top.ep_pif0[7].P2M_MessageBus   ;
            assign i_phy_8_pipe_P2M_MessageBus             = apci_top.ep_pif1[0].P2M_MessageBus   ;
            assign i_phy_9_pipe_P2M_MessageBus             = apci_top.ep_pif1[1].P2M_MessageBus   ;
            assign i_phy_10_pipe_P2M_MessageBus            = apci_top.ep_pif1[2].P2M_MessageBus  ;
            assign i_phy_11_pipe_P2M_MessageBus            = apci_top.ep_pif1[3].P2M_MessageBus  ;
            assign i_phy_12_pipe_P2M_MessageBus            = apci_top.ep_pif1[4].P2M_MessageBus  ;
            assign i_phy_13_pipe_P2M_MessageBus            = apci_top.ep_pif1[5].P2M_MessageBus  ;
            assign i_phy_14_pipe_P2M_MessageBus            = apci_top.ep_pif1[6].P2M_MessageBus  ;
            assign i_phy_15_pipe_P2M_MessageBus            = apci_top.ep_pif1[7].P2M_MessageBus  ;
            assign apci_top.ep_pif0[0].RxEIDetectDisable  = o_phy_0_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[1].RxEIDetectDisable  = o_phy_1_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[2].RxEIDetectDisable  = o_phy_2_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[3].RxEIDetectDisable  = o_phy_3_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[4].RxEIDetectDisable  = o_phy_4_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[5].RxEIDetectDisable  = o_phy_5_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[6].RxEIDetectDisable  = o_phy_6_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif0[7].RxEIDetectDisable  = o_phy_7_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[0].RxEIDetectDisable  = o_phy_8_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[1].RxEIDetectDisable  = o_phy_9_pipe_rxelecidle_disable       ;
            assign apci_top.ep_pif1[2].RxEIDetectDisable = o_phy_10_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[3].RxEIDetectDisable = o_phy_11_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[4].RxEIDetectDisable = o_phy_12_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[5].RxEIDetectDisable = o_phy_13_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[6].RxEIDetectDisable = o_phy_14_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif1[7].RxEIDetectDisable = o_phy_15_pipe_rxelecidle_disable      ;
            assign apci_top.ep_pif0[0].Width              = o_phy_0_pipe_Width                    ;
            assign apci_top.ep_pif0[1].Width              = o_phy_1_pipe_Width                    ;
            assign apci_top.ep_pif0[2].Width              = o_phy_2_pipe_Width                    ;
            assign apci_top.ep_pif0[3].Width              = o_phy_3_pipe_Width                    ;
            assign apci_top.ep_pif0[4].Width              = o_phy_4_pipe_Width                    ;
            assign apci_top.ep_pif0[5].Width              = o_phy_5_pipe_Width                    ;
            assign apci_top.ep_pif0[6].Width              = o_phy_6_pipe_Width                    ;
            assign apci_top.ep_pif0[7].Width              = o_phy_7_pipe_Width                    ;
            assign apci_top.ep_pif1[0].Width              = o_phy_8_pipe_Width                    ;
            assign apci_top.ep_pif1[1].Width              = o_phy_9_pipe_Width                    ;
            assign apci_top.ep_pif1[2].Width             = o_phy_10_pipe_Width                   ;
            assign apci_top.ep_pif1[3].Width             = o_phy_11_pipe_Width                   ;
            assign apci_top.ep_pif1[4].Width             = o_phy_12_pipe_Width                   ;
            assign apci_top.ep_pif1[5].Width             = o_phy_13_pipe_Width                   ;
            assign apci_top.ep_pif1[6].Width             = o_phy_14_pipe_Width                   ;
            assign apci_top.ep_pif1[7].Width             = o_phy_15_pipe_Width                   ;
            assign apci_top.ep_pif0[0].PclkRate           = o_phy_0_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[1].PclkRate           = o_phy_1_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[2].PclkRate           = o_phy_2_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[3].PclkRate           = o_phy_3_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[4].PclkRate           = o_phy_4_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[5].PclkRate           = o_phy_5_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[6].PclkRate           = o_phy_6_pipe_PCLKRate                 ;
            assign apci_top.ep_pif0[7].PclkRate           = o_phy_7_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[0].PclkRate           = o_phy_8_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[1].PclkRate           = o_phy_9_pipe_PCLKRate                 ;
            assign apci_top.ep_pif1[2].PclkRate          = o_phy_10_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[3].PclkRate          = o_phy_11_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[4].PclkRate          = o_phy_12_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[5].PclkRate          = o_phy_13_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[6].PclkRate          = o_phy_14_pipe_PCLKRate                ;
            assign apci_top.ep_pif1[7].PclkRate          = o_phy_15_pipe_PCLKRate                ;
            assign apci_top.ep_pif0[0].Pclk               = o_phy_0_pipe_PCLK                     ;
            assign apci_top.ep_pif0[1].Pclk               = o_phy_1_pipe_PCLK                     ;
            assign apci_top.ep_pif0[2].Pclk               = o_phy_2_pipe_PCLK                     ;
            assign apci_top.ep_pif0[3].Pclk               = o_phy_3_pipe_PCLK                     ;
            assign apci_top.ep_pif0[4].Pclk               = o_phy_4_pipe_PCLK                     ;
            assign apci_top.ep_pif0[5].Pclk               = o_phy_5_pipe_PCLK                     ;
            assign apci_top.ep_pif0[6].Pclk               = o_phy_6_pipe_PCLK                     ;
            assign apci_top.ep_pif0[7].Pclk               = o_phy_7_pipe_PCLK                     ;
            assign apci_top.ep_pif1[0].Pclk               = o_phy_8_pipe_PCLK                     ;
            assign apci_top.ep_pif1[1].Pclk               = o_phy_9_pipe_PCLK                     ;
            assign apci_top.ep_pif1[2].Pclk              = o_phy_10_pipe_PCLK                    ;
            assign apci_top.ep_pif1[3].Pclk              = o_phy_11_pipe_PCLK                    ;
            assign apci_top.ep_pif1[4].Pclk              = o_phy_12_pipe_PCLK                    ;
            assign apci_top.ep_pif1[5].Pclk              = o_phy_13_pipe_PCLK                    ;
            assign apci_top.ep_pif1[6].Pclk              = o_phy_14_pipe_PCLK                    ;
            assign apci_top.ep_pif1[7].Pclk              = o_phy_15_pipe_PCLK                    ;
            assign apci_top.ep_pif0[0].RxStandby          = o_phy_0_pipe_RxStandby                ;
            assign apci_top.ep_pif0[1].RxStandby          = o_phy_1_pipe_RxStandby                ;
            assign apci_top.ep_pif0[2].RxStandby          = o_phy_2_pipe_RxStandby                ;
            assign apci_top.ep_pif0[3].RxStandby          = o_phy_3_pipe_RxStandby                ;
            assign apci_top.ep_pif0[4].RxStandby          = o_phy_4_pipe_RxStandby                ;
            assign apci_top.ep_pif0[5].RxStandby          = o_phy_5_pipe_RxStandby                ;
            assign apci_top.ep_pif0[6].RxStandby          = o_phy_6_pipe_RxStandby                ;
            assign apci_top.ep_pif0[7].RxStandby          = o_phy_7_pipe_RxStandby                ;
            assign apci_top.ep_pif1[0].RxStandby          = o_phy_8_pipe_RxStandby                ;
            assign apci_top.ep_pif1[1].RxStandby          = o_phy_9_pipe_RxStandby                ;
            assign apci_top.ep_pif1[2].RxStandby         = o_phy_10_pipe_RxStandby               ;
            assign apci_top.ep_pif1[3].RxStandby         = o_phy_11_pipe_RxStandby               ;
            assign apci_top.ep_pif1[4].RxStandby         = o_phy_12_pipe_RxStandby               ;
            assign apci_top.ep_pif1[5].RxStandby         = o_phy_13_pipe_RxStandby               ;
            assign apci_top.ep_pif1[6].RxStandby         = o_phy_14_pipe_RxStandby               ;
            assign apci_top.ep_pif1[7].RxStandby         = o_phy_15_pipe_RxStandby               ;
            assign apci_top.ep_pif0[0].RxTermination      = o_phy_0_pipe_RxTermination            ;
            assign apci_top.ep_pif0[1].RxTermination      = o_phy_1_pipe_RxTermination            ;
            assign apci_top.ep_pif0[2].RxTermination      = o_phy_2_pipe_RxTermination            ;
            assign apci_top.ep_pif0[3].RxTermination      = o_phy_3_pipe_RxTermination            ;
            assign apci_top.ep_pif0[4].RxTermination      = o_phy_4_pipe_RxTermination            ;
            assign apci_top.ep_pif0[5].RxTermination      = o_phy_5_pipe_RxTermination            ;
            assign apci_top.ep_pif0[6].RxTermination      = o_phy_6_pipe_RxTermination            ;
            assign apci_top.ep_pif0[7].RxTermination      = o_phy_7_pipe_RxTermination            ;
            assign apci_top.ep_pif1[0].RxTermination      = o_phy_8_pipe_RxTermination            ;
            assign apci_top.ep_pif1[1].RxTermination      = o_phy_9_pipe_RxTermination            ;
            assign apci_top.ep_pif1[2].RxTermination     = o_phy_10_pipe_RxTermination           ;
            assign apci_top.ep_pif1[3].RxTermination     = o_phy_11_pipe_RxTermination           ;
            assign apci_top.ep_pif1[4].RxTermination     = o_phy_12_pipe_RxTermination           ;
            assign apci_top.ep_pif1[5].RxTermination     = o_phy_13_pipe_RxTermination           ;
            assign apci_top.ep_pif1[6].RxTermination     = o_phy_14_pipe_RxTermination           ;
            assign apci_top.ep_pif1[7].RxTermination     = o_phy_15_pipe_RxTermination           ;
            assign i_phy_0_pipe_RxStandbyStatus            = apci_top.ep_pif0[0].RxStandbyStatus  ;
            assign i_phy_1_pipe_RxStandbyStatus            = apci_top.ep_pif0[1].RxStandbyStatus  ;
            assign i_phy_2_pipe_RxStandbyStatus            = apci_top.ep_pif0[2].RxStandbyStatus  ;
            assign i_phy_3_pipe_RxStandbyStatus            = apci_top.ep_pif0[3].RxStandbyStatus  ;
            assign i_phy_4_pipe_RxStandbyStatus            = apci_top.ep_pif0[4].RxStandbyStatus  ;
            assign i_phy_5_pipe_RxStandbyStatus            = apci_top.ep_pif0[5].RxStandbyStatus  ;
            assign i_phy_6_pipe_RxStandbyStatus            = apci_top.ep_pif0[6].RxStandbyStatus  ;
            assign i_phy_7_pipe_RxStandbyStatus            = apci_top.ep_pif0[7].RxStandbyStatus  ;
            assign i_phy_8_pipe_RxStandbyStatus            = apci_top.ep_pif1[0].RxStandbyStatus  ;
            assign i_phy_9_pipe_RxStandbyStatus            = apci_top.ep_pif1[1].RxStandbyStatus  ;
            assign i_phy_10_pipe_RxStandbyStatus           = apci_top.ep_pif1[2].RxStandbyStatus ;
            assign i_phy_11_pipe_RxStandbyStatus           = apci_top.ep_pif1[3].RxStandbyStatus ;
            assign i_phy_12_pipe_RxStandbyStatus           = apci_top.ep_pif1[4].RxStandbyStatus ;
            assign i_phy_13_pipe_RxStandbyStatus           = apci_top.ep_pif1[5].RxStandbyStatus ;
            assign i_phy_14_pipe_RxStandbyStatus           = apci_top.ep_pif1[6].RxStandbyStatus ;
            assign i_phy_15_pipe_RxStandbyStatus           = apci_top.ep_pif1[7].RxStandbyStatus ;
            assign i_phy_0_pipe_PclkChangeOk               = apci_top.ep_pif0[0].PclkChangeOk     ;
            assign i_phy_1_pipe_PclkChangeOk               = apci_top.ep_pif0[1].PclkChangeOk     ;
            assign i_phy_2_pipe_PclkChangeOk               = apci_top.ep_pif0[2].PclkChangeOk     ;
            assign i_phy_3_pipe_PclkChangeOk               = apci_top.ep_pif0[3].PclkChangeOk     ;
            assign i_phy_4_pipe_PclkChangeOk               = apci_top.ep_pif0[4].PclkChangeOk     ;
            assign i_phy_5_pipe_PclkChangeOk               = apci_top.ep_pif0[5].PclkChangeOk     ;
            assign i_phy_6_pipe_PclkChangeOk               = apci_top.ep_pif0[6].PclkChangeOk     ;
            assign i_phy_7_pipe_PclkChangeOk               = apci_top.ep_pif0[7].PclkChangeOk     ;
            assign i_phy_8_pipe_PclkChangeOk               = apci_top.ep_pif1[0].PclkChangeOk     ;
            assign i_phy_9_pipe_PclkChangeOk               = apci_top.ep_pif1[1].PclkChangeOk     ;
            assign i_phy_10_pipe_PclkChangeOk              = apci_top.ep_pif1[2].PclkChangeOk    ;
            assign i_phy_11_pipe_PclkChangeOk              = apci_top.ep_pif1[3].PclkChangeOk    ;
            assign i_phy_12_pipe_PclkChangeOk              = apci_top.ep_pif1[4].PclkChangeOk    ;
            assign i_phy_13_pipe_PclkChangeOk              = apci_top.ep_pif1[5].PclkChangeOk    ;
            assign i_phy_14_pipe_PclkChangeOk              = apci_top.ep_pif1[6].PclkChangeOk    ;
            assign i_phy_15_pipe_PclkChangeOk              = apci_top.ep_pif1[7].PclkChangeOk    ;
            assign apci_top.ep_pif0[0].PclkChangeAck      = o_phy_0_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[1].PclkChangeAck      = o_phy_1_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[2].PclkChangeAck      = o_phy_2_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[3].PclkChangeAck      = o_phy_3_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[4].PclkChangeAck      = o_phy_4_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[5].PclkChangeAck      = o_phy_5_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[6].PclkChangeAck      = o_phy_6_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif0[7].PclkChangeAck      = o_phy_7_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[0].PclkChangeAck      = o_phy_8_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[1].PclkChangeAck      = o_phy_9_pipe_PclkChangeAck            ;
            assign apci_top.ep_pif1[2].PclkChangeAck     = o_phy_10_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[3].PclkChangeAck     = o_phy_11_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[4].PclkChangeAck     = o_phy_12_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[5].PclkChangeAck     = o_phy_13_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[6].PclkChangeAck     = o_phy_14_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif1[7].PclkChangeAck     = o_phy_15_pipe_PclkChangeAck           ;
            assign apci_top.ep_pif0[0].TxElecIdle         = o_phy_0_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[1].TxElecIdle         = o_phy_1_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[2].TxElecIdle         = o_phy_2_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[3].TxElecIdle         = o_phy_3_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[4].TxElecIdle         = o_phy_4_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[5].TxElecIdle         = o_phy_5_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[6].TxElecIdle         = o_phy_6_pipe_TxElecIdle               ;
            assign apci_top.ep_pif0[7].TxElecIdle         = o_phy_7_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[0].TxElecIdle         = o_phy_8_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[1].TxElecIdle         = o_phy_9_pipe_TxElecIdle               ;
            assign apci_top.ep_pif1[2].TxElecIdle        = o_phy_10_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[3].TxElecIdle        = o_phy_11_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[4].TxElecIdle        = o_phy_12_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[5].TxElecIdle        = o_phy_13_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[6].TxElecIdle        = o_phy_14_pipe_TxElecIdle              ;
            assign apci_top.ep_pif1[7].TxElecIdle        = o_phy_15_pipe_TxElecIdle              ;
            assign apci_top.ep_pif0[0].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[1].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[2].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[3].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[4].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[5].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[6].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[7].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[0].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[1].Reset_             = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[2].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[3].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[4].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[5].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[6].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif1[7].Reset_            = phy_sys_ial_0__pipe_Reset_l           ;
            assign apci_top.ep_pif0[0].PowerDown          = o_phy_0_pipe_PowerDown                ;
            assign apci_top.ep_pif0[1].PowerDown          = o_phy_1_pipe_PowerDown                ;
            assign apci_top.ep_pif0[2].PowerDown          = o_phy_2_pipe_PowerDown                ;
            assign apci_top.ep_pif0[3].PowerDown          = o_phy_3_pipe_PowerDown                ;
            assign apci_top.ep_pif0[4].PowerDown          = o_phy_4_pipe_PowerDown                ;
            assign apci_top.ep_pif0[5].PowerDown          = o_phy_5_pipe_PowerDown                ;
            assign apci_top.ep_pif0[6].PowerDown          = o_phy_6_pipe_PowerDown                ;
            assign apci_top.ep_pif0[7].PowerDown          = o_phy_7_pipe_PowerDown                ;
            assign apci_top.ep_pif1[0].PowerDown          = o_phy_8_pipe_PowerDown                ;
            assign apci_top.ep_pif1[1].PowerDown          = o_phy_9_pipe_PowerDown                ;
            assign apci_top.ep_pif1[2].PowerDown         = o_phy_10_pipe_PowerDown               ;
            assign apci_top.ep_pif1[3].PowerDown         = o_phy_11_pipe_PowerDown               ;
            assign apci_top.ep_pif1[4].PowerDown         = o_phy_12_pipe_PowerDown               ;
            assign apci_top.ep_pif1[5].PowerDown         = o_phy_13_pipe_PowerDown               ;
            assign apci_top.ep_pif1[6].PowerDown         = o_phy_14_pipe_PowerDown               ;
            assign apci_top.ep_pif1[7].PowerDown         = o_phy_15_pipe_PowerDown               ;
            assign apci_top.ep_pif0[0].TxDetectRx         = o_phy_0_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[1].TxDetectRx         = o_phy_1_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[2].TxDetectRx         = o_phy_2_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[3].TxDetectRx         = o_phy_3_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[4].TxDetectRx         = o_phy_4_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[5].TxDetectRx         = o_phy_5_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[6].TxDetectRx         = o_phy_6_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif0[7].TxDetectRx         = o_phy_7_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[0].TxDetectRx         = o_phy_8_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[1].TxDetectRx         = o_phy_9_pipe_TxDetRxLpbk              ;
            assign apci_top.ep_pif1[2].TxDetectRx        = o_phy_10_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[3].TxDetectRx        = o_phy_11_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[4].TxDetectRx        = o_phy_12_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[5].TxDetectRx        = o_phy_13_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[6].TxDetectRx        = o_phy_14_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif1[7].TxDetectRx        = o_phy_15_pipe_TxDetRxLpbk             ;
            assign apci_top.ep_pif0[0].Rate               = o_phy_0_pipe_Rate                     ;
            assign apci_top.ep_pif0[1].Rate               = o_phy_1_pipe_Rate                     ;
            assign apci_top.ep_pif0[2].Rate               = o_phy_2_pipe_Rate                     ;
            assign apci_top.ep_pif0[3].Rate               = o_phy_3_pipe_Rate                     ;
            assign apci_top.ep_pif0[4].Rate               = o_phy_4_pipe_Rate                     ;
            assign apci_top.ep_pif0[5].Rate               = o_phy_5_pipe_Rate                     ;
            assign apci_top.ep_pif0[6].Rate               = o_phy_6_pipe_Rate                     ;
            assign apci_top.ep_pif0[7].Rate               = o_phy_7_pipe_Rate                     ;
            assign apci_top.ep_pif1[0].Rate               = o_phy_8_pipe_Rate                     ;
            assign apci_top.ep_pif1[1].Rate               = o_phy_9_pipe_Rate                     ;
            assign apci_top.ep_pif1[2].Rate              = o_phy_10_pipe_Rate                    ;
            assign apci_top.ep_pif1[3].Rate              = o_phy_11_pipe_Rate                    ;
            assign apci_top.ep_pif1[4].Rate              = o_phy_12_pipe_Rate                    ;
            assign apci_top.ep_pif1[5].Rate              = o_phy_13_pipe_Rate                    ;
            assign apci_top.ep_pif1[6].Rate              = o_phy_14_pipe_Rate                    ;
            assign apci_top.ep_pif1[7].Rate              = o_phy_15_pipe_Rate                    ;
            assign i_phy_0_pipe_RxValid                    = apci_top.ep_pif0[0].RxValid          ;
            assign i_phy_1_pipe_RxValid                    = apci_top.ep_pif0[1].RxValid          ;
            assign i_phy_2_pipe_RxValid                    = apci_top.ep_pif0[2].RxValid          ;
            assign i_phy_3_pipe_RxValid                    = apci_top.ep_pif0[3].RxValid          ;
            assign i_phy_4_pipe_RxValid                    = apci_top.ep_pif0[4].RxValid          ;
            assign i_phy_5_pipe_RxValid                    = apci_top.ep_pif0[5].RxValid          ;
            assign i_phy_6_pipe_RxValid                    = apci_top.ep_pif0[6].RxValid          ;
            assign i_phy_7_pipe_RxValid                    = apci_top.ep_pif0[7].RxValid          ;
            assign i_phy_8_pipe_RxValid                    = apci_top.ep_pif1[0].RxValid          ;
            assign i_phy_9_pipe_RxValid                    = apci_top.ep_pif1[1].RxValid          ;
            assign i_phy_10_pipe_RxValid                   = apci_top.ep_pif1[2].RxValid         ;
            assign i_phy_11_pipe_RxValid                   = apci_top.ep_pif1[3].RxValid         ;
            assign i_phy_12_pipe_RxValid                   = apci_top.ep_pif1[4].RxValid         ;
            assign i_phy_13_pipe_RxValid                   = apci_top.ep_pif1[5].RxValid         ;
            assign i_phy_14_pipe_RxValid                   = apci_top.ep_pif1[6].RxValid         ;
            assign i_phy_15_pipe_RxValid                   = apci_top.ep_pif1[7].RxValid         ;
            assign i_phy_0_pipe_PhyStatus                  = apci_top.ep_pif0[0].PhyStatus        ;
            assign i_phy_1_pipe_PhyStatus                  = apci_top.ep_pif0[1].PhyStatus        ;
            assign i_phy_2_pipe_PhyStatus                  = apci_top.ep_pif0[2].PhyStatus        ;
            assign i_phy_3_pipe_PhyStatus                  = apci_top.ep_pif0[3].PhyStatus        ;
            assign i_phy_4_pipe_PhyStatus                  = apci_top.ep_pif0[4].PhyStatus        ;
            assign i_phy_5_pipe_PhyStatus                  = apci_top.ep_pif0[5].PhyStatus        ;
            assign i_phy_6_pipe_PhyStatus                  = apci_top.ep_pif0[6].PhyStatus        ;
            assign i_phy_7_pipe_PhyStatus                  = apci_top.ep_pif0[7].PhyStatus        ;
            assign i_phy_8_pipe_PhyStatus                  = apci_top.ep_pif1[0].PhyStatus        ;
            assign i_phy_9_pipe_PhyStatus                  = apci_top.ep_pif1[1].PhyStatus        ;
            assign i_phy_10_pipe_PhyStatus                 = apci_top.ep_pif1[2].PhyStatus       ;
            assign i_phy_11_pipe_PhyStatus                 = apci_top.ep_pif1[3].PhyStatus       ;
            assign i_phy_12_pipe_PhyStatus                 = apci_top.ep_pif1[4].PhyStatus       ;
            assign i_phy_13_pipe_PhyStatus                 = apci_top.ep_pif1[5].PhyStatus       ;
            assign i_phy_14_pipe_PhyStatus                 = apci_top.ep_pif1[6].PhyStatus       ;
            assign i_phy_15_pipe_PhyStatus                 = apci_top.ep_pif1[7].PhyStatus       ;
            assign i_phy_0_pipe_RxElecIdle                 = apci_top.ep_pif0[0].RxElecIdle       ;
            assign i_phy_1_pipe_RxElecIdle                 = apci_top.ep_pif0[1].RxElecIdle       ;
            assign i_phy_2_pipe_RxElecIdle                 = apci_top.ep_pif0[2].RxElecIdle       ;
            assign i_phy_3_pipe_RxElecIdle                 = apci_top.ep_pif0[3].RxElecIdle       ;
            assign i_phy_4_pipe_RxElecIdle                 = apci_top.ep_pif0[4].RxElecIdle       ;
            assign i_phy_5_pipe_RxElecIdle                 = apci_top.ep_pif0[5].RxElecIdle       ;
            assign i_phy_6_pipe_RxElecIdle                 = apci_top.ep_pif0[6].RxElecIdle       ;
            assign i_phy_7_pipe_RxElecIdle                 = apci_top.ep_pif0[7].RxElecIdle       ;
            assign i_phy_8_pipe_RxElecIdle                 = apci_top.ep_pif1[0].RxElecIdle       ;
            assign i_phy_9_pipe_RxElecIdle                 = apci_top.ep_pif1[1].RxElecIdle       ;
            assign i_phy_10_pipe_RxElecIdle                = apci_top.ep_pif1[2].RxElecIdle      ;
            assign i_phy_11_pipe_RxElecIdle                = apci_top.ep_pif1[3].RxElecIdle      ;
            assign i_phy_12_pipe_RxElecIdle                = apci_top.ep_pif1[4].RxElecIdle      ;
            assign i_phy_13_pipe_RxElecIdle                = apci_top.ep_pif1[5].RxElecIdle      ;
            assign i_phy_14_pipe_RxElecIdle                = apci_top.ep_pif1[6].RxElecIdle      ;
            assign i_phy_15_pipe_RxElecIdle                = apci_top.ep_pif1[7].RxElecIdle      ;
            assign i_phy_0_pipe_RxStatus                   = apci_top.ep_pif0[0].RxStatus         ;
            assign i_phy_1_pipe_RxStatus                   = apci_top.ep_pif0[1].RxStatus         ;
            assign i_phy_2_pipe_RxStatus                   = apci_top.ep_pif0[2].RxStatus         ;
            assign i_phy_3_pipe_RxStatus                   = apci_top.ep_pif0[3].RxStatus         ;
            assign i_phy_4_pipe_RxStatus                   = apci_top.ep_pif0[4].RxStatus         ;
            assign i_phy_5_pipe_RxStatus                   = apci_top.ep_pif0[5].RxStatus         ;
            assign i_phy_6_pipe_RxStatus                   = apci_top.ep_pif0[6].RxStatus         ;
            assign i_phy_7_pipe_RxStatus                   = apci_top.ep_pif0[7].RxStatus         ;
            assign i_phy_8_pipe_RxStatus                   = apci_top.ep_pif1[0].RxStatus         ;
            assign i_phy_9_pipe_RxStatus                   = apci_top.ep_pif1[1].RxStatus         ;
            assign i_phy_10_pipe_RxStatus                  = apci_top.ep_pif1[2].RxStatus        ;
            assign i_phy_11_pipe_RxStatus                  = apci_top.ep_pif1[3].RxStatus        ;
            assign i_phy_12_pipe_RxStatus                  = apci_top.ep_pif1[4].RxStatus        ;
            assign i_phy_13_pipe_RxStatus                  = apci_top.ep_pif1[5].RxStatus        ;
            assign i_phy_14_pipe_RxStatus                  = apci_top.ep_pif1[6].RxStatus        ;
            assign i_phy_15_pipe_RxStatus                  = apci_top.ep_pif1[7].RxStatus        ;
            assign i_phy_0_pipe_RxClk                      = apci_top.ep_pif0[0].RxCLK            ;
            assign i_phy_1_pipe_RxClk                      = apci_top.ep_pif0[1].RxCLK            ;
            assign i_phy_2_pipe_RxClk                      = apci_top.ep_pif0[2].RxCLK            ;
            assign i_phy_3_pipe_RxClk                      = apci_top.ep_pif0[3].RxCLK            ;
            assign i_phy_4_pipe_RxClk                      = apci_top.ep_pif0[4].RxCLK            ;
            assign i_phy_5_pipe_RxClk                      = apci_top.ep_pif0[5].RxCLK            ;
            assign i_phy_6_pipe_RxClk                      = apci_top.ep_pif0[6].RxCLK            ;
            assign i_phy_7_pipe_RxClk                      = apci_top.ep_pif0[7].RxCLK            ;
            assign i_phy_8_pipe_RxClk                      = apci_top.ep_pif1[0].RxCLK            ;
            assign i_phy_9_pipe_RxClk                      = apci_top.ep_pif1[1].RxCLK            ;
            assign i_phy_10_pipe_RxClk                     = apci_top.ep_pif1[2].RxCLK           ;
            assign i_phy_11_pipe_RxClk                     = apci_top.ep_pif1[3].RxCLK           ;
            assign i_phy_12_pipe_RxClk                     = apci_top.ep_pif1[4].RxCLK           ;
            assign i_phy_13_pipe_RxClk                     = apci_top.ep_pif1[5].RxCLK           ;
            assign i_phy_14_pipe_RxClk                     = apci_top.ep_pif1[6].RxCLK           ;
            assign i_phy_15_pipe_RxClk                     = apci_top.ep_pif1[7].RxCLK           ;
            assign apci_top.ep_pif0[0].RxWidth            = o_phy_0_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[1].RxWidth            = o_phy_1_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[2].RxWidth            = o_phy_2_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[3].RxWidth            = o_phy_3_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[4].RxWidth            = o_phy_4_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[5].RxWidth            = o_phy_5_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[6].RxWidth            = o_phy_6_pipe_RxWidth                  ;
            assign apci_top.ep_pif0[7].RxWidth            = o_phy_7_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[0].RxWidth            = o_phy_8_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[1].RxWidth            = o_phy_9_pipe_RxWidth                  ;
            assign apci_top.ep_pif1[2].RxWidth           = o_phy_10_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[3].RxWidth           = o_phy_11_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[4].RxWidth           = o_phy_12_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[5].RxWidth           = o_phy_13_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[6].RxWidth           = o_phy_14_pipe_RxWidth                 ;
            assign apci_top.ep_pif1[7].RxWidth           = o_phy_15_pipe_RxWidth                 ;
            assign apci_top.ep_pif0[0].TxDataValid        = o_phy_0_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[1].TxDataValid        = o_phy_1_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[2].TxDataValid        = o_phy_2_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[3].TxDataValid        = o_phy_3_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[4].TxDataValid        = o_phy_4_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[5].TxDataValid        = o_phy_5_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[6].TxDataValid        = o_phy_6_pipe_TxDataValid              ;
            assign apci_top.ep_pif0[7].TxDataValid        = o_phy_7_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[0].TxDataValid        = o_phy_8_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[1].TxDataValid        = o_phy_9_pipe_TxDataValid              ;
            assign apci_top.ep_pif1[2].TxDataValid       = o_phy_10_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[3].TxDataValid       = o_phy_11_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[4].TxDataValid       = o_phy_12_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[5].TxDataValid       = o_phy_13_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[6].TxDataValid       = o_phy_14_pipe_TxDataValid             ;
            assign apci_top.ep_pif1[7].TxDataValid       = o_phy_15_pipe_TxDataValid             ;

            assign {apci_top.ep_pif0[0].TxData9[0],apci_top.ep_pif0[0].TxDataK[0],apci_top.ep_pif0[0].TxData[7:0]}        = o_phy_0_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[0].TxData9[1],apci_top.ep_pif0[0].TxDataK[1],apci_top.ep_pif0[0].TxData[15:8]}       = o_phy_0_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[0].TxData9[2],apci_top.ep_pif0[0].TxDataK[2],apci_top.ep_pif0[0].TxData[23:16]}      = o_phy_0_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[0].TxData9[3],apci_top.ep_pif0[0].TxDataK[3],apci_top.ep_pif0[0].TxData[31:24]}      = o_phy_0_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[1].TxData9[0], apci_top.ep_pif0[1].TxDataK[0], apci_top.ep_pif0[1].TxData[7:0]}      = o_phy_1_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[1].TxData9[1], apci_top.ep_pif0[1].TxDataK[1], apci_top.ep_pif0[1].TxData[15:8]}     = o_phy_1_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[1].TxData9[2], apci_top.ep_pif0[1].TxDataK[2], apci_top.ep_pif0[1].TxData[23:16]}    = o_phy_1_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[1].TxData9[3], apci_top.ep_pif0[1].TxDataK[3], apci_top.ep_pif0[1].TxData[31:24]}    = o_phy_1_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[2].TxData9[0], apci_top.ep_pif0[2].TxDataK[0], apci_top.ep_pif0[2].TxData[7:0]}      = o_phy_2_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[2].TxData9[1], apci_top.ep_pif0[2].TxDataK[1], apci_top.ep_pif0[2].TxData[15:8]}     = o_phy_2_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[2].TxData9[2], apci_top.ep_pif0[2].TxDataK[2], apci_top.ep_pif0[2].TxData[23:16]}    = o_phy_2_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[2].TxData9[3], apci_top.ep_pif0[2].TxDataK[3], apci_top.ep_pif0[2].TxData[31:24]}    = o_phy_2_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[3].TxData9[0], apci_top.ep_pif0[3].TxDataK[0], apci_top.ep_pif0[3].TxData[7:0]}      = o_phy_3_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[3].TxData9[1], apci_top.ep_pif0[3].TxDataK[1], apci_top.ep_pif0[3].TxData[15:8]}     = o_phy_3_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[3].TxData9[2], apci_top.ep_pif0[3].TxDataK[2], apci_top.ep_pif0[3].TxData[23:16]}    = o_phy_3_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[3].TxData9[3], apci_top.ep_pif0[3].TxDataK[3], apci_top.ep_pif0[3].TxData[31:24]}    = o_phy_3_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[4].TxData9[0], apci_top.ep_pif0[4].TxDataK[0], apci_top.ep_pif0[4].TxData[7:0]}      = o_phy_4_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[4].TxData9[1], apci_top.ep_pif0[4].TxDataK[1], apci_top.ep_pif0[4].TxData[15:8]}     = o_phy_4_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[4].TxData9[2], apci_top.ep_pif0[4].TxDataK[2], apci_top.ep_pif0[4].TxData[23:16]}    = o_phy_4_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[4].TxData9[3], apci_top.ep_pif0[4].TxDataK[3], apci_top.ep_pif0[4].TxData[31:24]}    = o_phy_4_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[5].TxData9[0], apci_top.ep_pif0[5].TxDataK[0], apci_top.ep_pif0[5].TxData[7:0]}      = o_phy_5_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[5].TxData9[1], apci_top.ep_pif0[5].TxDataK[1], apci_top.ep_pif0[5].TxData[15:8]}     = o_phy_5_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[5].TxData9[2], apci_top.ep_pif0[5].TxDataK[2], apci_top.ep_pif0[5].TxData[23:16]}    = o_phy_5_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[5].TxData9[3], apci_top.ep_pif0[5].TxDataK[3], apci_top.ep_pif0[5].TxData[31:24]}    = o_phy_5_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[6].TxData9[0], apci_top.ep_pif0[6].TxDataK[0], apci_top.ep_pif0[6].TxData[7:0]}      = o_phy_6_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[6].TxData9[1], apci_top.ep_pif0[6].TxDataK[1], apci_top.ep_pif0[6].TxData[15:8]}     = o_phy_6_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[6].TxData9[2], apci_top.ep_pif0[6].TxDataK[2], apci_top.ep_pif0[6].TxData[23:16]}    = o_phy_6_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[6].TxData9[3], apci_top.ep_pif0[6].TxDataK[3], apci_top.ep_pif0[6].TxData[31:24]}    = o_phy_6_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif0[7].TxData9[0], apci_top.ep_pif0[7].TxDataK[0], apci_top.ep_pif0[7].TxData[7:0]}      = o_phy_7_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif0[7].TxData9[1], apci_top.ep_pif0[7].TxDataK[1], apci_top.ep_pif0[7].TxData[15:8]}     = o_phy_7_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif0[7].TxData9[2], apci_top.ep_pif0[7].TxDataK[2], apci_top.ep_pif0[7].TxData[23:16]}    = o_phy_7_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif0[7].TxData9[3], apci_top.ep_pif0[7].TxDataK[3], apci_top.ep_pif0[7].TxData[31:24]}    = o_phy_7_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[0].TxData9[0], apci_top.ep_pif1[0].TxDataK[0], apci_top.ep_pif1[0].TxData[7:0]}      = o_phy_8_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif1[0].TxData9[1], apci_top.ep_pif1[0].TxDataK[1], apci_top.ep_pif1[0].TxData[15:8]}     = o_phy_8_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif1[0].TxData9[2], apci_top.ep_pif1[0].TxDataK[2], apci_top.ep_pif1[0].TxData[23:16]}    = o_phy_8_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif1[0].TxData9[3], apci_top.ep_pif1[0].TxDataK[3], apci_top.ep_pif1[0].TxData[31:24]}    = o_phy_8_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[1].TxData9[0], apci_top.ep_pif1[1].TxDataK[0], apci_top.ep_pif1[1].TxData[7:0]}      = o_phy_9_pipe_TxData[9:0]    ;
            assign {apci_top.ep_pif1[1].TxData9[1], apci_top.ep_pif1[1].TxDataK[1], apci_top.ep_pif1[1].TxData[15:8]}     = o_phy_9_pipe_TxData[19:10]  ;
            assign {apci_top.ep_pif1[1].TxData9[2], apci_top.ep_pif1[1].TxDataK[2], apci_top.ep_pif1[1].TxData[23:16]}    = o_phy_9_pipe_TxData[29:20]  ;
            assign {apci_top.ep_pif1[1].TxData9[3], apci_top.ep_pif1[1].TxDataK[3], apci_top.ep_pif1[1].TxData[31:24]}    = o_phy_9_pipe_TxData[39:30]  ;
            assign {apci_top.ep_pif1[2].TxData9[0], apci_top.ep_pif1[2].TxDataK[0], apci_top.ep_pif1[2].TxData[7:0]}   = o_phy_10_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[2].TxData9[1], apci_top.ep_pif1[2].TxDataK[1], apci_top.ep_pif1[2].TxData[15:8]}  = o_phy_10_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[2].TxData9[2], apci_top.ep_pif1[2].TxDataK[2], apci_top.ep_pif1[2].TxData[23:16]} = o_phy_10_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[2].TxData9[3], apci_top.ep_pif1[2].TxDataK[3], apci_top.ep_pif1[2].TxData[31:24]} = o_phy_10_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[3].TxData9[0], apci_top.ep_pif1[3].TxDataK[0], apci_top.ep_pif1[3].TxData[7:0]}   = o_phy_11_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[3].TxData9[1], apci_top.ep_pif1[3].TxDataK[1], apci_top.ep_pif1[3].TxData[15:8]}  = o_phy_11_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[3].TxData9[2], apci_top.ep_pif1[3].TxDataK[2], apci_top.ep_pif1[3].TxData[23:16]} = o_phy_11_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[3].TxData9[3], apci_top.ep_pif1[3].TxDataK[3], apci_top.ep_pif1[3].TxData[31:24]} = o_phy_11_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[4].TxData9[0], apci_top.ep_pif1[4].TxDataK[0], apci_top.ep_pif1[4].TxData[7:0]}   = o_phy_12_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[4].TxData9[1], apci_top.ep_pif1[4].TxDataK[1], apci_top.ep_pif1[4].TxData[15:8]}  = o_phy_12_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[4].TxData9[2], apci_top.ep_pif1[4].TxDataK[2], apci_top.ep_pif1[4].TxData[23:16]} = o_phy_12_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[4].TxData9[3], apci_top.ep_pif1[4].TxDataK[3], apci_top.ep_pif1[4].TxData[31:24]} = o_phy_12_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[5].TxData9[0], apci_top.ep_pif1[5].TxDataK[0], apci_top.ep_pif1[5].TxData[7:0]}   = o_phy_13_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[5].TxData9[1], apci_top.ep_pif1[5].TxDataK[1], apci_top.ep_pif1[5].TxData[15:8]}  = o_phy_13_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[5].TxData9[2], apci_top.ep_pif1[5].TxDataK[2], apci_top.ep_pif1[5].TxData[23:16]} = o_phy_13_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[5].TxData9[3], apci_top.ep_pif1[5].TxDataK[3], apci_top.ep_pif1[5].TxData[31:24]} = o_phy_13_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[6].TxData9[0], apci_top.ep_pif1[6].TxDataK[0], apci_top.ep_pif1[6].TxData[7:0]}   = o_phy_14_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[6].TxData9[1], apci_top.ep_pif1[6].TxDataK[1], apci_top.ep_pif1[6].TxData[15:8]}  = o_phy_14_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[6].TxData9[2], apci_top.ep_pif1[6].TxDataK[2], apci_top.ep_pif1[6].TxData[23:16]} = o_phy_14_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[6].TxData9[3], apci_top.ep_pif1[6].TxDataK[3], apci_top.ep_pif1[6].TxData[31:24]} = o_phy_14_pipe_TxData[39:30] ;
            assign {apci_top.ep_pif1[7].TxData9[0], apci_top.ep_pif1[7].TxDataK[0], apci_top.ep_pif1[7].TxData[7:0]}   = o_phy_15_pipe_TxData[9:0]   ;
            assign {apci_top.ep_pif1[7].TxData9[1], apci_top.ep_pif1[7].TxDataK[1], apci_top.ep_pif1[7].TxData[15:8]}  = o_phy_15_pipe_TxData[19:10] ;
            assign {apci_top.ep_pif1[7].TxData9[2], apci_top.ep_pif1[7].TxDataK[2], apci_top.ep_pif1[7].TxData[23:16]} = o_phy_15_pipe_TxData[29:20] ;
            assign {apci_top.ep_pif1[7].TxData9[3], apci_top.ep_pif1[7].TxDataK[3], apci_top.ep_pif1[7].TxData[31:24]} = o_phy_15_pipe_TxData[39:30] ;

            assign i_phy_0_pipe_RxData[9:0]    = {apci_top.ep_pif0[0].RxData9[0], apci_top.ep_pif0[0].RxDataK[0], apci_top.ep_pif0[0].RxData[7:0]}      ;
            assign i_phy_0_pipe_RxData[19:10]  = {apci_top.ep_pif0[0].RxData9[1], apci_top.ep_pif0[0].RxDataK[1], apci_top.ep_pif0[0].RxData[15:8]}     ;
            assign i_phy_0_pipe_RxData[29:20]  = {apci_top.ep_pif0[0].RxData9[2], apci_top.ep_pif0[0].RxDataK[2], apci_top.ep_pif0[0].RxData[23:16]}    ;
            assign i_phy_0_pipe_RxData[39:30]  = {apci_top.ep_pif0[0].RxData9[3], apci_top.ep_pif0[0].RxDataK[3], apci_top.ep_pif0[0].RxData[31:24]}    ;
            assign i_phy_1_pipe_RxData[9:0]    = {apci_top.ep_pif0[1].RxData9[0], apci_top.ep_pif0[1].RxDataK[0], apci_top.ep_pif0[1].RxData[7:0]}      ;
            assign i_phy_1_pipe_RxData[19:10]  = {apci_top.ep_pif0[1].RxData9[1], apci_top.ep_pif0[1].RxDataK[1], apci_top.ep_pif0[1].RxData[15:8]}     ;
            assign i_phy_1_pipe_RxData[29:20]  = {apci_top.ep_pif0[1].RxData9[2], apci_top.ep_pif0[1].RxDataK[2], apci_top.ep_pif0[1].RxData[23:16]}    ;
            assign i_phy_1_pipe_RxData[39:30]  = {apci_top.ep_pif0[1].RxData9[3], apci_top.ep_pif0[1].RxDataK[3], apci_top.ep_pif0[1].RxData[31:24]}    ;
            assign i_phy_2_pipe_RxData[9:0]    = {apci_top.ep_pif0[2].RxData9[0], apci_top.ep_pif0[2].RxDataK[0], apci_top.ep_pif0[2].RxData[7:0]}      ;
            assign i_phy_2_pipe_RxData[19:10]  = {apci_top.ep_pif0[2].RxData9[1], apci_top.ep_pif0[2].RxDataK[1], apci_top.ep_pif0[2].RxData[15:8]}     ;
            assign i_phy_2_pipe_RxData[29:20]  = {apci_top.ep_pif0[2].RxData9[2], apci_top.ep_pif0[2].RxDataK[2], apci_top.ep_pif0[2].RxData[23:16]}    ;
            assign i_phy_2_pipe_RxData[39:30]  = {apci_top.ep_pif0[2].RxData9[3], apci_top.ep_pif0[2].RxDataK[3], apci_top.ep_pif0[2].RxData[31:24]}    ;
            assign i_phy_3_pipe_RxData[9:0]    = {apci_top.ep_pif0[3].RxData9[0], apci_top.ep_pif0[3].RxDataK[0], apci_top.ep_pif0[3].RxData[7:0]}      ;
            assign i_phy_3_pipe_RxData[19:10]  = {apci_top.ep_pif0[3].RxData9[1], apci_top.ep_pif0[3].RxDataK[1], apci_top.ep_pif0[3].RxData[15:8]}     ;
            assign i_phy_3_pipe_RxData[29:20]  = {apci_top.ep_pif0[3].RxData9[2], apci_top.ep_pif0[3].RxDataK[2], apci_top.ep_pif0[3].RxData[23:16]}    ;
            assign i_phy_3_pipe_RxData[39:30]  = {apci_top.ep_pif0[3].RxData9[3], apci_top.ep_pif0[3].RxDataK[3], apci_top.ep_pif0[3].RxData[31:24]}    ;
            assign i_phy_4_pipe_RxData[9:0]    = {apci_top.ep_pif0[4].RxData9[0], apci_top.ep_pif0[4].RxDataK[0], apci_top.ep_pif0[4].RxData[7:0]}      ;
            assign i_phy_4_pipe_RxData[19:10]  = {apci_top.ep_pif0[4].RxData9[1], apci_top.ep_pif0[4].RxDataK[1], apci_top.ep_pif0[4].RxData[15:8]}     ;
            assign i_phy_4_pipe_RxData[29:20]  = {apci_top.ep_pif0[4].RxData9[2], apci_top.ep_pif0[4].RxDataK[2], apci_top.ep_pif0[4].RxData[23:16]}    ;
            assign i_phy_4_pipe_RxData[39:30]  = {apci_top.ep_pif0[4].RxData9[3], apci_top.ep_pif0[4].RxDataK[3], apci_top.ep_pif0[4].RxData[31:24]}    ;
            assign i_phy_5_pipe_RxData[9:0]    = {apci_top.ep_pif0[5].RxData9[0], apci_top.ep_pif0[5].RxDataK[0], apci_top.ep_pif0[5].RxData[7:0]}      ;
            assign i_phy_5_pipe_RxData[19:10]  = {apci_top.ep_pif0[5].RxData9[1], apci_top.ep_pif0[5].RxDataK[1], apci_top.ep_pif0[5].RxData[15:8]}     ;
            assign i_phy_5_pipe_RxData[29:20]  = {apci_top.ep_pif0[5].RxData9[2], apci_top.ep_pif0[5].RxDataK[2], apci_top.ep_pif0[5].RxData[23:16]}    ;
            assign i_phy_5_pipe_RxData[39:30]  = {apci_top.ep_pif0[5].RxData9[3], apci_top.ep_pif0[5].RxDataK[3], apci_top.ep_pif0[5].RxData[31:24]}    ;
            assign i_phy_6_pipe_RxData[9:0]    = {apci_top.ep_pif0[6].RxData9[0], apci_top.ep_pif0[6].RxDataK[0], apci_top.ep_pif0[6].RxData[7:0]}      ;
            assign i_phy_6_pipe_RxData[19:10]  = {apci_top.ep_pif0[6].RxData9[1], apci_top.ep_pif0[6].RxDataK[1], apci_top.ep_pif0[6].RxData[15:8]}     ;
            assign i_phy_6_pipe_RxData[29:20]  = {apci_top.ep_pif0[6].RxData9[2], apci_top.ep_pif0[6].RxDataK[2], apci_top.ep_pif0[6].RxData[23:16]}    ;
            assign i_phy_6_pipe_RxData[39:30]  = {apci_top.ep_pif0[6].RxData9[3], apci_top.ep_pif0[6].RxDataK[3], apci_top.ep_pif0[6].RxData[31:24]}    ;
            assign i_phy_7_pipe_RxData[9:0]    = {apci_top.ep_pif0[7].RxData9[0], apci_top.ep_pif0[7].RxDataK[0], apci_top.ep_pif0[7].RxData[7:0]}      ;
            assign i_phy_7_pipe_RxData[19:10]  = {apci_top.ep_pif0[7].RxData9[1], apci_top.ep_pif0[7].RxDataK[1], apci_top.ep_pif0[7].RxData[15:8]}     ;
            assign i_phy_7_pipe_RxData[29:20]  = {apci_top.ep_pif0[7].RxData9[2], apci_top.ep_pif0[7].RxDataK[2], apci_top.ep_pif0[7].RxData[23:16]}    ;
            assign i_phy_7_pipe_RxData[39:30]  = {apci_top.ep_pif0[7].RxData9[3], apci_top.ep_pif0[7].RxDataK[3], apci_top.ep_pif0[7].RxData[31:24]}    ;
            assign i_phy_8_pipe_RxData[9:0]    = {apci_top.ep_pif1[0].RxData9[0], apci_top.ep_pif1[0].RxDataK[0], apci_top.ep_pif1[0].RxData[7:0]}      ;
            assign i_phy_8_pipe_RxData[19:10]  = {apci_top.ep_pif1[0].RxData9[1], apci_top.ep_pif1[0].RxDataK[1], apci_top.ep_pif1[0].RxData[15:8]}     ;
            assign i_phy_8_pipe_RxData[29:20]  = {apci_top.ep_pif1[0].RxData9[2], apci_top.ep_pif1[0].RxDataK[2], apci_top.ep_pif1[0].RxData[23:16]}    ;
            assign i_phy_8_pipe_RxData[39:30]  = {apci_top.ep_pif1[0].RxData9[3], apci_top.ep_pif1[0].RxDataK[3], apci_top.ep_pif1[0].RxData[31:24]}    ;
            assign i_phy_9_pipe_RxData[9:0]    = {apci_top.ep_pif1[1].RxData9[0], apci_top.ep_pif1[1].RxDataK[0], apci_top.ep_pif1[1].RxData[7:0]}      ;
            assign i_phy_9_pipe_RxData[19:10]  = {apci_top.ep_pif1[1].RxData9[1], apci_top.ep_pif1[1].RxDataK[1], apci_top.ep_pif1[1].RxData[15:8]}     ;
            assign i_phy_9_pipe_RxData[29:20]  = {apci_top.ep_pif1[1].RxData9[2], apci_top.ep_pif1[1].RxDataK[2], apci_top.ep_pif1[1].RxData[23:16]}    ;
            assign i_phy_9_pipe_RxData[39:30]  = {apci_top.ep_pif1[1].RxData9[3], apci_top.ep_pif1[1].RxDataK[3], apci_top.ep_pif1[1].RxData[31:24]}    ;
            assign i_phy_10_pipe_RxData[9:0]   = {apci_top.ep_pif1[2].RxData9[0], apci_top.ep_pif1[2].RxDataK[0], apci_top.ep_pif1[2].RxData[7:0]}   ;
            assign i_phy_10_pipe_RxData[19:10] = {apci_top.ep_pif1[2].RxData9[1], apci_top.ep_pif1[2].RxDataK[1], apci_top.ep_pif1[2].RxData[15:8]}  ;
            assign i_phy_10_pipe_RxData[29:20] = {apci_top.ep_pif1[2].RxData9[2], apci_top.ep_pif1[2].RxDataK[2], apci_top.ep_pif1[2].RxData[23:16]} ;
            assign i_phy_10_pipe_RxData[39:30] = {apci_top.ep_pif1[2].RxData9[3], apci_top.ep_pif1[2].RxDataK[3], apci_top.ep_pif1[2].RxData[31:24]} ;
            assign i_phy_11_pipe_RxData[9:0]   = {apci_top.ep_pif1[3].RxData9[0], apci_top.ep_pif1[3].RxDataK[0], apci_top.ep_pif1[3].RxData[7:0]}   ;
            assign i_phy_11_pipe_RxData[19:10] = {apci_top.ep_pif1[3].RxData9[1], apci_top.ep_pif1[3].RxDataK[1], apci_top.ep_pif1[3].RxData[15:8]}  ;
            assign i_phy_11_pipe_RxData[29:20] = {apci_top.ep_pif1[3].RxData9[2], apci_top.ep_pif1[3].RxDataK[2], apci_top.ep_pif1[3].RxData[23:16]} ;
            assign i_phy_11_pipe_RxData[39:30] = {apci_top.ep_pif1[3].RxData9[3], apci_top.ep_pif1[3].RxDataK[3], apci_top.ep_pif1[3].RxData[31:24]} ;
            assign i_phy_12_pipe_RxData[9:0]   = {apci_top.ep_pif1[4].RxData9[0], apci_top.ep_pif1[4].RxDataK[0], apci_top.ep_pif1[4].RxData[7:0]}   ;
            assign i_phy_12_pipe_RxData[19:10] = {apci_top.ep_pif1[4].RxData9[1], apci_top.ep_pif1[4].RxDataK[1], apci_top.ep_pif1[4].RxData[15:8]}  ;
            assign i_phy_12_pipe_RxData[29:20] = {apci_top.ep_pif1[4].RxData9[2], apci_top.ep_pif1[4].RxDataK[2], apci_top.ep_pif1[4].RxData[23:16]} ;
            assign i_phy_12_pipe_RxData[39:30] = {apci_top.ep_pif1[4].RxData9[3], apci_top.ep_pif1[4].RxDataK[3], apci_top.ep_pif1[4].RxData[31:24]} ;
            assign i_phy_13_pipe_RxData[9:0]   = {apci_top.ep_pif1[5].RxData9[0], apci_top.ep_pif1[5].RxDataK[0], apci_top.ep_pif1[5].RxData[7:0]}   ;
            assign i_phy_13_pipe_RxData[19:10] = {apci_top.ep_pif1[5].RxData9[1], apci_top.ep_pif1[5].RxDataK[1], apci_top.ep_pif1[5].RxData[15:8]}  ;
            assign i_phy_13_pipe_RxData[29:20] = {apci_top.ep_pif1[5].RxData9[2], apci_top.ep_pif1[5].RxDataK[2], apci_top.ep_pif1[5].RxData[23:16]} ;
            assign i_phy_13_pipe_RxData[39:30] = {apci_top.ep_pif1[5].RxData9[3], apci_top.ep_pif1[5].RxDataK[3], apci_top.ep_pif1[5].RxData[31:24]} ;
            assign i_phy_14_pipe_RxData[9:0]   = {apci_top.ep_pif1[6].RxData9[0], apci_top.ep_pif1[6].RxDataK[0], apci_top.ep_pif1[6].RxData[7:0]}   ;
            assign i_phy_14_pipe_RxData[19:10] = {apci_top.ep_pif1[6].RxData9[1], apci_top.ep_pif1[6].RxDataK[1], apci_top.ep_pif1[6].RxData[15:8]}  ;
            assign i_phy_14_pipe_RxData[29:20] = {apci_top.ep_pif1[6].RxData9[2], apci_top.ep_pif1[6].RxDataK[2], apci_top.ep_pif1[6].RxData[23:16]} ;
            assign i_phy_14_pipe_RxData[39:30] = {apci_top.ep_pif1[6].RxData9[3], apci_top.ep_pif1[6].RxDataK[3], apci_top.ep_pif1[6].RxData[31:24]} ;
            assign i_phy_15_pipe_RxData[9:0]   = {apci_top.ep_pif1[7].RxData9[0], apci_top.ep_pif1[7].RxDataK[0], apci_top.ep_pif1[7].RxData[7:0]}   ;
            assign i_phy_15_pipe_RxData[19:10] = {apci_top.ep_pif1[7].RxData9[1], apci_top.ep_pif1[7].RxDataK[1], apci_top.ep_pif1[7].RxData[15:8]}  ;
            assign i_phy_15_pipe_RxData[29:20] = {apci_top.ep_pif1[7].RxData9[2], apci_top.ep_pif1[7].RxDataK[2], apci_top.ep_pif1[7].RxData[23:16]} ;
            assign i_phy_15_pipe_RxData[39:30] = {apci_top.ep_pif1[7].RxData9[3], apci_top.ep_pif1[7].RxDataK[3], apci_top.ep_pif1[7].RxData[31:24]} ;
    

            initial
            begin
                force apci_top.ep_pif0[0].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[1].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[2].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[3].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[4].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[5].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[6].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif0[7].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[0].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[1].PclkChangeOk_for_Width  =  1;
                force apci_top.ep_pif1[2].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[3].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[4].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[5].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[6].PclkChangeOk_for_Width =  1;
                force apci_top.ep_pif1[7].PclkChangeOk_for_Width =  1;
            end
`endif
pcie8x8x pcie_ed_sim (
.clk_clk     (refclk0),
.reset_reset (~resetn),

.intel_pcie_rtile_mcdma_0_refclk0_clk                                       ( refclk0                         ), // input,    width = 1,                  refclk0.clk
.intel_pcie_rtile_mcdma_0_refclk1_clk                                       ( refclk1                         ), // input,    width = 1,                  refclk1.clk
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in0                               ( cxl_rx_n[ 0]                    ), // input,    width = 1,               hip_serial.rx_n_in0
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in1                               ( cxl_rx_n[ 1]                    ), // input,    width = 1,                         .rx_n_in1
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in2                               ( cxl_rx_n[ 2]                    ), // input,    width = 1,                         .rx_n_in2
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in3                               ( cxl_rx_n[ 3]                    ), // input,    width = 1,                         .rx_n_in3
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in4                               ( cxl_rx_n[ 4]                    ), // input,    width = 1,                         .rx_n_in4
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in5                               ( cxl_rx_n[ 5]                    ), // input,    width = 1,                         .rx_n_in5
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in6                               ( cxl_rx_n[ 6]                    ), // input,    width = 1,                         .rx_n_in6
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in7                               ( cxl_rx_n[ 7]                    ), // input,    width = 1,                         .rx_n_in7
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in8                               ( cxl_rx_n[ 8]                    ), // input,    width = 1,                         .rx_n_in8
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in9                               ( cxl_rx_n[ 9]                    ), // input,    width = 1,                         .rx_n_in9
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in10                              ( cxl_rx_n[10]                    ), // input,    width = 1,                         .rx_n_in10
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in11                              ( cxl_rx_n[11]                    ), // input,    width = 1,                         .rx_n_in11
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in12                              ( cxl_rx_n[12]                    ), // input,    width = 1,                         .rx_n_in12
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in13                              ( cxl_rx_n[13]                    ), // input,    width = 1,                         .rx_n_in13
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in14                              ( cxl_rx_n[14]                    ), // input,    width = 1,                         .rx_n_in14
.intel_pcie_rtile_mcdma_0_hip_serial_rx_n_in15                              ( cxl_rx_n[15]                    ), // input,    width = 1,                         .rx_n_in15
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in0                               ( cxl_rx_p[ 0]                    ), // input,    width = 1,                         .rx_p_in0
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in1                               ( cxl_rx_p[ 1]                    ), // input,    width = 1,                         .rx_p_in1
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in2                               ( cxl_rx_p[ 2]                    ), // input,    width = 1,                         .rx_p_in2
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in3                               ( cxl_rx_p[ 3]                    ), // input,    width = 1,                         .rx_p_in3
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in4                               ( cxl_rx_p[ 4]                    ), // input,    width = 1,                         .rx_p_in4
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in5                               ( cxl_rx_p[ 5]                    ), // input,    width = 1,                         .rx_p_in5
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in6                               ( cxl_rx_p[ 6]                    ), // input,    width = 1,                         .rx_p_in6
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in7                               ( cxl_rx_p[ 7]                    ), // input,    width = 1,                         .rx_p_in7
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in8                               ( cxl_rx_p[ 8]                    ), // input,    width = 1,                         .rx_p_in8
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in9                               ( cxl_rx_p[ 9]                    ), // input,    width = 1,                         .rx_p_in9
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in10                              ( cxl_rx_p[10]                    ), // input,    width = 1,                         .rx_p_in10
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in11                              ( cxl_rx_p[11]                    ), // input,    width = 1,                         .rx_p_in11
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in12                              ( cxl_rx_p[12]                    ), // input,    width = 1,                         .rx_p_in12
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in13                              ( cxl_rx_p[13]                    ), // input,    width = 1,                         .rx_p_in13
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in14                              ( cxl_rx_p[14]                    ), // input,    width = 1,                         .rx_p_in14
.intel_pcie_rtile_mcdma_0_hip_serial_rx_p_in15                              ( cxl_rx_p[15]                    ), // input,    width = 1,                         .rx_p_in15
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out0                              ( cxl_tx_n[ 0]                    ), // output,    width = 1,                         .tx_n_out0
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out1                              ( cxl_tx_n[ 1]                    ), // output,    width = 1,                         .tx_n_out1
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out2                              ( cxl_tx_n[ 2]                    ), // output,    width = 1,                         .tx_n_out2
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out3                              ( cxl_tx_n[ 3]                    ), // output,    width = 1,                         .tx_n_out3
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out4                              ( cxl_tx_n[ 4]                    ), // output,    width = 1,                         .tx_n_out4
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out5                              ( cxl_tx_n[ 5]                    ), // output,    width = 1,                         .tx_n_out5
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out6                              ( cxl_tx_n[ 6]                    ), // output,    width = 1,                         .tx_n_out6
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out7                              ( cxl_tx_n[ 7]                    ), // output,    width = 1,                         .tx_n_out7
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out8                              ( cxl_tx_n[ 8]                    ), // output,    width = 1,                         .tx_n_out8
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out9                              ( cxl_tx_n[ 9]                    ), // output,    width = 1,                         .tx_n_out9
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out10                             ( cxl_tx_n[10]                    ), // output,    width = 1,                         .tx_n_out10
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out11                             ( cxl_tx_n[11]                    ), // output,    width = 1,                         .tx_n_out11
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out12                             ( cxl_tx_n[12]                    ), // output,    width = 1,                         .tx_n_out12
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out13                             ( cxl_tx_n[13]                    ), // output,    width = 1,                         .tx_n_out13
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out14                             ( cxl_tx_n[14]                    ), // output,    width = 1,                         .tx_n_out14
.intel_pcie_rtile_mcdma_0_hip_serial_tx_n_out15                             ( cxl_tx_n[15]                    ), // output,    width = 1,                         .tx_n_out15
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out0                              ( cxl_tx_p[ 0]                    ), // output,    width = 1,                         .tx_p_out0
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out1                              ( cxl_tx_p[ 1]                    ), // output,    width = 1,                         .tx_p_out1
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out2                              ( cxl_tx_p[ 2]                    ), // output,    width = 1,                         .tx_p_out2
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out3                              ( cxl_tx_p[ 3]                    ), // output,    width = 1,                         .tx_p_out3
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out4                              ( cxl_tx_p[ 4]                    ), // output,    width = 1,                         .tx_p_out4
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out5                              ( cxl_tx_p[ 5]                    ), // output,    width = 1,                         .tx_p_out5
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out6                              ( cxl_tx_p[ 6]                    ), // output,    width = 1,                         .tx_p_out6
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out7                              ( cxl_tx_p[ 7]                    ), // output,    width = 1,                         .tx_p_out7
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out8                              ( cxl_tx_p[ 8]                    ), // output,    width = 1,                         .tx_p_out8
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out9                              ( cxl_tx_p[ 9]                    ), // output,    width = 1,                         .tx_p_out9
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out10                             ( cxl_tx_p[10]                    ), // output,    width = 1,                         .tx_p_out10
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out11                             ( cxl_tx_p[11]                    ), // output,    width = 1,                         .tx_p_out11
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out12                             ( cxl_tx_p[12]                    ), // output,    width = 1,                         .tx_p_out12
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out13                             ( cxl_tx_p[13]                    ), // output,    width = 1,                         .tx_p_out13
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out14                             ( cxl_tx_p[14]                    ), // output,    width = 1,                         .tx_p_out14
.intel_pcie_rtile_mcdma_0_hip_serial_tx_p_out15                             ( cxl_tx_p[15]                    ), // output,    width = 1,                         .tx_p_out15
.intel_pcie_rtile_mcdma_0_fastp_pcie_p0_lane_rst_n                          ( phy_sys_ial_0__pipe_Reset_l     ), // output,    width = 1,              fastp_pcie_.p0_lane_rst_n
.intel_pcie_rtile_mcdma_0_fastp_pcie_p1_lane_rst_n                          (                                 ), // output,    width = 1,                         .p1_lane_rst_n
.intel_pcie_rtile_mcdma_0_fastp_pcie_p2_lane_rst_n                          (                                 ), // output,    width = 1,                         .p2_lane_rst_n
.intel_pcie_rtile_mcdma_0_fastp_pcie_p3_lane_rst_n                          (                                 ), // output,    width = 1,                         .p3_lane_rst_n
.intel_pcie_rtile_mcdma_0_fastp_pcie_l0_pipe_clk                            ( o_phy_0_pipe_PCLK               ), // output,    width = 1,                         .l0_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l1_pipe_clk                            ( o_phy_1_pipe_PCLK               ), // output,    width = 1,                         .l1_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l2_pipe_clk                            ( o_phy_2_pipe_PCLK               ), // output,    width = 1,                         .l2_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l3_pipe_clk                            ( o_phy_3_pipe_PCLK               ), // output,    width = 1,                         .l3_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l4_pipe_clk                            ( o_phy_4_pipe_PCLK               ), // output,    width = 1,                         .l4_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l5_pipe_clk                            ( o_phy_5_pipe_PCLK               ), // output,    width = 1,                         .l5_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l6_pipe_clk                            ( o_phy_6_pipe_PCLK               ), // output,    width = 1,                         .l6_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l7_pipe_clk                            ( o_phy_7_pipe_PCLK               ), // output,    width = 1,                         .l7_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l8_pipe_clk                            ( o_phy_8_pipe_PCLK               ), // output,    width = 1,                         .l8_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l9_pipe_clk                            ( o_phy_9_pipe_PCLK               ), // output,    width = 1,                         .l9_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l10_pipe_clk                           ( o_phy_10_pipe_PCLK              ), // output,    width = 1,                         .l10_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l11_pipe_clk                           ( o_phy_11_pipe_PCLK              ), // output,    width = 1,                         .l11_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l12_pipe_clk                           ( o_phy_12_pipe_PCLK              ), // output,    width = 1,                         .l12_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l13_pipe_clk                           ( o_phy_13_pipe_PCLK              ), // output,    width = 1,                         .l13_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l14_pipe_clk                           ( o_phy_14_pipe_PCLK              ), // output,    width = 1,                         .l14_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_l15_pipe_clk                           ( o_phy_15_pipe_PCLK              ), // output,    width = 1,                         .l15_pipe_clk
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_o          ( o_phy_0_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch0_.ch0_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclk_rate_o           ( o_phy_0_pipe_PCLKRate           ), // output,    width = 3,                         .ch0_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_powerdown_o           ( o_phy_0_pipe_PowerDown          ), // output,    width = 4,                         .ch0_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rate_o                ( o_phy_0_pipe_Rate               ), // output,    width = 3,                         .ch0_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandby_o           ( o_phy_0_pipe_RxStandby          ), // output,    width = 1,                         .ch0_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxwidth_o             ( o_phy_0_pipe_RxWidth            ), // output,    width = 2,                         .ch0_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdata_o              ( o_phy_0_pipe_TxData             ), // output,   width = 40,                         .ch0_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdatavalid_o         ( o_phy_0_pipe_TxDataValid        ), // output,    width = 1,                         .ch0_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txdetectrx_loopback_o ( o_phy_0_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch0_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txelecidle_o          ( o_phy_0_pipe_TxElecIdle         ), // output,    width = 4,                         .ch0_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_width_o               ( o_phy_0_pipe_Width              ), // output,    width = 2,                         .ch0_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_disable_o  ( o_phy_0_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch0_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_txcmnmode_disable_o   ( o_phy_0_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch0_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxtermination_o       ( o_phy_0_pipe_RxTermination      ), // output,    width = 1,                         .ch0_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_srisenable_o          ( o_phy_0_pipe_srisenable         ), // output,    width = 1,                         .ch0_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeack_o       ( o_phy_0_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch0_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_messagebus_i          ( i_phy_0_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch0_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_phystatus_i           ( i_phy_0_pipe_PhyStatus          ), // input,    width = 1,                         .ch0_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxdata_i              ( i_phy_0_pipe_RxData             ), // input,   width = 40,                         .ch0_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxelecidle_i          ( i_phy_0_pipe_RxElecIdle         ), // input,    width = 1,                         .ch0_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstandbystatus_i     ( i_phy_0_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch0_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxstatus_i            ( i_phy_0_pipe_RxStatus           ), // input,    width = 3,                         .ch0_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_rxvalid_i             ( i_phy_0_pipe_RxValid            ), // input,    width = 1,                         .ch0_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch0_ch0_pclkchangeok_i        ( i_phy_0_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch0_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_o          ( o_phy_1_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch1_.ch1_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclk_rate_o           ( o_phy_1_pipe_PCLKRate           ), // output,    width = 3,                         .ch1_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_powerdown_o           ( o_phy_1_pipe_PowerDown          ), // output,    width = 4,                         .ch1_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rate_o                ( o_phy_1_pipe_Rate               ), // output,    width = 3,                         .ch1_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandby_o           ( o_phy_1_pipe_RxStandby          ), // output,    width = 1,                         .ch1_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxwidth_o             ( o_phy_1_pipe_RxWidth            ), // output,    width = 2,                         .ch1_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdata_o              ( o_phy_1_pipe_TxData             ), // output,   width = 40,                         .ch1_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdatavalid_o         ( o_phy_1_pipe_TxDataValid        ), // output,    width = 1,                         .ch1_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txdetectrx_loopback_o ( o_phy_1_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch1_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txelecidle_o          ( o_phy_1_pipe_TxElecIdle         ), // output,    width = 4,                         .ch1_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_width_o               ( o_phy_1_pipe_Width              ), // output,    width = 2,                         .ch1_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_disable_o  ( o_phy_1_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch1_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_txcmnmode_disable_o   ( o_phy_1_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch1_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxtermination_o       ( o_phy_1_pipe_RxTermination      ), // output,    width = 1,                         .ch1_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_srisenable_o          ( o_phy_1_pipe_srisenable         ), // output,    width = 1,                         .ch1_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeack_o       ( o_phy_1_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch1_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_messagebus_i          ( i_phy_1_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch1_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_phystatus_i           ( i_phy_1_pipe_PhyStatus          ), // input,    width = 1,                         .ch1_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxdata_i              ( i_phy_1_pipe_RxData             ), // input,   width = 40,                         .ch1_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxelecidle_i          ( i_phy_1_pipe_RxElecIdle         ), // input,    width = 1,                         .ch1_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstandbystatus_i     ( i_phy_1_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch1_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxstatus_i            ( i_phy_1_pipe_RxStatus           ), // input,    width = 3,                         .ch1_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_rxvalid_i             ( i_phy_1_pipe_RxValid            ), // input,    width = 1,                         .ch1_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch1_ch1_pclkchangeok_i        ( i_phy_1_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch1_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_o          ( o_phy_2_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch2_.ch2_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclk_rate_o           ( o_phy_2_pipe_PCLKRate           ), // output,    width = 3,                         .ch2_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_powerdown_o           ( o_phy_2_pipe_PowerDown          ), // output,    width = 4,                         .ch2_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rate_o                ( o_phy_2_pipe_Rate               ), // output,    width = 3,                         .ch2_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandby_o           ( o_phy_2_pipe_RxStandby          ), // output,    width = 1,                         .ch2_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxwidth_o             ( o_phy_2_pipe_RxWidth            ), // output,    width = 2,                         .ch2_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdata_o              ( o_phy_2_pipe_TxData             ), // output,   width = 40,                         .ch2_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdatavalid_o         ( o_phy_2_pipe_TxDataValid        ), // output,    width = 1,                         .ch2_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txdetectrx_loopback_o ( o_phy_2_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch2_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txelecidle_o          ( o_phy_2_pipe_TxElecIdle         ), // output,    width = 4,                         .ch2_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_width_o               ( o_phy_2_pipe_Width              ), // output,    width = 2,                         .ch2_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_disable_o  ( o_phy_2_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch2_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_txcmnmode_disable_o   ( o_phy_2_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch2_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxtermination_o       ( o_phy_2_pipe_RxTermination      ), // output,    width = 1,                         .ch2_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_srisenable_o          ( o_phy_2_pipe_srisenable         ), // output,    width = 1,                         .ch2_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeack_o       ( o_phy_2_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch2_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_messagebus_i          ( i_phy_2_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch2_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_phystatus_i           ( i_phy_2_pipe_PhyStatus          ), // input,    width = 1,                         .ch2_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxdata_i              ( i_phy_2_pipe_RxData             ), // input,   width = 40,                         .ch2_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxelecidle_i          ( i_phy_2_pipe_RxElecIdle         ), // input,    width = 1,                         .ch2_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstandbystatus_i     ( i_phy_2_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch2_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxstatus_i            ( i_phy_2_pipe_RxStatus           ), // input,    width = 3,                         .ch2_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_rxvalid_i             ( i_phy_2_pipe_RxValid            ), // input,    width = 1,                         .ch2_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch2_ch2_pclkchangeok_i        ( i_phy_2_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch2_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_o          ( o_phy_3_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch3_.ch3_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclk_rate_o           ( o_phy_3_pipe_PCLKRate           ), // output,    width = 3,                         .ch3_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_powerdown_o           ( o_phy_3_pipe_PowerDown          ), // output,    width = 4,                         .ch3_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rate_o                ( o_phy_3_pipe_Rate               ), // output,    width = 3,                         .ch3_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandby_o           ( o_phy_3_pipe_RxStandby          ), // output,    width = 1,                         .ch3_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxwidth_o             ( o_phy_3_pipe_RxWidth            ), // output,    width = 2,                         .ch3_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdata_o              ( o_phy_3_pipe_TxData             ), // output,   width = 40,                         .ch3_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdatavalid_o         ( o_phy_3_pipe_TxDataValid        ), // output,    width = 1,                         .ch3_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txdetectrx_loopback_o ( o_phy_3_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch3_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txelecidle_o          ( o_phy_3_pipe_TxElecIdle         ), // output,    width = 4,                         .ch3_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_width_o               ( o_phy_3_pipe_Width              ), // output,    width = 2,                         .ch3_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_disable_o  ( o_phy_3_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch3_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_txcmnmode_disable_o   ( o_phy_3_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch3_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxtermination_o       ( o_phy_3_pipe_RxTermination      ), // output,    width = 1,                         .ch3_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_srisenable_o          ( o_phy_3_pipe_srisenable         ), // output,    width = 1,                         .ch3_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeack_o       ( o_phy_3_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch3_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_messagebus_i          ( i_phy_3_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch3_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_phystatus_i           ( i_phy_3_pipe_PhyStatus          ), // input,    width = 1,                         .ch3_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxdata_i              ( i_phy_3_pipe_RxData             ), // input,   width = 40,                         .ch3_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxelecidle_i          ( i_phy_3_pipe_RxElecIdle         ), // input,    width = 1,                         .ch3_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstandbystatus_i     ( i_phy_3_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch3_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxstatus_i            ( i_phy_3_pipe_RxStatus           ), // input,    width = 3,                         .ch3_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_rxvalid_i             ( i_phy_3_pipe_RxValid            ), // input,    width = 1,                         .ch3_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch3_ch3_pclkchangeok_i        ( i_phy_3_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch3_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_o          ( o_phy_4_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch4_.ch4_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclk_rate_o           ( o_phy_4_pipe_PCLKRate           ), // output,    width = 3,                         .ch4_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_powerdown_o           ( o_phy_4_pipe_PowerDown          ), // output,    width = 4,                         .ch4_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rate_o                ( o_phy_4_pipe_Rate               ), // output,    width = 3,                         .ch4_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandby_o           ( o_phy_4_pipe_RxStandby          ), // output,    width = 1,                         .ch4_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxwidth_o             ( o_phy_4_pipe_RxWidth            ), // output,    width = 2,                         .ch4_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdata_o              ( o_phy_4_pipe_TxData             ), // output,   width = 40,                         .ch4_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdatavalid_o         ( o_phy_4_pipe_TxDataValid        ), // output,    width = 1,                         .ch4_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txdetectrx_loopback_o ( o_phy_4_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch4_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txelecidle_o          ( o_phy_4_pipe_TxElecIdle         ), // output,    width = 4,                         .ch4_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_width_o               ( o_phy_4_pipe_Width              ), // output,    width = 2,                         .ch4_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_disable_o  ( o_phy_4_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch4_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_txcmnmode_disable_o   ( o_phy_4_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch4_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxtermination_o       ( o_phy_4_pipe_RxTermination      ), // output,    width = 1,                         .ch4_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_srisenable_o          ( o_phy_4_pipe_srisenable         ), // output,    width = 1,                         .ch4_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeack_o       ( o_phy_4_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch4_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_messagebus_i          ( i_phy_4_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch4_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_phystatus_i           ( i_phy_4_pipe_PhyStatus          ), // input,    width = 1,                         .ch4_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxdata_i              ( i_phy_4_pipe_RxData             ), // input,   width = 40,                         .ch4_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxelecidle_i          ( i_phy_4_pipe_RxElecIdle         ), // input,    width = 1,                         .ch4_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstandbystatus_i     ( i_phy_4_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch4_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxstatus_i            ( i_phy_4_pipe_RxStatus           ), // input,    width = 3,                         .ch4_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_rxvalid_i             ( i_phy_4_pipe_RxValid            ), // input,    width = 1,                         .ch4_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch4_ch4_pclkchangeok_i        ( i_phy_4_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch4_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_o          ( o_phy_5_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch5_.ch5_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclk_rate_o           ( o_phy_5_pipe_PCLKRate           ), // output,    width = 3,                         .ch5_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_powerdown_o           ( o_phy_5_pipe_PowerDown          ), // output,    width = 4,                         .ch5_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rate_o                ( o_phy_5_pipe_Rate               ), // output,    width = 3,                         .ch5_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandby_o           ( o_phy_5_pipe_RxStandby          ), // output,    width = 1,                         .ch5_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxwidth_o             ( o_phy_5_pipe_RxWidth            ), // output,    width = 2,                         .ch5_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdata_o              ( o_phy_5_pipe_TxData             ), // output,   width = 40,                         .ch5_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdatavalid_o         ( o_phy_5_pipe_TxDataValid        ), // output,    width = 1,                         .ch5_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txdetectrx_loopback_o ( o_phy_5_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch5_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txelecidle_o          ( o_phy_5_pipe_TxElecIdle         ), // output,    width = 4,                         .ch5_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_width_o               ( o_phy_5_pipe_Width              ), // output,    width = 2,                         .ch5_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_disable_o  ( o_phy_5_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch5_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_txcmnmode_disable_o   ( o_phy_5_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch5_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxtermination_o       ( o_phy_5_pipe_RxTermination      ), // output,    width = 1,                         .ch5_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_srisenable_o          ( o_phy_5_pipe_srisenable         ), // output,    width = 1,                         .ch5_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeack_o       ( o_phy_5_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch5_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_messagebus_i          ( i_phy_5_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch5_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_phystatus_i           ( i_phy_5_pipe_PhyStatus          ), // input,    width = 1,                         .ch5_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxdata_i              ( i_phy_5_pipe_RxData             ), // input,   width = 40,                         .ch5_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxelecidle_i          ( i_phy_5_pipe_RxElecIdle         ), // input,    width = 1,                         .ch5_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstandbystatus_i     ( i_phy_5_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch5_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxstatus_i            ( i_phy_5_pipe_RxStatus           ), // input,    width = 3,                         .ch5_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_rxvalid_i             ( i_phy_5_pipe_RxValid            ), // input,    width = 1,                         .ch5_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch5_ch5_pclkchangeok_i        ( i_phy_5_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch5_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_o          ( o_phy_6_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch6_.ch6_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclk_rate_o           ( o_phy_6_pipe_PCLKRate           ), // output,    width = 3,                         .ch6_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_powerdown_o           ( o_phy_6_pipe_PowerDown          ), // output,    width = 4,                         .ch6_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rate_o                ( o_phy_6_pipe_Rate               ), // output,    width = 3,                         .ch6_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandby_o           ( o_phy_6_pipe_RxStandby          ), // output,    width = 1,                         .ch6_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxwidth_o             ( o_phy_6_pipe_RxWidth            ), // output,    width = 2,                         .ch6_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdata_o              ( o_phy_6_pipe_TxData             ), // output,   width = 40,                         .ch6_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdatavalid_o         ( o_phy_6_pipe_TxDataValid        ), // output,    width = 1,                         .ch6_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txdetectrx_loopback_o ( o_phy_6_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch6_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txelecidle_o          ( o_phy_6_pipe_TxElecIdle         ), // output,    width = 4,                         .ch6_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_width_o               ( o_phy_6_pipe_Width              ), // output,    width = 2,                         .ch6_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_disable_o  ( o_phy_6_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch6_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_txcmnmode_disable_o   ( o_phy_6_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch6_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxtermination_o       ( o_phy_6_pipe_RxTermination      ), // output,    width = 1,                         .ch6_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_srisenable_o          ( o_phy_6_pipe_srisenable         ), // output,    width = 1,                         .ch6_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeack_o       ( o_phy_6_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch6_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_messagebus_i          ( i_phy_6_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch6_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_phystatus_i           ( i_phy_6_pipe_PhyStatus          ), // input,    width = 1,                         .ch6_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxdata_i              ( i_phy_6_pipe_RxData             ), // input,   width = 40,                         .ch6_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxelecidle_i          ( i_phy_6_pipe_RxElecIdle         ), // input,    width = 1,                         .ch6_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstandbystatus_i     ( i_phy_6_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch6_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxstatus_i            ( i_phy_6_pipe_RxStatus           ), // input,    width = 3,                         .ch6_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_rxvalid_i             ( i_phy_6_pipe_RxValid            ), // input,    width = 1,                         .ch6_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch6_ch6_pclkchangeok_i        ( i_phy_6_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch6_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_o          ( o_phy_7_pipe_M2P_MessageBus     ), // output,    width = 8,  fastp_pcie_mac_phy_ch7_.ch7_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclk_rate_o           ( o_phy_7_pipe_PCLKRate           ), // output,    width = 3,                         .ch7_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_powerdown_o           ( o_phy_7_pipe_PowerDown          ), // output,    width = 4,                         .ch7_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rate_o                ( o_phy_7_pipe_Rate               ), // output,    width = 3,                         .ch7_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandby_o           ( o_phy_7_pipe_RxStandby          ), // output,    width = 1,                         .ch7_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxwidth_o             ( o_phy_7_pipe_RxWidth            ), // output,    width = 2,                         .ch7_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdata_o              ( o_phy_7_pipe_TxData             ), // output,   width = 40,                         .ch7_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdatavalid_o         ( o_phy_7_pipe_TxDataValid        ), // output,    width = 1,                         .ch7_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txdetectrx_loopback_o ( o_phy_7_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch7_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txelecidle_o          ( o_phy_7_pipe_TxElecIdle         ), // output,    width = 4,                         .ch7_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_width_o               ( o_phy_7_pipe_Width              ), // output,    width = 2,                         .ch7_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_disable_o  ( o_phy_7_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch7_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_txcmnmode_disable_o   ( o_phy_7_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch7_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxtermination_o       ( o_phy_7_pipe_RxTermination      ), // output,    width = 1,                         .ch7_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_srisenable_o          ( o_phy_7_pipe_srisenable         ), // output,    width = 1,                         .ch7_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeack_o       ( o_phy_7_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch7_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_messagebus_i          ( i_phy_7_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch7_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_phystatus_i           ( i_phy_7_pipe_PhyStatus          ), // input,    width = 1,                         .ch7_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxdata_i              ( i_phy_7_pipe_RxData             ), // input,   width = 40,                         .ch7_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxelecidle_i          ( i_phy_7_pipe_RxElecIdle         ), // input,    width = 1,                         .ch7_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstandbystatus_i     ( i_phy_7_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch7_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxstatus_i            ( i_phy_7_pipe_RxStatus           ), // input,    width = 3,                         .ch7_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_rxvalid_i             ( i_phy_7_pipe_RxValid            ), // input,    width = 1,                         .ch7_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch7_ch7_pclkchangeok_i        ( i_phy_7_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch7_pclkchangeok_i

.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_messagebus_o            ( o_phy_8_pipe_M2P_MessageBus      ), // output,    width = 8,  fastp_pcie_mac_phy_ch8_.ch8_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclk_rate_o             ( o_phy_8_pipe_PCLKRate            ), // output,    width = 3,                         .ch8_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_powerdown_o             ( o_phy_8_pipe_PowerDown           ), // output,    width = 4,                         .ch8_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rate_o                  ( o_phy_8_pipe_Rate                ), // output,    width = 3,                         .ch8_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxstandby_o             ( o_phy_8_pipe_RxStandby           ), // output,    width = 1,                         .ch8_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxwidth_o               ( o_phy_8_pipe_RxWidth             ), // output,    width = 2,                         .ch8_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdata_o                ( o_phy_8_pipe_TxData              ), // output,   width = 40,                         .ch8_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdatavalid_o           ( o_phy_8_pipe_TxDataValid         ), // output,    width = 1,                         .ch8_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txdetectrx_loopback_o   ( o_phy_8_pipe_TxDetRxLpbk         ), // output,    width = 1,                         .ch8_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txelecidle_o            ( o_phy_8_pipe_TxElecIdle          ), // output,    width = 4,                         .ch8_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_width_o                 ( o_phy_8_pipe_Width               ), // output,    width = 2,                         .ch8_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxelecidle_disable_o    ( o_phy_8_pipe_rxelecidle_disable  ), // output,    width = 1,                         .ch8_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_txcmnmode_disable_o     ( o_phy_8_pipe_txcmnmode_disable   ), // output,    width = 1,                         .ch8_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_rxtermination_o         ( o_phy_8_pipe_RxTermination       ), // output,    width = 1,                         .ch8_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_srisenable_o            ( o_phy_8_pipe_srisenable          ), // output,    width = 1,                         .ch8_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch8_ch8_pclkchangeack_o         ( o_phy_8_pipe_PclkChangeAck       ), // output,    width = 1,                         .ch8_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_messagebus_i            ( i_phy_8_pipe_P2M_MessageBus      ), // input,    width = 8,  fastp_pcie_phy_mac_ch8_.ch8_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_phystatus_i             ( i_phy_8_pipe_PhyStatus           ), // input,    width = 1,                         .ch8_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxdata_i                ( i_phy_8_pipe_RxData              ), // input,   width = 40,                         .ch8_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxelecidle_i            ( i_phy_8_pipe_RxElecIdle          ), // input,    width = 1,                         .ch8_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstandbystatus_i       ( i_phy_8_pipe_RxStandbyStatus     ), // input,    width = 1,                         .ch8_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxstatus_i              ( i_phy_8_pipe_RxStatus            ), // input,    width = 3,                         .ch8_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_rxvalid_i               ( i_phy_8_pipe_RxValid             ), // input,    width = 1,                         .ch8_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch8_ch8_pclkchangeok_i          ( i_phy_8_pipe_PclkChangeOk        ), // input,    width = 1,                         .ch8_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_messagebus_o            ( o_phy_9_pipe_M2P_MessageBus      ), // output,    width = 8,  fastp_pcie_mac_phy_ch9_.ch9_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclk_rate_o             ( o_phy_9_pipe_PCLKRate            ), // output,    width = 3,                         .ch9_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_powerdown_o             ( o_phy_9_pipe_PowerDown           ), // output,    width = 4,                         .ch9_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rate_o                  ( o_phy_9_pipe_Rate                ), // output,    width = 3,                         .ch9_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxstandby_o             ( o_phy_9_pipe_RxStandby           ), // output,    width = 1,                         .ch9_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxwidth_o               ( o_phy_9_pipe_RxWidth             ), // output,    width = 2,                         .ch9_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdata_o                ( o_phy_9_pipe_TxData              ), // output,   width = 40,                         .ch9_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdatavalid_o           ( o_phy_9_pipe_TxDataValid         ), // output,    width = 1,                         .ch9_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txdetectrx_loopback_o   ( o_phy_9_pipe_TxDetRxLpbk         ), // output,    width = 1,                         .ch9_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txelecidle_o            ( o_phy_9_pipe_TxElecIdle          ), // output,    width = 4,                         .ch9_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_width_o                 ( o_phy_9_pipe_Width               ), // output,    width = 2,                         .ch9_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxelecidle_disable_o    ( o_phy_9_pipe_rxelecidle_disable  ), // output,    width = 1,                         .ch9_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_txcmnmode_disable_o     ( o_phy_9_pipe_txcmnmode_disable   ), // output,    width = 1,                         .ch9_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_rxtermination_o         ( o_phy_9_pipe_RxTermination       ), // output,    width = 1,                         .ch9_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_srisenable_o            ( o_phy_9_pipe_srisenable          ), // output,    width = 1,                         .ch9_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch9_ch9_pclkchangeack_o         ( o_phy_9_pipe_PclkChangeAck       ), // output,    width = 1,                         .ch9_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_messagebus_i            ( i_phy_9_pipe_P2M_MessageBus      ), // input,    width = 8,  fastp_pcie_phy_mac_ch9_.ch9_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_phystatus_i             ( i_phy_9_pipe_PhyStatus           ), // input,    width = 1,                         .ch9_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxdata_i                ( i_phy_9_pipe_RxData              ), // input,   width = 40,                         .ch9_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxelecidle_i            ( i_phy_9_pipe_RxElecIdle          ), // input,    width = 1,                         .ch9_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstandbystatus_i       ( i_phy_9_pipe_RxStandbyStatus     ), // input,    width = 1,                         .ch9_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxstatus_i              ( i_phy_9_pipe_RxStatus            ), // input,    width = 3,                         .ch9_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_rxvalid_i               ( i_phy_9_pipe_RxValid             ), // input,    width = 1,                         .ch9_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch9_ch9_pclkchangeok_i          ( i_phy_9_pipe_PclkChangeOk        ), // input,    width = 1,                         .ch9_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_messagebus_o          ( o_phy_10_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch10_.ch10_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclk_rate_o           ( o_phy_10_pipe_PCLKRate           ), // output,    width = 3,                         .ch10_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_powerdown_o           ( o_phy_10_pipe_PowerDown          ), // output,    width = 4,                         .ch10_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rate_o                ( o_phy_10_pipe_Rate               ), // output,    width = 3,                         .ch10_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxstandby_o           ( o_phy_10_pipe_RxStandby          ), // output,    width = 1,                         .ch10_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxwidth_o             ( o_phy_10_pipe_RxWidth            ), // output,    width = 2,                         .ch10_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdata_o              ( o_phy_10_pipe_TxData             ), // output,   width = 40,                         .ch10_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdatavalid_o         ( o_phy_10_pipe_TxDataValid        ), // output,    width = 1,                         .ch10_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txdetectrx_loopback_o ( o_phy_10_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch10_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txelecidle_o          ( o_phy_10_pipe_TxElecIdle         ), // output,    width = 4,                         .ch10_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_width_o               ( o_phy_10_pipe_Width              ), // output,    width = 2,                         .ch10_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxelecidle_disable_o  ( o_phy_10_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch10_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_txcmnmode_disable_o   ( o_phy_10_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch10_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_rxtermination_o       ( o_phy_10_pipe_RxTermination      ), // output,    width = 1,                         .ch10_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_srisenable_o          ( o_phy_10_pipe_srisenable         ), // output,    width = 1,                         .ch10_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch10_ch10_pclkchangeack_o       ( o_phy_10_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch10_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_messagebus_i          ( i_phy_10_pipe_P2M_MessageBus     ), // input,    width = 8, fastp_pcie_phy_mac_ch10_.ch10_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_phystatus_i           ( i_phy_10_pipe_PhyStatus          ), // input,    width = 1,                         .ch10_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxdata_i              ( i_phy_10_pipe_RxData             ), // input,   width = 40,                         .ch10_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxelecidle_i          ( i_phy_10_pipe_RxElecIdle         ), // input,    width = 1,                         .ch10_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstandbystatus_i     ( i_phy_10_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch10_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxstatus_i            ( i_phy_10_pipe_RxStatus           ), // input,    width = 3,                         .ch10_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_rxvalid_i             ( i_phy_10_pipe_RxValid            ), // input,    width = 1,                         .ch10_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch10_ch10_pclkchangeok_i        ( i_phy_10_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch10_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_messagebus_o          ( o_phy_11_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch11_.ch11_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclk_rate_o           ( o_phy_11_pipe_PCLKRate           ), // output,    width = 3,                         .ch11_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_powerdown_o           ( o_phy_11_pipe_PowerDown          ), // output,    width = 4,                         .ch11_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rate_o                ( o_phy_11_pipe_Rate               ), // output,    width = 3,                         .ch11_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxstandby_o           ( o_phy_11_pipe_RxStandby          ), // output,    width = 1,                         .ch11_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxwidth_o             ( o_phy_11_pipe_RxWidth            ), // output,    width = 2,                         .ch11_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdata_o              ( o_phy_11_pipe_TxData             ), // output,   width = 40,                         .ch11_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdatavalid_o         ( o_phy_11_pipe_TxDataValid        ), // output,    width = 1,                         .ch11_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txdetectrx_loopback_o ( o_phy_11_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch11_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txelecidle_o          ( o_phy_11_pipe_TxElecIdle         ), // output,    width = 4,                         .ch11_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_width_o               ( o_phy_11_pipe_Width              ), // output,    width = 2,                         .ch11_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxelecidle_disable_o  ( o_phy_11_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch11_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_txcmnmode_disable_o   ( o_phy_11_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch11_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_rxtermination_o       ( o_phy_11_pipe_RxTermination      ), // output,    width = 1,                         .ch11_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_srisenable_o          ( o_phy_11_pipe_srisenable         ), // output,    width = 1,                         .ch11_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch11_ch11_pclkchangeack_o       ( o_phy_11_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch11_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_messagebus_i          ( i_phy_11_pipe_P2M_MessageBus     ), // input,    width = 8, fastp_pcie_phy_mac_ch11_.ch11_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_phystatus_i           ( i_phy_11_pipe_PhyStatus          ), // input,    width = 1,                         .ch11_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxdata_i              ( i_phy_11_pipe_RxData             ), // input,   width = 40,                         .ch11_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxelecidle_i          ( i_phy_11_pipe_RxElecIdle         ), // input,    width = 1,                         .ch11_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstandbystatus_i     ( i_phy_11_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch11_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxstatus_i            ( i_phy_11_pipe_RxStatus           ), // input,    width = 3,                         .ch11_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_rxvalid_i             ( i_phy_11_pipe_RxValid            ), // input,    width = 1,                         .ch11_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch11_ch11_pclkchangeok_i        ( i_phy_11_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch11_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_messagebus_o          ( o_phy_12_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch12_.ch12_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclk_rate_o           ( o_phy_12_pipe_PCLKRate           ), // output,    width = 3,                         .ch12_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_powerdown_o           ( o_phy_12_pipe_PowerDown          ), // output,    width = 4,                         .ch12_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rate_o                ( o_phy_12_pipe_Rate               ), // output,    width = 3,                         .ch12_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxstandby_o           ( o_phy_12_pipe_RxStandby          ), // output,    width = 1,                         .ch12_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxwidth_o             ( o_phy_12_pipe_RxWidth            ), // output,    width = 2,                         .ch12_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdata_o              ( o_phy_12_pipe_TxData             ), // output,   width = 40,                         .ch12_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdatavalid_o         ( o_phy_12_pipe_TxDataValid        ), // output,    width = 1,                         .ch12_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txdetectrx_loopback_o ( o_phy_12_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch12_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txelecidle_o          ( o_phy_12_pipe_TxElecIdle         ), // output,    width = 4,                         .ch12_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_width_o               ( o_phy_12_pipe_Width              ), // output,    width = 2,                         .ch12_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxelecidle_disable_o  ( o_phy_12_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch12_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_txcmnmode_disable_o   ( o_phy_12_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch12_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_rxtermination_o       ( o_phy_12_pipe_RxTermination      ), // output,    width = 1,                         .ch12_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_srisenable_o          ( o_phy_12_pipe_srisenable         ), // output,    width = 1,                         .ch12_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch12_ch12_pclkchangeack_o       ( o_phy_12_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch12_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_messagebus_i          ( i_phy_12_pipe_P2M_MessageBus     ), // input,    width = 8, fastp_pcie_phy_mac_ch12_.ch12_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_phystatus_i           ( i_phy_12_pipe_PhyStatus          ), // input,    width = 1,                         .ch12_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxdata_i              ( i_phy_12_pipe_RxData             ), // input,   width = 40,                         .ch12_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxelecidle_i          ( i_phy_12_pipe_RxElecIdle         ), // input,    width = 1,                         .ch12_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstandbystatus_i     ( i_phy_12_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch12_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxstatus_i            ( i_phy_12_pipe_RxStatus           ), // input,    width = 3,                         .ch12_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_rxvalid_i             ( i_phy_12_pipe_RxValid            ), // input,    width = 1,                         .ch12_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch12_ch12_pclkchangeok_i        ( i_phy_12_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch12_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_messagebus_o          ( o_phy_13_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch13_.ch13_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclk_rate_o           ( o_phy_13_pipe_PCLKRate           ), // output,    width = 3,                         .ch13_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_powerdown_o           ( o_phy_13_pipe_PowerDown          ), // output,    width = 4,                         .ch13_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rate_o                ( o_phy_13_pipe_Rate               ), // output,    width = 3,                         .ch13_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxstandby_o           ( o_phy_13_pipe_RxStandby          ), // output,    width = 1,                         .ch13_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxwidth_o             ( o_phy_13_pipe_RxWidth            ), // output,    width = 2,                         .ch13_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdata_o              ( o_phy_13_pipe_TxData             ), // output,   width = 40,                         .ch13_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdatavalid_o         ( o_phy_13_pipe_TxDataValid        ), // output,    width = 1,                         .ch13_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txdetectrx_loopback_o ( o_phy_13_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch13_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txelecidle_o          ( o_phy_13_pipe_TxElecIdle         ), // output,    width = 4,                         .ch13_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_width_o               ( o_phy_13_pipe_Width              ), // output,    width = 2,                         .ch13_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxelecidle_disable_o  ( o_phy_13_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch13_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_txcmnmode_disable_o   ( o_phy_13_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch13_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_rxtermination_o       ( o_phy_13_pipe_RxTermination      ), // output,    width = 1,                         .ch13_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_srisenable_o          ( o_phy_13_pipe_srisenable         ), // output,    width = 1,                         .ch13_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch13_ch13_pclkchangeack_o       ( o_phy_13_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch13_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_messagebus_i          ( i_phy_13_pipe_P2M_MessageBus     ), // input,    width = 8, fastp_pcie_phy_mac_ch13_.ch13_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_phystatus_i           ( i_phy_13_pipe_PhyStatus          ), // input,    width = 1,                         .ch13_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxdata_i              ( i_phy_13_pipe_RxData             ), // input,   width = 40,                         .ch13_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxelecidle_i          ( i_phy_13_pipe_RxElecIdle         ), // input,    width = 1,                         .ch13_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstandbystatus_i     ( i_phy_13_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch13_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxstatus_i            ( i_phy_13_pipe_RxStatus           ), // input,    width = 3,                         .ch13_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_rxvalid_i             ( i_phy_13_pipe_RxValid            ), // input,    width = 1,                         .ch13_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch13_ch13_pclkchangeok_i        ( i_phy_13_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch13_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_messagebus_o          ( o_phy_14_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch14_.ch14_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclk_rate_o           ( o_phy_14_pipe_PCLKRate           ), // output,    width = 3,                         .ch14_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_powerdown_o           ( o_phy_14_pipe_PowerDown          ), // output,    width = 4,                         .ch14_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rate_o                ( o_phy_14_pipe_Rate               ), // output,    width = 3,                         .ch14_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxstandby_o           ( o_phy_14_pipe_RxStandby          ), // output,    width = 1,                         .ch14_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxwidth_o             ( o_phy_14_pipe_RxWidth            ), // output,    width = 2,                         .ch14_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdata_o              ( o_phy_14_pipe_TxData             ), // output,   width = 40,                         .ch14_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdatavalid_o         ( o_phy_14_pipe_TxDataValid        ), // output,    width = 1,                         .ch14_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txdetectrx_loopback_o ( o_phy_14_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch14_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txelecidle_o          ( o_phy_14_pipe_TxElecIdle         ), // output,    width = 4,                         .ch14_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_width_o               ( o_phy_14_pipe_Width              ), // output,    width = 2,                         .ch14_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxelecidle_disable_o  ( o_phy_14_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch14_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_txcmnmode_disable_o   ( o_phy_14_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch14_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_rxtermination_o       ( o_phy_14_pipe_RxTermination      ), // output,    width = 1,                         .ch14_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_srisenable_o          ( o_phy_14_pipe_srisenable         ), // output,    width = 1,                         .ch14_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch14_ch14_pclkchangeack_o       ( o_phy_14_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch14_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_messagebus_i          ( i_phy_14_pipe_P2M_MessageBus     ), // input,    width = 8, fastp_pcie_phy_mac_ch14_.ch14_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_phystatus_i           ( i_phy_14_pipe_PhyStatus          ), // input,    width = 1,                         .ch14_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxdata_i              ( i_phy_14_pipe_RxData             ), // input,   width = 40,                         .ch14_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxelecidle_i          ( i_phy_14_pipe_RxElecIdle         ), // input,    width = 1,                         .ch14_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstandbystatus_i     ( i_phy_14_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch14_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxstatus_i            ( i_phy_14_pipe_RxStatus           ), // input,    width = 3,                         .ch14_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_rxvalid_i             ( i_phy_14_pipe_RxValid            ), // input,    width = 1,                         .ch14_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch14_ch14_pclkchangeok_i        ( i_phy_14_pipe_PclkChangeOk       ), // input,    width = 1,                         .ch14_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_messagebus_o          ( o_phy_15_pipe_M2P_MessageBus     ), // output,    width = 8, fastp_pcie_mac_phy_ch15_.ch15_messagebus_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclk_rate_o           ( o_phy_15_pipe_PCLKRate           ), // output,    width = 3,                         .ch15_pclk_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_powerdown_o           ( o_phy_15_pipe_PowerDown          ), // output,    width = 4,                         .ch15_powerdown_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rate_o                ( o_phy_15_pipe_Rate               ), // output,    width = 3,                         .ch15_rate_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxstandby_o           ( o_phy_15_pipe_RxStandby          ), // output,    width = 1,                         .ch15_rxstandby_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxwidth_o             ( o_phy_15_pipe_RxWidth            ), // output,    width = 2,                         .ch15_rxwidth_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdata_o              ( o_phy_15_pipe_TxData             ), // output,   width = 40,                         .ch15_txdata_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdatavalid_o         ( o_phy_15_pipe_TxDataValid        ), // output,    width = 1,                         .ch15_txdatavalid_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txdetectrx_loopback_o ( o_phy_15_pipe_TxDetRxLpbk        ), // output,    width = 1,                         .ch15_txdetectrx_loopback_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txelecidle_o          ( o_phy_15_pipe_TxElecIdle         ), // output,    width = 4,                         .ch15_txelecidle_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_width_o               ( o_phy_15_pipe_Width              ), // output,    width = 2,                         .ch15_width_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxelecidle_disable_o  ( o_phy_15_pipe_rxelecidle_disable ), // output,    width = 1,                         .ch15_rxelecidle_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_txcmnmode_disable_o   ( o_phy_15_pipe_txcmnmode_disable  ), // output,    width = 1,                         .ch15_txcmnmode_disable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_rxtermination_o       ( o_phy_15_pipe_RxTermination      ), // output,    width = 1,                         .ch15_rxtermination_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_srisenable_o          ( o_phy_15_pipe_srisenable         ), // output,    width = 1,                         .ch15_srisenable_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_mac_phy_ch15_ch15_pclkchangeack_o       ( o_phy_15_pipe_PclkChangeAck      ), // output,    width = 1,                         .ch15_pclkchangeack_o
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_messagebus_i          ( i_phy_15_pipe_P2M_MessageBus     ), // input,    width = 8,                         .ch15_messagebus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_phystatus_i           ( i_phy_15_pipe_PhyStatus          ), // input,    width = 1,                         .ch15_phystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxdata_i              ( i_phy_15_pipe_RxData             ), // input,   width = 40,                         .ch15_rxdata_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxelecidle_i          ( i_phy_15_pipe_RxElecIdle         ), // input,    width = 1,                         .ch15_rxelecidle_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstandbystatus_i     ( i_phy_15_pipe_RxStandbyStatus    ), // input,    width = 1,                         .ch15_rxstandbystatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxstatus_i            ( i_phy_15_pipe_RxStatus           ), // input,    width = 3,                         .ch15_rxstatus_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_rxvalid_i             ( i_phy_15_pipe_RxValid            ), // input,    width = 1,                         .ch15_rxvalid_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_ch15_ch15_pclkchangeok_i        ( i_phy_15_pipe_PclkChangeOk       ), // input,    width = 1, fastp_pcie_phy_mac_ch15_.ch15_pclkchangeok_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx0_clk_i                        ( i_phy_0_pipe_RxClk               ), // input,    width = 1,      fastp_pcie_phy_mac_.rx0_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx1_clk_i                        ( i_phy_1_pipe_RxClk               ), // input,    width = 1,                         .rx1_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx2_clk_i                        ( i_phy_2_pipe_RxClk               ), // input,    width = 1,                         .rx2_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx3_clk_i                        ( i_phy_3_pipe_RxClk               ), // input,    width = 1,                         .rx3_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx4_clk_i                        ( i_phy_4_pipe_RxClk               ), // input,    width = 1,                         .rx4_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx5_clk_i                        ( i_phy_5_pipe_RxClk               ), // input,    width = 1,                         .rx5_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx6_clk_i                        ( i_phy_6_pipe_RxClk               ), // input,    width = 1,                         .rx6_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx7_clk_i                        ( i_phy_7_pipe_RxClk               ), // input,    width = 1,                         .rx7_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx8_clk_i                        ( i_phy_8_pipe_RxClk               ), // input,    width = 1,                         .rx8_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx9_clk_i                        ( i_phy_9_pipe_RxClk               ), // input,    width = 1,                         .rx9_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx10_clk_i                       ( i_phy_10_pipe_RxClk              ), // input,    width = 1,                         .rx10_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx11_clk_i                       ( i_phy_11_pipe_RxClk              ), // input,    width = 1,                         .rx11_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx12_clk_i                       ( i_phy_12_pipe_RxClk              ), // input,    width = 1,                         .rx12_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx13_clk_i                       ( i_phy_13_pipe_RxClk              ), // input,    width = 1,                         .rx13_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx14_clk_i                       ( i_phy_14_pipe_RxClk              ), // input,    width = 1,                         .rx14_clk_i
.intel_pcie_rtile_mcdma_0_fastp_pcie_phy_mac_rx15_clk_i                       ( i_phy_15_pipe_RxClk              ), // input,    width = 1,                         .rx15_clk_i
.intel_pcie_rtile_mcdma_0_pin_perst_reset_n                                   ( resetn                           )  // input,    width = 1,                pin_perst.reset_n
	
);
initial begin
    //force pcie_ed_sim.dut.dut.ast_hip.intel_pcie_rtile_ast_hip.maib_and_tile.z1578a.die_specific_inst_z1578b_pydi_wrapper.z1578b_pydi_wrapper_inst.z1578b_inst.u_pcie_top.rnr_pcie_par_p0_inst.rnr_pcie_ip16_inst.rnr_pcie_ip16_base_inst.rnr_pcie_ip16_phip_DWC_pcie_ctl_inst.u_DWC_pcie_core.u_cdm.u_cdm_pl32g_reg.cfg_no_eq_needed_support = 1'h1;
    //force pcie_ed_sim.dut.dut.ast_hip.intel_pcie_rtile_ast_hip.maib_and_tile.z1578a.die_specific_inst_z1578b_pydi_wrapper.z1578b_pydi_wrapper_inst.z1578b_inst.u_pcie_top.rnr_pcie_par_p0_inst.rnr_pcie_ip16_inst.rnr_pcie_ip16_base_inst.rnr_pcie_ip16_phip_DWC_pcie_ctl_inst.u_DWC_pcie_core.u_cdm.gen_cdm_reg[0].u_cdm_cfg_reg.cfg_pcie_max_link_speed_int[3:0] = 4'h5;
    //force pcie_ed_sim.dut.dut.ast_hip.intel_pcie_rtile_ast_hip.maib_and_tile.z1578a.die_specific_inst_z1578b_pydi_wrapper.z1578b_pydi_wrapper_inst.z1578b_inst.u_pcie_top.rnr_pcie_par_p0_inst.rnr_pcie_ip16_inst.rnr_pcie_ip16_base_inst.rnr_pcie_ip16_phip_DWC_pcie_ctl_inst.u_DWC_pcie_core.u_cdm.gen_cdm_reg[0].u_cdm_cfg_reg.int_target_link_speed[3:0] = 4'h5;
end

/*
Change after Release 2.3d:
By default, Only 8/16/32bit bus interfaces are available
To Run 64-bit/128-bit interface, please define "APCI_MAX_DATA_WIDTH=16" (compile time argument)

For example1 (to run 64bit interface):
    ...
    parameter GEN3_W   = APCI_Width_64bit;
    parameter GEN4_W   = APCI_Width_64bit;
    parameter GEN5_W   = APCI_Width_64bit;
    ...
    parameter GEN3_CLK = APCI_Pclk_125Mhz;
    parameter GEN4_CLK = APCI_Pclk_250Mhz;
    parameter GEN5_CLK = APCI_Pclk_500Mhz;

    // add compile time argument "+define+APCI_MAX_DATA_WIDTH=8"
    $ run_apci.pl -s nc -C "+define+APCI_MAX_DATA_WIDTH=8"

For example2 (to run 128bit interface):
    parameter GEN3_W   = APCI_Width_128bit;
    parameter GEN4_W   = APCI_Width_128bit;
    parameter GEN5_W   = APCI_Width_128bit;

    // add compile time argument "+define+APCI_MAX_DATA_WIDTH=16"
    $ run_apci.pl -s nc -C "+define+APCI_MAX_DATA_WIDTH=16"
*/

`ifdef APCI_NEW_PHY
    apci_phy #(
	.COMMON_CLOCK    (`APCI_COMMON_CLOCK),
	.NUM_LANES       (`APCI_NUM_LANES),
	.PCLK_AS_PHY_INPUT(`APCI_PCLK_AS_PHY_INPUT),
	.SERDES_MODE	(`APCI_SERDES_MODE),
	.DYNAMIC_PRESET_COEF_UPDATES (`APCI_DYNAMIC_PRESET_COEF_UPDATES),
	.GENERATE_REF_CLK(0),  // 0 to disable reference clock at rc_pif[0].Clk
	.COMMON_MODE_V   (`APCI_COMMON_MODE_V),
	.GEN1_DATA_WIDTH (GEN1_W  ), 
	.GEN2_DATA_WIDTH (GEN2_W  ),
	.GEN3_DATA_WIDTH (GEN3_W  ),
	.GEN4_DATA_WIDTH (GEN4_W  ), 
	.GEN5_DATA_WIDTH (GEN5_W  ),
	.GEN6_DATA_WIDTH (GEN6_W  ),
	.CCIX_20G_DATA_WIDTH (CCIX_20G_W  ), 
	.CCIX_25G_DATA_WIDTH (CCIX_25G_W  ), 
	.GEN1_CLOCK_RATE (GEN1_CLK),
	.GEN2_CLOCK_RATE (GEN2_CLK),  //  1: 125, 2: 250 Mhz, 3: 500Mhs
	.GEN3_CLOCK_RATE (GEN3_CLK),
	.GEN4_CLOCK_RATE (GEN4_CLK),
	.GEN5_CLOCK_RATE (GEN5_CLK),
	.GEN6_CLOCK_RATE (GEN6_CLK),
	.CCIX_20G_CLOCK_RATE (CCIX_20G_CLK),
	.CCIX_25G_CLOCK_RATE (CCIX_25G_CLK)
    ) rc_phy(
	.pifs     (rc_pif),
	.txp      (tx_data),
	.txn      (tx_datan),
	.rxp      (rx_data),
	.rxn      (rx_datan),
	.clkreq_n (clkreq_n)
    );
    apci_phy #(
	.COMMON_CLOCK    (`APCI_COMMON_CLOCK),
	.NUM_LANES       (`APCI_NUM_LANES),
	.PCLK_AS_PHY_INPUT(`APCI_PCLK_AS_PHY_INPUT),
	.SERDES_MODE	(`APCI_SERDES_MODE),
	.DYNAMIC_PRESET_COEF_UPDATES (`APCI_DYNAMIC_PRESET_COEF_UPDATES),
	.COMMON_MODE_V   (`APCI_COMMON_MODE_V),
	.GEN1_DATA_WIDTH (GEN1_W  ), 
	.GEN2_DATA_WIDTH (GEN2_W  ),
	.GEN3_DATA_WIDTH (GEN3_W  ),
	.GEN4_DATA_WIDTH (GEN4_W  ), 
	.GEN5_DATA_WIDTH (GEN5_W  ),
	.GEN6_DATA_WIDTH (GEN6_W  ),
	.CCIX_20G_DATA_WIDTH (CCIX_20G_W  ), 
	.CCIX_25G_DATA_WIDTH (CCIX_25G_W  ), 
	.GEN1_CLOCK_RATE (GEN1_CLK),
	.GEN2_CLOCK_RATE (GEN2_CLK),  //  1: 125, 2: 250 Mhz, 3: 500Mhs
	.GEN3_CLOCK_RATE (GEN3_CLK),
	.GEN4_CLOCK_RATE (GEN4_CLK),
	.GEN5_CLOCK_RATE (GEN5_CLK),
	.GEN6_CLOCK_RATE (GEN6_CLK),
	.CCIX_20G_CLOCK_RATE (CCIX_20G_CLK),
	.CCIX_25G_CLOCK_RATE (CCIX_25G_CLK)
    ) ep_phy(
	.pifs     (ep_pif),
	.txp      (rx_data),
	.txn      (rx_datan),
	.rxp      (tx_data),
	.rxn      (tx_datan),
	.clkreq_n (clkreq_n)
    );
`else
    apci_mpipe_box #(
	.COMMON_CLOCK          ( `APCI_COMMON_CLOCK),
	.COMMON_MODE_V	       ( `APCI_COMMON_MODE_V),
	.PCLK_AS_PHY_INPUT     ( `APCI_PCLK_AS_PHY_INPUT),
	.DYNAMIC_PRESET_COEF_UPDATES ( `APCI_DYNAMIC_PRESET_COEF_UPDATES),
	.MAX_DATA_WIDTH	       ( `APCI_MAX_DATA_WIDTH),

	.A_SERDES_MODE         ( `APCI_SERDES_MODE),
	.A_NUM_LANES           ( `APCI_NUM_LANES),
	.A_GEN1_DATA_WIDTH     ( GEN1_W  ),
	.A_GEN2_DATA_WIDTH     ( GEN2_W  ),
	.A_GEN3_DATA_WIDTH     ( GEN3_W  ),
	.A_GEN4_DATA_WIDTH     ( GEN4_W  ),
	.A_GEN5_DATA_WIDTH     ( GEN5_W  ),
	.A_GEN6_DATA_WIDTH     ( GEN6_W  ),
	.A_CCIX_20G_DATA_WIDTH ( CCIX_20G_W  ),
	.A_CCIX_25G_DATA_WIDTH ( CCIX_25G_W  ),
	.A_GEN1_CLOCK_RATE     ( GEN1_CLK),
	.A_GEN2_CLOCK_RATE     ( GEN2_CLK),  //  1: 125, 2: 250 Mhz, 3: 500Mhs
	.A_GEN3_CLOCK_RATE     ( GEN3_CLK),
	.A_GEN4_CLOCK_RATE     ( GEN4_CLK),
	.A_GEN5_CLOCK_RATE     ( GEN5_CLK),
	.A_GEN6_CLOCK_RATE     ( GEN6_CLK),
	.A_CCIX_20G_CLOCK_RATE ( CCIX_20G_CLK),
	.A_CCIX_25G_CLOCK_RATE ( CCIX_25G_CLK),

	.B_SERDES_MODE         ( `APCI_SERDES_MODE),
	.B_NUM_LANES           ( `APCI_NUM_LANES),
	.B_GEN1_DATA_WIDTH     ( GEN1_W  ),
	.B_GEN2_DATA_WIDTH     ( GEN2_W  ),
	.B_GEN3_DATA_WIDTH     ( GEN3_W  ),
	.B_GEN4_DATA_WIDTH     ( GEN4_W  ),
	.B_GEN5_DATA_WIDTH     ( GEN5_W  ),
	.B_GEN6_DATA_WIDTH     ( GEN6_W  ),
	.B_CCIX_20G_DATA_WIDTH ( CCIX_20G_W  ),
	.B_CCIX_25G_DATA_WIDTH ( CCIX_25G_W  ),
	.B_GEN1_CLOCK_RATE     ( GEN1_CLK),
	.B_GEN2_CLOCK_RATE     ( GEN2_CLK),
	.B_GEN3_CLOCK_RATE     ( GEN3_CLK),
	.B_GEN4_CLOCK_RATE     ( GEN4_CLK),
	.B_GEN5_CLOCK_RATE     ( GEN5_CLK),
	.B_GEN6_CLOCK_RATE     ( GEN6_CLK),
	.B_CCIX_20G_CLOCK_RATE ( CCIX_20G_CLK),
	.B_CCIX_25G_CLOCK_RATE ( CCIX_25G_CLK)
    ) mpipe_box0 (
	rc_pif0,
	ep_pif0
    );

    apci_mpipe_box #(
	.COMMON_CLOCK          ( `APCI_COMMON_CLOCK),
	.COMMON_MODE_V	       ( `APCI_COMMON_MODE_V),
	.PCLK_AS_PHY_INPUT     ( `APCI_PCLK_AS_PHY_INPUT),
	.DYNAMIC_PRESET_COEF_UPDATES ( `APCI_DYNAMIC_PRESET_COEF_UPDATES),
	.MAX_DATA_WIDTH	       ( `APCI_MAX_DATA_WIDTH),

	.A_SERDES_MODE         ( `APCI_SERDES_MODE),
	.A_NUM_LANES           ( `APCI_NUM_LANES),
	.A_GEN1_DATA_WIDTH     ( GEN1_W  ),
	.A_GEN2_DATA_WIDTH     ( GEN2_W  ),
	.A_GEN3_DATA_WIDTH     ( GEN3_W  ),
	.A_GEN4_DATA_WIDTH     ( GEN4_W  ),
	.A_GEN5_DATA_WIDTH     ( GEN5_W  ),
	.A_GEN6_DATA_WIDTH     ( GEN6_W  ),
	.A_CCIX_20G_DATA_WIDTH ( CCIX_20G_W  ),
	.A_CCIX_25G_DATA_WIDTH ( CCIX_25G_W  ),
	.A_GEN1_CLOCK_RATE     ( GEN1_CLK),
	.A_GEN2_CLOCK_RATE     ( GEN2_CLK),  //  1: 125, 2: 250 Mhz, 3: 500Mhs
	.A_GEN3_CLOCK_RATE     ( GEN3_CLK),
	.A_GEN4_CLOCK_RATE     ( GEN4_CLK),
	.A_GEN5_CLOCK_RATE     ( GEN5_CLK),
	.A_GEN6_CLOCK_RATE     ( GEN6_CLK),
	.A_CCIX_20G_CLOCK_RATE ( CCIX_20G_CLK),
	.A_CCIX_25G_CLOCK_RATE ( CCIX_25G_CLK),

	.B_SERDES_MODE         ( `APCI_SERDES_MODE),
	.B_NUM_LANES           ( `APCI_NUM_LANES),
	.B_GEN1_DATA_WIDTH     ( GEN1_W  ),
	.B_GEN2_DATA_WIDTH     ( GEN2_W  ),
	.B_GEN3_DATA_WIDTH     ( GEN3_W  ),
	.B_GEN4_DATA_WIDTH     ( GEN4_W  ),
	.B_GEN5_DATA_WIDTH     ( GEN5_W  ),
	.B_GEN6_DATA_WIDTH     ( GEN6_W  ),
	.B_CCIX_20G_DATA_WIDTH ( CCIX_20G_W  ),
	.B_CCIX_25G_DATA_WIDTH ( CCIX_25G_W  ),
	.B_GEN1_CLOCK_RATE     ( GEN1_CLK),
	.B_GEN2_CLOCK_RATE     ( GEN2_CLK),
	.B_GEN3_CLOCK_RATE     ( GEN3_CLK),
	.B_GEN4_CLOCK_RATE     ( GEN4_CLK),
	.B_GEN5_CLOCK_RATE     ( GEN5_CLK),
	.B_GEN6_CLOCK_RATE     ( GEN6_CLK),
	.B_CCIX_20G_CLOCK_RATE ( CCIX_20G_CLK),
	.B_CCIX_25G_CLOCK_RATE ( CCIX_25G_CLK)
    ) mpipe_box1 (
	rc_pif1,
	ep_pif1
    );
`endif

`ifdef AVERY_UVM
    `define APCI_UVM_NO_START_BFM
    `include "apci_uvm_rcep_pkg.svh"
    initial begin
	// rc and ep0 are passed over via uvm_config_db::get() inside apci_uvm_test_top.svh
	wait (rc != null);
`ifdef AVERY_CXL
       // these code can be placed into user UVM ENV class or user testcase base class
       rc.cfg_info.speed_sup         = 5; //PCIE5.0
       rc.cfg_info.cxl_sup           = $test$plusargs("apci_cxl2") ? 2 : 1;
       rc.cxl_cfg_info.cxl_mem_cap   = 1;
       rc.cxl_cfg_info.cxl_cache_cap = 1;
 `endif
    rc.set("auto_speedup",       1);
    rc.set("skip_equal_phase23", 1);
    rc.set("skip_equal_all",     1);
    rc.set("start_bfm");
    end
`else
int target_speed;
initial begin
    rc  = new("rc",  null, APCI_DEVICE_rc, 2/*2 port*/);

    if ($test$plusargs("apci_gen3"))
	target_speed = 3;
    if ($test$plusargs("apci_gen4"))
	target_speed = 4;
    else if ($test$plusargs("apci_gen5"))
	target_speed = 5;
    else if ($test$plusargs("apci_gen6"))
	target_speed = 6;
    else
	target_speed = $urandom_range(3, 5);
`ifdef AVERY_CXL
    if (target_speed < 5)
	target_speed = 5;
`endif

    rc.assign_vi (0, rc_pif0);
    rc.assign_vi (1, rc_pif1);
    rc.cfg_info.speed_sup  = target_speed;
    if (target_speed >= 6) begin
	rc.cfg_info.use_serdes = 1;
        rc.port_set_tracker(-1, "phy_flit", 1);
        rc.port_set_tracker(-1, "dll_flit", 1);
    end
`ifdef AVERY_CXL
    rc.cfg_info.cxl_sup		  = $test$plusargs("apci_cxl2") ? 2 : 1;
    rc.cxl_cfg_info.pcie_cap      = 0;
    rc.cxl_cfg_info.cxl_io_cap    = 1;
    rc.cxl_cfg_info.cxl_mem_cap   = 1;
    rc.cxl_cfg_info.cxl_cache_cap = 1;
`endif
    rc.port_set_tracker(-1, "cfg", 1);
    rc.port_set_tracker(-1, "tl" , 1);
    rc.port_set_tracker(-1, "dll", 1);
    rc.port_set_tracker(-1, "phy", 1);

    rc.cfg_info.modcp128b_set_tx_cnt	   = 4;  // for internal testing purpose, shorten the pattern 
    rc.cfg_info.modcp128b_lidl_tx_cnt	   = 8;  // for internal testing purpose, shorten the pattern
    rc.cfg_info.SRIS_modcp_set_tx_cnt	   = 4;  // for internal testing purpose, shorten the pattern
    rc.cfg_info.modcp1b1b_set_tx_cnt	   = 4;  // for internal testing purpose, shorten the pattern
    rc.cfg_info.modcp1b1b_lidl_tx_cnt      = 8;  // for internal testing purpose, shorten the pattern
    rc.cfg_info.idle_to_rlock_cnt	       = 16; // for internal testing purpose, shorten the pattern  
    rc.set("start_bfm", 1);
    rc.wait_event("bfm_started");
    begin
            automatic apci_seq_util util = new(rc);
            util.backdoor_bfm_gen5_eq_option(APCI_LINK_BEHAV_CTRL_SKIP, {rc});
    end
    rc.set("auto_speedup", 1);       //rc.cfg_info.cxl_sup || $urandom_range(1, 10) < 9); // 80% chance to auto speedup
    rc.set("skip_equal_phase23", 1); //$urandom_range(1, 10) < 9); // 80% chance to skip phase 2 and 3
end
`endif

task automatic start_test(apci_testcase_base test);
    apci_pkg_test::apci_test_select(test.test_name);
    // !! Note: user shall not put any delays inside this task !!
    // Otherwise, pre_bfm_started() could be compromised.
    fork
        begin
            wait (rc != null);
        end
        begin
            repeat(10) #100us $display("%m still waiting for rc and ep0 assigned");
            wait(0);
        end
    join_any
    disable fork;
    test.add_rc(rc);
`ifdef APCI_DUT_RC
    test.add_rc_app_bfm(rc);   // to run DUT0-RC test
    test.add_dut1_bfm(rc);     // to run DUT1-RC test
`else	
    test.add_bfm(rc);
    test.add_rc_app_bfm(rc); 
`endif
    if (rc && rc.get("bfm_started"))
	test_log.usage("RC shall not be started yet");
`ifdef APCI_NEW_PHY
    test_info.serial_phy = 1;
`else
    test_info.serial_phy = 0;
`endif
    test.run();
endtask

initial begin
    $timeformat(-9, 3, "ns", 8);                                                                                                                
`ifdef APCI_DUMP_VCD
    $dumpfile("apci_top.vcd");
    $dumpvars(0, apci_top);
    $dumpon;
`endif
`ifdef APCI_DUMP_NC
    // need compilation arg " +access+r "
    $shm_open("apci_top.shm");
    $shm_probe(apci_top, "AMCTF");
`endif
`ifdef APCI_DUMP_VPD
    // may need -debug_pp argument
    $vcdplusmemon(); // for interface array
    $vcdplusfile("apci_top.vpd");
    $vcdpluson(0, apci_top);
`endif
`ifdef APCI_DUMP_WLF
    $wlfdumpvars(0, apci_top);
`endif
`ifdef APCI_DUMP_FSDB
    // Verdi path and PLI should be set and compiled correctly
    $fsdbDumpfile("apci_top.fsdb");
    $fsdbDumpvars(0, apci_top);
    $fsdbDumpvars("+struct");
    $fsdbDumpvars("+mda");
    $fsdbDumpon;
`endif
end

final begin
    if (rc)
	rc.my_report("pending_trans");
end

endmodule
