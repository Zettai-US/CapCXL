//------------------------------------------------------------------------------
// chai_nvm.sv - Stub module (CapCXL build)
//------------------------------------------------------------------------------
// The original chai_nvm NVMe accelerator IP is not used in the CapCXL
// security architecture.  This stub preserves the Qsys port list so Platform
// Designer can still elaborate the system, but the internal logic (and all
// sub-module / package dependencies) has been removed.
//
// All AXI-MM slave ports accept and discard transactions.
// All Avalon-MM slave ports complete immediately with zero data.
// All master ports remain idle.
//------------------------------------------------------------------------------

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
  input core_clk_250m   ,
  input core_250m_rst_n ,
  input core_clk_200m   ,
  input core_200m_rst_n ,

  // CXL HDM AXIMM interface
  input                        aximm_awvalid    ,
  input         [7:0]          aximm_awid       ,
  input         [51:0]         aximm_awaddr     ,
  input         [9:0]          aximm_awlen      ,
  input         [3:0]          aximm_awregion   ,
  input                        aximm_awuser     ,
  input         [2:0]          aximm_awsize     ,
  input         [1:0]          aximm_awburst    ,
  input         [2:0]          aximm_awprot     ,
  input         [3:0]          aximm_awqos      ,
  input         [3:0]          aximm_awcache    ,
  input         [1:0]          aximm_awlock     ,
  output  logic                aximm_awready    ,
  input                        aximm_wvalid     ,
  input         [511:0]        aximm_wdata      ,
  input         [63:0]         aximm_wstrb      ,
  input                        aximm_wlast      ,
  input                        aximm_wuser      ,
  output  logic                aximm_wready     ,
  output  logic                aximm_bvalid     ,
  output  logic [7:0]          aximm_bid        ,
  output  logic                aximm_buser      ,
  output  logic [1:0]          aximm_bresp      ,
  input                        aximm_bready     ,
  input                        aximm_arvalid    ,
  input         [7:0]          aximm_arid       ,
  input         [51:0]         aximm_araddr     ,
  input         [9:0]          aximm_arlen      ,
  input         [3:0]          aximm_arregion   ,
  input                        aximm_aruser     ,
  input         [2:0]          aximm_arsize     ,
  input         [1:0]          aximm_arburst    ,
  input         [2:0]          aximm_arprot     ,
  input         [3:0]          aximm_arqos      ,
  input         [3:0]          aximm_arcache    ,
  input         [1:0]          aximm_arlock     ,
  output  logic                aximm_arready    ,
  output  logic                aximm_rvalid  ,
  output  logic                aximm_rlast   ,
  output  logic [7:0]          aximm_rid     ,
  output  logic [511:0]        aximm_rdata   ,
  output  logic                aximm_ruser   ,
  output        [1:0]          aximm_rresp   ,
  input                        aximm_rready  ,

  // CSR AVMM @pcie_clk
  input logic [15:0]  cfg_avmm_address,
  input logic         cfg_avmm_write,
  input logic         cfg_avmm_read,
  input logic [31:0]  cfg_avmm_writedata,
  input logic [3:0]   cfg_avmm_byteenable,
  output logic        cfg_avmm_waitrequest,
  output logic [31:0] cfg_avmm_readdata,
  output logic        cfg_avmm_readdatavalid,

  // m2b CSR @csr_clk
  input logic [13:0]  m2b_avmm_address,
  input logic         m2b_avmm_write,
  input logic         m2b_avmm_read,
  input logic [31:0]  m2b_avmm_writedata,
  input logic [3:0]   m2b_avmm_byteenable,
  output logic        m2b_avmm_waitrequest,
  output logic [31:0] m2b_avmm_readdata,
  output logic        m2b_avmm_readdatavalid,

  // SSD init AVMM @core_clk_250m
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

  //--------------------------------------------------------------------------
  // AXI-MM: accept and discard all transactions
  //--------------------------------------------------------------------------
  assign aximm_awready = 1'b1;
  assign aximm_wready  = 1'b1;
  assign aximm_arready = 1'b1;

  // No write responses
  assign aximm_bvalid  = 1'b0;
  assign aximm_bid     = 8'd0;
  assign aximm_buser   = 1'b0;
  assign aximm_bresp   = 2'b00;

  // No read responses
  assign aximm_rvalid  = 1'b0;
  assign aximm_rlast   = 1'b0;
  assign aximm_rid     = 8'd0;
  assign aximm_rdata   = 512'd0;
  assign aximm_ruser   = 1'b0;
  assign aximm_rresp   = 2'b00;

  //--------------------------------------------------------------------------
  // Avalon-MM slaves: no wait, no read data
  //--------------------------------------------------------------------------
  assign cfg_avmm_waitrequest    = 1'b0;
  assign cfg_avmm_readdata       = 32'd0;
  assign cfg_avmm_readdatavalid  = 1'b0;

  assign m2b_avmm_waitrequest    = 1'b0;
  assign m2b_avmm_readdata       = 32'd0;
  assign m2b_avmm_readdatavalid  = 1'b0;

  assign ssdinit_avmm_waitrequest   = 1'b0;
  assign ssdinit_avmm_readdata      = {NTC_DMA_DW{1'b0}};
  assign ssdinit_avmm_readdatavalid = 1'b0;

  //--------------------------------------------------------------------------
  // Avalon-MM master: idle
  //--------------------------------------------------------------------------
  assign ntcinit_avmm_address    = {NTC_MMIO_AW{1'b0}};
  assign ntcinit_avmm_write      = 1'b0;
  assign ntcinit_avmm_read       = 1'b0;
  assign ntcinit_avmm_writedata  = {NTC_MMIO_DW{1'b0}};
  assign ntcinit_avmm_byteenable = {NTC_MMIO_BW{1'b0}};
  assign ntcinit_avmm_burstcount = {NTC_MMIO_CW{1'b0}};

  //--------------------------------------------------------------------------
  // MC data AVMM: no wait, no read data
  //--------------------------------------------------------------------------
  assign mcdat_waitrequest   = 1'b0;
  assign mcdat_readdata      = 512'd0;
  assign mcdat_readdatavalid = 1'b0;

endmodule
