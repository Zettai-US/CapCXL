//------------------------------------------------------------------------------
// chai_nvm.sv - Stub module (CapCXL build)
//------------------------------------------------------------------------------
// The original chai_nvm NVMe accelerator IP is not used in the CapCXL
// security architecture.  This stub preserves the Qsys port list so Platform
// Designer can still elaborate the system, but the internal logic (and all
// sub-module / package dependencies) has been removed.
//
// All AXI-MM slave ports accept and discard transactions.
// Avalon-MM slave ports are backed by small on-chip SRAM windows.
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

  localparam int CFG_SRAM_AW       = 10;  // 4 KiB @ 32-bit
  localparam int M2B_SRAM_AW       = 10;  // 4 KiB @ 32-bit
  localparam int TYPE2_WIDE_AW     = 10;  // 32 KiB @ 256-bit
  localparam int TYPE3_MEM_AW      = 10;  // 64 KiB @ 512-bit

  localparam int CFG_SRAM_DEPTH    = 1 << CFG_SRAM_AW;
  localparam int M2B_SRAM_DEPTH    = 1 << M2B_SRAM_AW;
  localparam int TYPE2_WIDE_DEPTH  = 1 << TYPE2_WIDE_AW;
  localparam int TYPE3_MEM_DEPTH   = 1 << TYPE3_MEM_AW;

  localparam logic [31:0] CFG_MAGIC        = 32'h5432_5352; // T2SR
  localparam logic [31:0] M2B_MAGIC        = 32'h5432_4d32; // T2M2
  localparam logic [31:0] TYPE2_VERSION    = 32'h0001_0000;
  localparam logic [31:0] CFG_SRAM_BYTES   = 32'd1 << (CFG_SRAM_AW + 2);
  localparam logic [31:0] M2B_SRAM_BYTES   = 32'd1 << (M2B_SRAM_AW + 2);
  localparam logic [31:0] TYPE2_WIDE_BYTES = 32'd1 << (TYPE2_WIDE_AW + 5);

  logic [31:0]         cfg_sram       [0:CFG_SRAM_DEPTH-1];
  logic [31:0]         m2b_sram       [0:M2B_SRAM_DEPTH-1];
  logic [NTC_DMA_DW-1:0] type2_wide_sram [0:TYPE2_WIDE_DEPTH-1];
  logic [511:0]        type3_mem      [0:TYPE3_MEM_DEPTH-1];

  wire [CFG_SRAM_AW-1:0]   cfg_sram_idx   = cfg_avmm_address[2 +: CFG_SRAM_AW];
  wire [M2B_SRAM_AW-1:0]   m2b_sram_idx   = m2b_avmm_address[2 +: M2B_SRAM_AW];
  wire [TYPE2_WIDE_AW-1:0] type2_wide_idx = ssdinit_avmm_address[5 +: TYPE2_WIDE_AW];
  wire [TYPE3_MEM_AW-1:0]  type3_mem_idx  = mcdat_address[6 +: TYPE3_MEM_AW];

  function automatic [31:0] apply_be32;
    input [31:0] current;
    input [31:0] data;
    input [3:0]  byteenable;
    integer i;
    begin
      apply_be32 = current;
      for (i = 0; i < 4; i = i + 1) begin
        if (byteenable[i]) begin
          apply_be32[i*8 +: 8] = data[i*8 +: 8];
        end
      end
    end
  endfunction

  function automatic [NTC_DMA_DW-1:0] apply_be_ntc;
    input [NTC_DMA_DW-1:0] current;
    input [NTC_DMA_DW-1:0] data;
    input [NTC_DMA_BW-1:0] byteenable;
    integer i;
    begin
      apply_be_ntc = current;
      for (i = 0; i < NTC_DMA_BW; i = i + 1) begin
        if (byteenable[i]) begin
          apply_be_ntc[i*8 +: 8] = data[i*8 +: 8];
        end
      end
    end
  endfunction

  function automatic [511:0] apply_be512;
    input [511:0] current;
    input [511:0] data;
    input [63:0]  byteenable;
    integer i;
    begin
      apply_be512 = current;
      for (i = 0; i < 64; i = i + 1) begin
        if (byteenable[i]) begin
          apply_be512[i*8 +: 8] = data[i*8 +: 8];
        end
      end
    end
  endfunction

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
  // Type2 SRAM/control windows: p1 BAM BAR reaches these through interpreter_1.
  //--------------------------------------------------------------------------
  assign cfg_avmm_waitrequest    = 1'b0;
  assign m2b_avmm_waitrequest    = 1'b0;
  assign ssdinit_avmm_waitrequest   = 1'b0;

  always_ff @(posedge csr_clk or negedge csr_rst_n) begin
    if (!csr_rst_n) begin
      cfg_avmm_readdata      <= 32'd0;
      cfg_avmm_readdatavalid <= 1'b0;
    end else begin
      cfg_avmm_readdatavalid <= cfg_avmm_read;

      if (cfg_avmm_write) begin
        cfg_sram[cfg_sram_idx] <= apply_be32(
          cfg_sram[cfg_sram_idx],
          cfg_avmm_writedata,
          cfg_avmm_byteenable
        );
      end

      case (cfg_avmm_address[15:2])
        14'h0000: cfg_avmm_readdata <= CFG_MAGIC;
        14'h0001: cfg_avmm_readdata <= TYPE2_VERSION;
        14'h0002: cfg_avmm_readdata <= CFG_SRAM_BYTES;
        14'h0003: cfg_avmm_readdata <= TYPE2_WIDE_BYTES;
        default:  cfg_avmm_readdata <= cfg_sram[cfg_sram_idx];
      endcase
    end
  end

  always_ff @(posedge csr_clk or negedge csr_rst_n) begin
    if (!csr_rst_n) begin
      m2b_avmm_readdata      <= 32'd0;
      m2b_avmm_readdatavalid <= 1'b0;
    end else begin
      m2b_avmm_readdatavalid <= m2b_avmm_read;

      if (m2b_avmm_write) begin
        m2b_sram[m2b_sram_idx] <= apply_be32(
          m2b_sram[m2b_sram_idx],
          m2b_avmm_writedata,
          m2b_avmm_byteenable
        );
      end

      case (m2b_avmm_address[13:2])
        12'h000: m2b_avmm_readdata <= M2B_MAGIC;
        12'h001: m2b_avmm_readdata <= TYPE2_VERSION;
        12'h002: m2b_avmm_readdata <= M2B_SRAM_BYTES;
        default: m2b_avmm_readdata <= m2b_sram[m2b_sram_idx];
      endcase
    end
  end

  always_ff @(posedge core_clk_250m or negedge core_250m_rst_n) begin
    if (!core_250m_rst_n) begin
      ssdinit_avmm_readdata      <= {NTC_DMA_DW{1'b0}};
      ssdinit_avmm_readdatavalid <= 1'b0;
    end else begin
      ssdinit_avmm_readdatavalid <= ssdinit_avmm_read;

      if (ssdinit_avmm_write) begin
        type2_wide_sram[type2_wide_idx] <= apply_be_ntc(
          type2_wide_sram[type2_wide_idx],
          ssdinit_avmm_writedata,
          ssdinit_avmm_byteenable
        );
      end

      ssdinit_avmm_readdata <= type2_wide_sram[type2_wide_idx];
    end
  end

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
  // Type3 memory window: p0 BAM BAR reaches this through interpreter_0.
  //--------------------------------------------------------------------------
  assign mcdat_waitrequest   = 1'b0;

  always_ff @(posedge core_clk_200m or negedge core_200m_rst_n) begin
    if (!core_200m_rst_n) begin
      mcdat_readdata      <= 512'd0;
      mcdat_readdatavalid <= 1'b0;
    end else begin
      mcdat_readdatavalid <= mcdat_read;

      if (mcdat_write) begin
        type3_mem[type3_mem_idx] <= apply_be512(
          type3_mem[type3_mem_idx],
          mcdat_writedata,
          mcdat_byteenable
        );
      end

      mcdat_readdata <= type3_mem[type3_mem_idx];
    end
  end

endmodule
