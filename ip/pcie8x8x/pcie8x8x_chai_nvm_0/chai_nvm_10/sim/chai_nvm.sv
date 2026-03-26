
module chai_nvm 
#(
    parameter     NTC_DMA_AW                   = 32
   ,parameter     NTC_DMA_BW                   = 32
   ,parameter     NTC_DMA_CW                   = 5
   ,parameter     NTC_DMA_DW                   = 256
   ,parameter     NTC_MMIO_AW                  = 64
   ,parameter     NTC_MMIO_BW                  = 4
   ,parameter     NTC_MMIO_CW                  = 1
   ,parameter     NTC_MMIO_DW                  = 32
)(
  input cxl_clk         ,
  input cxl_rst_n       ,
  input csr_clk         ,
  input csr_rst_n       ,
  input core_clk_250m   , // pcie_clk
  input core_250m_rst_n ,
  input core_clk_200m   , // mc_clk
  input core_200m_rst_n ,

  // CXL HDM AXIMM interface @cxl_clk,cxl_ast_n
  /* write address channel
   */
  input                        aximm_awvalid    ,       
  input         [7:0]          aximm_awid       ,       
  input         [51:0]         aximm_awaddr     ,       
  input         [9:0]          aximm_awlen      ,   //Altera CXL IP drive it to 10'd0(1T/R)    
  input         [3:0]          aximm_awregion   ,   //Altera CXL IP don't use it and drive it to 'd0;    
  input                        aximm_awuser     ,   //Altera CXL IP don't use it and drive it to 'd0;    
  input         [2:0]          aximm_awsize     ,   //Altera CXL IP drive it to 3'b110(64B/T)    
  input         [1:0]          aximm_awburst    ,   //Altera CXL IP drive it to 2'd0(fixed address)   
  input         [2:0]          aximm_awprot     ,   //Altera CXL IP don't use it and drive it to 'd0;   
  input         [3:0]          aximm_awqos      ,   //Altera CXL IP don't use it and drive it to 'd0;   
  input         [3:0]          aximm_awcache    ,   //Altera CXL IP don't use it and drive it to 'd0;   
  input         [1:0]          aximm_awlock     ,   //Altera CXL IP don't use it and drive it to 'd0;   
  output  logic                aximm_awready    ,
  /* write data channel
   */
  input                        aximm_wvalid     ,          
  input         [511:0]        aximm_wdata      ,           
  input         [63:0]         aximm_wstrb      ,           
  input                        aximm_wlast      ,           
  input                        aximm_wuser      ,  //Altera CXL IP use it as "Poison" bit. But the "poison" feature is not implemented!         
  output  logic                aximm_wready     ,
  /* write response channel
   */
  output  logic                aximm_bvalid     ,
  output  logic [7:0]          aximm_bid        ,
  output  logic                aximm_buser      ,  //Altera CXL IP don't use it and drive it to 'd0;
  output  logic [1:0]          aximm_bresp      ,
  input                        aximm_bready     ,               
  /* read address channel
   */
  input                        aximm_arvalid    ,         
  input         [7:0]          aximm_arid       ,         
  input         [51:0]         aximm_araddr     ,         
  input         [9:0]          aximm_arlen      ,  //Altera CXL IP drive it to 10'd0(1T/R)       
  input         [3:0]          aximm_arregion   ,  //Altera CXL IP don't use it and drive it to 'd0;       
  input                        aximm_aruser     ,  //Altera CXL IP don't use it and drive it to 'd0;       
  input         [2:0]          aximm_arsize     ,  //Altera CXL IP drive it to 3'b110(64B/T)       
  input         [1:0]          aximm_arburst    ,  //Altera CXL IP drive it to 2'd0(fixed address)        
  input         [2:0]          aximm_arprot     ,  //Altera CXL IP don't use it and drive it to 'd0;       
  input         [3:0]          aximm_arqos      ,  //Altera CXL IP don't use it and drive it to 'd0;       
  input         [3:0]          aximm_arcache    ,  //Altera CXL IP don't use it and drive it to 'd0;       
  input         [1:0]          aximm_arlock     ,  //Altera CXL IP don't use it and drive it to 'd0;       
  output  logic                aximm_arready    , 
   /* read response channel
    */
  output  logic                aximm_rvalid  , 
  output  logic                aximm_rlast   ,
  output  logic [7:0]          aximm_rid     ,
  output  logic [511:0]        aximm_rdata   ,
  output  logic                aximm_ruser   , //Altera CXL IP use it as "Poison" bit. But the "poison" feature is not implemented!
  output        [1:0]          aximm_rresp   , //"00":OK; "01":EXOK; "10":SLVERR; "11":DECERR
  input                        aximm_rready  ,   

  // csr_clk 0000 - FFFF @pcie_clk
  input logic [15:0]  cfg_avmm_address,
  input logic         cfg_avmm_write,
  input logic         cfg_avmm_read,
  input logic [31:0]  cfg_avmm_writedata,
  input logic [3:0]   cfg_avmm_byteenable,
  output logic        cfg_avmm_waitrequest,
  output logic [31:0] cfg_avmm_readdata,
  output logic        cfg_avmm_readdatavalid,

  // m2b csr 0000 - 3FFF @csr_clk
  input logic [13:0]  m2b_avmm_address,
  input logic         m2b_avmm_write,
  input logic         m2b_avmm_read,
  input logic [31:0]  m2b_avmm_writedata,
  input logic [3:0]   m2b_avmm_byteenable,
  output logic        m2b_avmm_waitrequest,
  output logic [31:0] m2b_avmm_readdata,
  output logic        m2b_avmm_readdatavalid,

  // core_clk_250m
  input logic [NTC_DMA_AW-1:0]    ssdinit_avmm_address,
  input logic                     ssdinit_avmm_write,
  input logic                     ssdinit_avmm_read,
  input logic [NTC_DMA_DW-1:0]    ssdinit_avmm_writedata,
  input logic [NTC_DMA_BW-1:0]    ssdinit_avmm_byteenable,
  input logic [NTC_DMA_CW-1:0]    ssdinit_avmm_burstcount,
  output logic                    ssdinit_avmm_waitrequest,
  output logic [NTC_DMA_DW-1:0]   ssdinit_avmm_readdata,
  output logic                    ssdinit_avmm_readdatavalid,

  output logic [NTC_MMIO_AW-1:0]  ntcinit_avmm_address,
  output logic                    ntcinit_avmm_write,
  output logic                    ntcinit_avmm_read,
  output logic [NTC_MMIO_DW-1:0]  ntcinit_avmm_writedata,
  output logic [NTC_MMIO_BW-1:0]  ntcinit_avmm_byteenable,
  output logic [NTC_MMIO_CW-1:0]  ntcinit_avmm_burstcount,
  input logic                     ntcinit_avmm_waitrequest,
  input logic [NTC_MMIO_DW-1:0]   ntcinit_avmm_readdata,
  input logic                     ntcinit_avmm_readdatavalid
  // i_clk_mc
  ,
  output logic                  mcdat_waitrequest   ,
  output logic    [511:0]       mcdat_readdata      ,
  output logic                  mcdat_readdatavalid ,
  input logic    [511:0]        mcdat_writedata     ,
  input logic    [51:0]         mcdat_address       ,
  input logic    [63:0]         mcdat_byteenable    ,
  input logic                   mcdat_read          ,
  input logic                   mcdat_write
);

`include "cxl_mem_expansion_chip_defines.svh"
import ntc_pkg::*;
import chai_cl2b_config_pkg::*;

  logic [31:0] glb_cfg_reg;

  // chai_top_inst :m2b_nvme <--> ntc_adapter_4chai
  logic [NVME_CMD_CID_WIDTH-1:0]         s_m2b_nvme_cmdcid             ;
  logic [NVME_CMD_LBA_WIDTH-1:0]         s_m2b_nvme_cmdlba             ;
  logic [NVME_CMD_OPCODE_WIDTH-1:0]      s_m2b_nvme_cmdopcode          ;
  logic [NVME_CMD_PRPADR_WIDTH-1:0]      s_m2b_nvme_cmdprp1_addr       ;
  logic [NVME_CMD_SECCNT_WIDTH-1:0]      s_m2b_nvme_cmdsectcnt         ;
  logic                                  s_m2b_nvme_sq_entry_ready     ;
  logic [NVME_MAX_LBA_WIDTH-1:0]         s_m2b_nvme_maxlba             ;
  logic [NVME_MAX_NTAG_WIDTH-1:0]        s_m2b_nvme_maxnumtags         ;
  logic [NVME_BLK_SIZE_WIDTH-1:0]        s_m2b_nvme_blocksize          ;
  logic [NVME_PAGE_SIZE_WIDTH-1:0]       s_m2b_nvme_pagesize           ;
  logic [NVME_MAX_XFR_WIDTH-1:0]         s_m2b_nvme_maxtransfersize    ;
  logic                                  s_m2b_nvme_sq_entry_done      ;
  logic                                  s_m2b_nvme_sq_fifo_full       ;
  logic                                  s_m2b_nvme_sq_cmd_ctx_error   ;
  logic                                  s_m2b_nvme_linkstatus         ;
  logic                                  s_m2b_nvme_cmdpending         ;
  logic                                  s_m2b_nvme_cq_fifo_pop        ;
  logic [NVME_CMD_CID_WIDTH-1:0]         s_m2b_nvme_cqcmdcid           ;
  logic [NVME_CQSTS_WIDTH-1:0]           s_m2b_nvme_cqcmdstatus        ;
  logic                                  s_m2b_nvme_cq_fifo_empty      ;

  logic [PCIE_AVMM_DATA_WIDTH-1:0]       s_m2b_pcie_avmm_readdata      ;
  logic                                  s_m2b_pcie_avmm_readdatavalid ;
  logic                                  s_m2b_pcie_avmm_waitrequest   ;
  logic [PCIE_AVMM_ADDR_WIDTH-1:0]       s_m2b_pcie_avmm_address       ;
  logic                                  s_m2b_pcie_avmm_read          ;
  logic                                  s_m2b_pcie_avmm_write         ;
  logic                                  s_m2b_pcie_avmm_chipselect    ;
  logic [PCIE_AVMM_DATA_WIDTH-1:0]       s_m2b_pcie_avmm_writedata     ;

  chai_cl2b_aximm_top chai_top_inst (
    .i_aximm_clk                      ( cxl_clk          )
    ,.i_async_rst_aximm_n             ( cxl_rst_n        )
    ,.i_mgmtif_clk                    ( csr_clk          )
    ,.i_async_rst_mgmtif_n            ( csr_rst_n        )
    ,.i_clk_pcie                      ( core_clk_250m    )
    ,.i_async_rst_pcie_n              ( core_250m_rst_n  )
    ,.i_clk_mc                        ( core_clk_200m    )
    ,.i_async_rst_mc_n                ( core_200m_rst_n  )

    ,.i_aximm_awvalid                 ( aximm_awvalid  )
    ,.i_aximm_awid                    ( aximm_awid     )
    ,.i_aximm_awaddr                  ( aximm_awaddr   )
    ,.i_aximm_awlen                   ( aximm_awlen    )
    ,.i_aximm_awregion                ( aximm_awregion )
    ,.i_aximm_awuser                  ( aximm_awuser   )
    ,.i_aximm_awsize                  ( aximm_awsize   )
    ,.i_aximm_awburst                 ( aximm_awburst  )
    ,.i_aximm_awprot                  ( aximm_awprot   )
    ,.i_aximm_awqos                   ( aximm_awqos    )
    ,.i_aximm_awcache                 ( aximm_awcache  )
    ,.i_aximm_awlock                  ( aximm_awlock   )
    ,.o_aximm_awready                 ( aximm_awready  )
    ,.i_aximm_wvalid                  ( aximm_wvalid   )
    ,.i_aximm_wdata                   ( aximm_wdata    )
    ,.i_aximm_wstrb                   ( aximm_wstrb    )
    ,.i_aximm_wlast                   ( aximm_wlast    )
    ,.i_aximm_wuser                   ( aximm_wuser    )
    ,.o_aximm_wready                  ( aximm_wready   )
    ,.o_aximm_bvalid                  ( aximm_bvalid   )
    ,.o_aximm_bid                     ( aximm_bid      )
    ,.o_aximm_buser                   ( aximm_buser    )
    ,.o_aximm_bresp                   ( aximm_bresp    )
    ,.i_aximm_bready                  ( aximm_bready   )
    ,.i_aximm_arvalid                 ( aximm_arvalid  )
    ,.i_aximm_arid                    ( aximm_arid     )
    ,.i_aximm_araddr                  ( aximm_araddr   )
    ,.i_aximm_arlen                   ( aximm_arlen    )
    ,.i_aximm_arregion                ( aximm_arregion )
    ,.i_aximm_aruser                  ( aximm_aruser   )
    ,.i_aximm_arsize                  ( aximm_arsize   )
    ,.i_aximm_arburst                 ( aximm_arburst  )
    ,.i_aximm_arprot                  ( aximm_arprot   )
    ,.i_aximm_arqos                   ( aximm_arqos    )
    ,.i_aximm_arcache                 ( aximm_arcache  )
    ,.i_aximm_arlock                  ( aximm_arlock   )
    ,.o_aximm_arready                 ( aximm_arready  )
    ,.o_aximm_rvalid                  ( aximm_rvalid   )
    ,.o_aximm_rlast                   ( aximm_rlast    )
    ,.o_aximm_rid                     ( aximm_rid      )
    ,.o_aximm_rdata                   ( aximm_rdata    )
    ,.o_aximm_ruser                   ( aximm_ruser    )
    ,.o_aximm_rresp                   ( aximm_rresp    )
    ,.i_aximm_rready                  ( aximm_rready   )
 
    ,.o_mcsb_cl2b_nvme_ready          ()

    ,.o_nvme_cmdcid                   ( s_m2b_nvme_cmdcid           )
    ,.o_nvme_cmdlba                   ( s_m2b_nvme_cmdlba           )
    ,.o_nvme_cmdopcode                ( s_m2b_nvme_cmdopcode        )
    ,.o_nvme_cmdprp1_addr             ( s_m2b_nvme_cmdprp1_addr     )
    ,.o_nvme_cmdsectcnt               ( s_m2b_nvme_cmdsectcnt       )
    ,.o_nvme_sq_entry_ready           ( s_m2b_nvme_sq_entry_ready   )
    ,.i_nvme_maxlba                   ( s_m2b_nvme_maxlba           )
    ,.i_nvme_maxnumtags               ( s_m2b_nvme_maxnumtags       )
    ,.i_nvme_blocksize                ( s_m2b_nvme_blocksize        )
    ,.i_nvme_pagesize                 ( s_m2b_nvme_pagesize         )
    ,.i_nvme_maxtransfersize          ( s_m2b_nvme_maxtransfersize  )
    ,.i_nvme_sq_entry_done            ( s_m2b_nvme_sq_entry_done    )
    ,.i_nvme_sq_fifo_full             ( s_m2b_nvme_sq_fifo_full     )
    ,.i_nvme_sq_cmd_ctx_error         ( s_m2b_nvme_sq_cmd_ctx_error )
    ,.i_nvme_linkstatus               ( s_m2b_nvme_linkstatus       )
    ,.i_nvme_cmdpending               ( s_m2b_nvme_cmdpending       )

    ,.o_nvme_cq_fifo_pop              ( s_m2b_nvme_cq_fifo_pop      )
    ,.i_nvme_cqcmdcid                 ( s_m2b_nvme_cqcmdcid         )
    ,.i_nvme_cqcmdstatus              ( s_m2b_nvme_cqcmdstatus      )
    ,.i_nvme_cq_fifo_empty            ( s_m2b_nvme_cq_fifo_empty    )

    ,.o_pcie_avmm_readdata            ( s_m2b_pcie_avmm_readdata      )
    ,.o_pcie_avmm_readdatavalid       ( s_m2b_pcie_avmm_readdatavalid )
    ,.o_pcie_avmm_waitrequest         ( s_m2b_pcie_avmm_waitrequest   )
    ,.i_pcie_avmm_address             ( s_m2b_pcie_avmm_address       )
    ,.i_pcie_avmm_read                ( s_m2b_pcie_avmm_read          )
    ,.i_pcie_avmm_write               ( s_m2b_pcie_avmm_write         )
    ,.i_pcie_avmm_chipselect          ( s_m2b_pcie_avmm_chipselect    )
    ,.i_pcie_avmm_writedata           ( s_m2b_pcie_avmm_writedata     )

    ,.o_mgmt_avs_waitrequest          ( m2b_avmm_waitrequest   )
    ,.o_mgmt_avs_readdatavalid        ( m2b_avmm_readdatavalid     )
    ,.o_mgmt_avs_readdata             ( m2b_avmm_readdata      )
    ,.i_mgmt_avs_writedata            ( m2b_avmm_writedata     )
    ,.i_mgmt_avs_address              ( m2b_avmm_address       )
    ,.i_mgmt_avs_read                 ( m2b_avmm_read          )
    ,.i_mgmt_avs_write                ( m2b_avmm_write         )

  ,.mcdat_avmm_waitrequest   (mcdat_waitrequest  )
  ,.mcdat_avmm_readdata      (mcdat_readdata     )
  ,.mcdat_avmm_readdatavalid (mcdat_readdatavalid)
  ,.mcdat_avmm_writedata     (mcdat_writedata    )
  ,.mcdat_avmm_address       (mcdat_address      )
  ,.mcdat_avmm_byteenable    (mcdat_byteenable   )
  ,.mcdat_avmm_read          (mcdat_read         )
  ,.mcdat_avmm_write         (mcdat_write        )

  ,.glb_cfg_reg              (glb_cfg_reg        )
    );

  localparam NUM_NTC_CH = 1;
  logic [NUM_NTC_CH-1:0]                            s_ntc_io_req_valid             ;
  logic [NUM_NTC_CH-1:0][CONTEXT_ID_WIDTH-1:0]      s_ntc_io_req_context_id        ;
  logic [NUM_NTC_CH-1:0][NUM_DEVICES_WIDTH-1:0]     s_ntc_io_req_device_id         ;
  logic [NUM_NTC_CH-1:0][IO_DATA_WIDTH-1:0]         s_ntc_io_req_data              ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_io_req_sop               ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_io_req_eop               ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_io_req_ready             ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_resp_valid      ;
  logic [NUM_NTC_CH-1:0][CONTEXT_ID_WIDTH-1:0]      s_ntc_data_cpl_resp_context_id ;
  logic [NUM_NTC_CH-1:0][DATA_CPL_RSP_WIDTH-1:0]    s_ntc_data_cpl_resp_data       ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_resp_type       ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_resp_sop        ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_resp_eop        ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_resp_ready      ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_rd_req_valid         ;
  logic [NUM_NTC_CH-1:0][MEM_RD_ADDR_WIDTH-1:0]     s_ntc_mem_rd_req_mem_addr      ;
  logic [NUM_NTC_CH-1:0][CONTEXT_ID_WIDTH-1:0]      s_ntc_mem_rd_req_context_id    ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_rd_req_sop           ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_rd_req_eop           ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_rd_req_ready         ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_ready       ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_valid       ;
  logic [NUM_NTC_CH-1:0][CONTEXT_ID_WIDTH-1:0]      s_ntc_data_cpl_req_context_id  ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_io_cpl_type ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_rd_wr_type  ;
  logic [NUM_NTC_CH-1:0][DATA_CPL_REQ_WIDTH-1:0]    s_ntc_data_cpl_req_data        ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_sop         ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_data_cpl_req_eop         ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_data_resp_valid      ;
  logic [NUM_NTC_CH-1:0][MEM_DATA_RSP_WIDTH-1:0]    s_ntc_mem_data_resp_mem_data   ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_data_resp_sop        ;
  logic [NUM_NTC_CH-1:0]                            s_ntc_mem_data_resp_eop        ;

  // TODO, csr for nvme ctrl
  logic       [31:0]  csr_nsid                = 32'h0;
  logic       [63:0]  csr_mptr                = 64'h0;
  logic       [3:0]   csr_prinfo              = 4'h0;
  logic               csr_nvmeif_ready;
  logic       [7:0]   csr_dsm                 = 8'h0;
  logic       [31:0]  csr_expectedinitialLBRT = 32'h0;
  logic       [15:0]  csr_expectedLBATM       = 16'h0;
  logic       [15:0]  csr_expectedLBAT        = 16'h0;
  logic       [31:0]  csr_statics;

  assign csr_nvmeif_ready = glb_cfg_reg[0];

  // Instance of ntc_adapter_4chai
  ntc_adapter_4chai ntc_adapter_inst (
    // Clock and Reset
    .i_mgmt_if_clk                  (csr_clk       ), // Management interface clock
    .i_chai_cl2b_mc_clk             (core_clk_200m ), // CHAI CL2B management clock (200MHz)
    .i_chai_cl2b_pcie_clk           (core_clk_250m ), // CHAI CL2B PCIe clock (250MHz)
    .i_ntc_wrapper_clk              (cxl_clk       ), // NTC wrapper clock (500MHz)
    .i_mgmt_if_srst                 (csr_rst_n     ), // Management interface reset
    .i_ntc_adaptor_logic_arst       (~cxl_rst_n    ), // Function reset

    // CSR Interface
    .i_csr_nsid                     (csr_nsid               ), // Namespace ID
    .i_csr_mptr                     (csr_mptr               ), // Memory pointer
    .i_csr_prinfo                   (csr_prinfo             ), // PRINFO field
    .i_csr_nvmeif_ready             (csr_nvmeif_ready       ), // NVMe interface ready
    .i_csr_dsm                      (csr_dsm                ), // DSM field
    .i_csr_expectedinitialLBRT      (csr_expectedinitialLBRT), // Expected initial LBRT
    .i_csr_expectedLBATM            (csr_expectedLBATM      ), // Expected LBATM
    .i_csr_expectedLBAT             (csr_expectedLBAT       ), // Expected LBAT
    .o_csr_statics                  (csr_statics            ), // CSR statistics output

    // CHAI CL2B Block Interface
    // NVMe Submission Interface
    .i_chai_nvme_cmdcid             (s_m2b_nvme_cmdcid           ), // NVMe command CID
    .i_chai_nvme_cmdlba             (s_m2b_nvme_cmdlba           ), // NVMe command LBA
    .i_chai_nvme_cmdopcode          (s_m2b_nvme_cmdopcode        ), // NVMe command opcode
    .i_chai_nvme_cmdprp1_addr       (s_m2b_nvme_cmdprp1_addr     ), // NVMe command PRP1 address
    .i_chai_nvme_cmdsectcnt         (s_m2b_nvme_cmdsectcnt       ), // NVMe command sector count
    .i_chai_nvme_sq_entry_ready     (s_m2b_nvme_sq_entry_ready   ), // NVMe SQ entry ready
    .o_chai_nvme_maxlba             (s_m2b_nvme_maxlba           ), // Maximum LBA
    .o_chai_nvme_maxnumtags         (s_m2b_nvme_maxnumtags       ), // Maximum number of tags
    .o_chai_nvme_blocksize          (s_m2b_nvme_blocksize        ), // Block size
    .o_chai_nvme_pagesize           (s_m2b_nvme_pagesize         ), // Page size
    .o_chai_nvme_maxtransfersize    (s_m2b_nvme_maxtransfersize  ), // Maximum transfer size
    .o_chai_nvme_sq_entry_done      (s_m2b_nvme_sq_entry_done    ), // NVMe SQ entry done
    .o_chai_nvme_sq_fifo_full       (s_m2b_nvme_sq_fifo_full     ), // NVMe SQ FIFO full
    .o_chai_nvme_sq_cmd_ctx_error   (s_m2b_nvme_sq_cmd_ctx_error ), // NVMe SQ command context error
    .o_chai_nvme_linkstatus         (s_m2b_nvme_linkstatus       ), // NVMe link status
    .o_chai_nvme_cmdpending         (s_m2b_nvme_cmdpending       ), // NVMe command pending

    // NVMe Completion Interface
    .i_chai_nvme_cq_fifo_pop        (s_m2b_nvme_cq_fifo_pop      ), // NVMe CQ FIFO pop
    .o_chai_nvme_cqcmdcid           (s_m2b_nvme_cqcmdcid         ), // NVMe CQ command CID
    .o_chai_nvme_cqcmdstatus        (s_m2b_nvme_cqcmdstatus      ), // NVMe CQ command status
    .o_chai_nvme_cq_fifo_empty      (s_m2b_nvme_cq_fifo_empty    ), // NVMe CQ FIFO empty

    // PCIe AVMM Interface
    .i_chai_pcie_avmm_readdata      (s_m2b_pcie_avmm_readdata      ), // PCIe AVMM read data
    .i_chai_pcie_avmm_readdatavalid (s_m2b_pcie_avmm_readdatavalid ), // PCIe AVMM read data valid
    .i_chai_pcie_avmm_waitrequest   (s_m2b_pcie_avmm_waitrequest   ), // PCIe AVMM wait request
    .o_chai_pcie_avmm_address       (s_m2b_pcie_avmm_address       ), // PCIe AVMM address
    .o_chai_pcie_avmm_read          (s_m2b_pcie_avmm_read          ), // PCIe AVMM read
    .o_chai_pcie_avmm_write         (s_m2b_pcie_avmm_write         ), // PCIe AVMM write
    .o_chai_pcie_avmm_chipselect    (s_m2b_pcie_avmm_chipselect    ), // PCIe AVMM chip select
    .o_chai_pcie_avmm_writedata     (s_m2b_pcie_avmm_writedata     ), // PCIe AVMM write data

    // NTC Wrapper Relevant Interface
    // NTC Tx Path
    .o_ntc_io_req_valid             (s_ntc_io_req_valid            [0]), // IO request valid
    .o_ntc_io_req_context_id        (s_ntc_io_req_context_id       [0]), // IO request context ID
    .o_ntc_io_req_device_id         (s_ntc_io_req_device_id        [0]), // IO request device ID
    .o_ntc_io_req_data              (s_ntc_io_req_data             [0]), // IO request data
    .o_ntc_io_req_sop               (s_ntc_io_req_sop              [0]), // IO request start of packet
    .o_ntc_io_req_eop               (s_ntc_io_req_eop              [0]), // IO request end of packet
    .i_ntc_io_req_ready             (s_ntc_io_req_ready            [0]), // IO request ready

    // Read Data Response and CPL Response
    .o_ntc_data_cpl_resp_valid      (s_ntc_data_cpl_resp_valid     [0]), // Data/CPL response valid
    .o_ntc_data_cpl_resp_context_id (s_ntc_data_cpl_resp_context_id[0]), // Data/CPL response context ID
    .o_ntc_data_cpl_resp_data       (s_ntc_data_cpl_resp_data      [0]), // Data/CPL response data
    .o_ntc_data_cpl_resp_type       (s_ntc_data_cpl_resp_type      [0]), // Data/CPL response type
    .o_ntc_data_cpl_resp_sop        (s_ntc_data_cpl_resp_sop       [0]), // Data/CPL response start of packet
    .o_ntc_data_cpl_resp_eop        (s_ntc_data_cpl_resp_eop       [0]), // Data/CPL response end of packet
    .i_ntc_data_cpl_resp_ready      (s_ntc_data_cpl_resp_ready     [0]), // Data/CPL response ready

    // Memory Read Request
    .o_ntc_mem_rd_req_valid         (s_ntc_mem_rd_req_valid        [0]), // Memory read request valid
    .o_ntc_mem_rd_req_mem_addr      (s_ntc_mem_rd_req_mem_addr     [0]), // Memory read request memory address
    .o_ntc_mem_rd_req_context_id    (s_ntc_mem_rd_req_context_id   [0]), // Memory read request context ID
    .o_ntc_mem_rd_req_sop           (s_ntc_mem_rd_req_sop          [0]), // Memory read request start of packet
    .o_ntc_mem_rd_req_eop           (s_ntc_mem_rd_req_eop          [0]), // Memory read request end of packet
    .i_ntc_mem_rd_req_ready         (s_ntc_mem_rd_req_ready        [0]), // Memory read request ready

    // NTC Rx Path
    // Data CPL Request
    .o_ntc_data_cpl_req_ready       (s_ntc_data_cpl_req_ready       [0]), // Data CPL request ready
    .i_ntc_data_cpl_req_valid       (s_ntc_data_cpl_req_valid       [0]), // Data CPL request valid
    .i_ntc_data_cpl_req_context_id  (s_ntc_data_cpl_req_context_id  [0]), // Data CPL request context ID
    .i_ntc_data_cpl_req_io_cpl_type (s_ntc_data_cpl_req_io_cpl_type [0]), // Data CPL request IO/CPL type
    .i_ntc_data_cpl_req_rd_wr_type  (s_ntc_data_cpl_req_rd_wr_type  [0]), // Data CPL request read/write type
    .i_ntc_data_cpl_req_data        (s_ntc_data_cpl_req_data        [0]), // Data CPL request data
    .i_ntc_data_cpl_req_sop         (s_ntc_data_cpl_req_sop         [0]), // Data CPL request start of packet
    .i_ntc_data_cpl_req_eop         (s_ntc_data_cpl_req_eop         [0]), // Data CPL request end of packet

    // Memory Read Data Response
    .i_ntc_mem_data_resp_valid      (s_ntc_mem_data_resp_valid      [0]), // Memory data response valid
    .i_ntc_mem_data_resp_mem_data   (s_ntc_mem_data_resp_mem_data   [0]), // Memory data response memory data
    .i_ntc_mem_data_resp_sop        (s_ntc_mem_data_resp_sop        [0]), // Memory data response start of packet
    .i_ntc_mem_data_resp_eop        (s_ntc_mem_data_resp_eop        [0])  // Memory data response end of packet
  );

  shell_if_clk csr_clk_if();
  shell_if_clk pcie_clk_if();

  assign csr_clk_if.clk     = csr_clk;
  assign csr_clk_if.arst_n  = 1'b1;
  assign csr_clk_if.srst    = ~csr_rst_n;
  assign csr_clk_if.locked  = 1'b1;
  assign csr_clk_if.enable  = 1'b1;

  assign pcie_clk_if.clk    = core_clk_250m;
  assign pcie_clk_if.arst_n = 1'b1;
  assign pcie_clk_if.srst   = ~core_250m_rst_n;
  assign pcie_clk_if.locked = 1'b1;
  assign pcie_clk_if.enable = 1'b1;

  shell_if_avmm       #(.AW(32),          .DW(32),          .BW(4),           .SW(25))            s_ntc_wrapper_avmm_if           (.clk(csr_clk_if));
  shell_if_burst_avmm #(.AW(NTC_DMA_AW),  .BW(NTC_DMA_BW),  .CW(NTC_DMA_CW),  .DW(NTC_DMA_DW))    s_ssdinit_avmm_if[NUM_NTC_CH]   (.clk(core_clk_250m), .srst(pcie_app_srst));
  shell_if_burst_avmm #(.AW(NTC_MMIO_AW), .BW(NTC_MMIO_BW), .CW(NTC_MMIO_CW), .DW(NTC_MMIO_DW))   s_ntcinit_avmm_if[NUM_NTC_CH]   (.clk(core_clk_250m), .srst(pcie_app_srst));

  assign s_ntc_wrapper_avmm_if.address    = cfg_avmm_address;
  assign s_ntc_wrapper_avmm_if.write      = cfg_avmm_write;
  assign s_ntc_wrapper_avmm_if.read       = cfg_avmm_read;
  assign s_ntc_wrapper_avmm_if.writedata  = cfg_avmm_writedata;
  assign s_ntc_wrapper_avmm_if.byteenable = cfg_avmm_byteenable;
  assign cfg_avmm_waitrequest             = s_ntc_wrapper_avmm_if.waitrequest;
  assign cfg_avmm_readdata                = s_ntc_wrapper_avmm_if.readdata;
  assign cfg_avmm_readdatavalid           = s_ntc_wrapper_avmm_if.readvalid;

  assign s_ssdinit_avmm_if[0].address     = ssdinit_avmm_address;
  assign s_ssdinit_avmm_if[0].write       = ssdinit_avmm_write;
  assign s_ssdinit_avmm_if[0].read        = ssdinit_avmm_read;
  assign s_ssdinit_avmm_if[0].writedata   = ssdinit_avmm_writedata;
  assign s_ssdinit_avmm_if[0].byteenable  = ssdinit_avmm_byteenable;
  assign s_ssdinit_avmm_if[0].burstcount  = ssdinit_avmm_burstcount;
  assign ssdinit_avmm_waitrequest         = s_ssdinit_avmm_if[0].waitrequest;
  assign ssdinit_avmm_readdata            = s_ssdinit_avmm_if[0].readdata;
  assign ssdinit_avmm_readdatavalid       = s_ssdinit_avmm_if[0].readvalid;

  assign ntcinit_avmm_address             = s_ntcinit_avmm_if[0].address;
  assign ntcinit_avmm_write               = s_ntcinit_avmm_if[0].write;
  assign ntcinit_avmm_read                = s_ntcinit_avmm_if[0].read;
  assign ntcinit_avmm_writedata           = s_ntcinit_avmm_if[0].writedata;
  assign ntcinit_avmm_byteenable          = s_ntcinit_avmm_if[0].byteenable;
  assign ntcinit_avmm_burstcount          = s_ntcinit_avmm_if[0].burstcount;
  assign s_ntcinit_avmm_if[0].waitrequest = ntcinit_avmm_waitrequest;
  assign s_ntcinit_avmm_if[0].readdata    = ntcinit_avmm_readdata;
  assign s_ntcinit_avmm_if[0].readvalid   = ntcinit_avmm_readdatavalid;

  ntc_wrapper_top #(
     .NTC_NUM_CHANNELS                    ( 1 )
  ) ntc_wrapper_inst (
     .sys_clk_if                          ( pcie_clk_if    )
    ,.csr_clk_if                          ( csr_clk_if     )
  
    // Configuration Interface for each channel
    ,.wrapper_cfg_avmm_if                 ( s_ntc_wrapper_avmm_if      )
  
    // BAM Adapter interface for each channel
    ,.ssdinit_avmm_if                     ( s_ssdinit_avmm_if          )
    
    // BAS Adapter interface for each channel
    ,.ntcinit_avmm_if                     ( s_ntcinit_avmm_if          )

    // NTC Tx Path, from External Agent to Drive for each channel
    ,.i_io_req_valid                      ( s_ntc_io_req_valid             )
    ,.i_io_req_context_id                 ( s_ntc_io_req_context_id        )
    ,.i_io_req_device_id                  ( s_ntc_io_req_device_id         )
    ,.i_io_req_data                       ( s_ntc_io_req_data              )
    ,.i_io_req_sop                        ( s_ntc_io_req_sop               )
    ,.i_io_req_eop                        ( s_ntc_io_req_eop               )
    ,.o_io_req_ready                      ( s_ntc_io_req_ready             )

    // Read Data Resp and CPL Resp for each channel
    ,.i_data_cpl_resp_valid               ( s_ntc_data_cpl_resp_valid      )
    ,.i_data_cpl_resp_context_id          ( s_ntc_data_cpl_resp_context_id )
    ,.i_data_cpl_resp_data                ( s_ntc_data_cpl_resp_data       )
    ,.i_data_cpl_resp_type                ( s_ntc_data_cpl_resp_type       )
    ,.i_data_cpl_resp_sop                 ( s_ntc_data_cpl_resp_sop        )
    ,.i_data_cpl_resp_eop                 ( s_ntc_data_cpl_resp_eop        )
    ,.o_data_cpl_resp_ready               ( s_ntc_data_cpl_resp_ready      )

    // Mem Read Request for each channel
    ,.i_mem_rd_req_valid                  ( s_ntc_mem_rd_req_valid         )
    ,.i_mem_rd_req_mem_addr               ( s_ntc_mem_rd_req_mem_addr      )
    ,.i_mem_rd_req_sop                    ( s_ntc_mem_rd_req_sop           )
    ,.i_mem_rd_req_eop                    ( s_ntc_mem_rd_req_eop           )
    ,.i_mem_rd_req_context_id             ( s_ntc_mem_rd_req_context_id    )
    ,.o_mem_rd_req_ready                  ( s_ntc_mem_rd_req_ready         )

    // NTC Rx Path, from Drive to External Agent for each channel
    ,.i_data_cpl_req_ready                ( s_ntc_data_cpl_req_ready       )
    ,.o_data_cpl_req_valid                ( s_ntc_data_cpl_req_valid       )
    ,.o_data_cpl_req_context_id           ( s_ntc_data_cpl_req_context_id  )
    ,.o_data_cpl_req_io_cpl_type          ( s_ntc_data_cpl_req_io_cpl_type )
    ,.o_data_cpl_req_rd_wr_type           ( s_ntc_data_cpl_req_rd_wr_type  )
    ,.o_data_cpl_req_data                 ( s_ntc_data_cpl_req_data        )
    ,.o_data_cpl_req_sop                  ( s_ntc_data_cpl_req_sop         )
    ,.o_data_cpl_req_eop                  ( s_ntc_data_cpl_req_eop         )

    // Mem Rd Data Resp for each channel
    ,.o_mem_data_resp_valid               ( s_ntc_mem_data_resp_valid      )
    ,.o_mem_data_resp_mem_data            ( s_ntc_mem_data_resp_mem_data   )
    ,.o_mem_data_resp_sop                 ( s_ntc_mem_data_resp_sop        )
    ,.o_mem_data_resp_eop                 ( s_ntc_mem_data_resp_eop        )

    ,.o_interrupt                         (                                )
    ,.glb_cfg_reg                         ( glb_cfg_reg                    ) 
  );

endmodule
