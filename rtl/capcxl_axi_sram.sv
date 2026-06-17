//------------------------------------------------------------------------------
// CapCXL AXI SRAM Target
//------------------------------------------------------------------------------
// Small on-chip AXI-MM memory target used by the Type 2 endpoint path. It is
// intentionally single-outstanding for write and read channels, which matches
// the current bring-up need: provide a deterministic SRAM backend after CEU
// verification without depending on DDR/EMIF calibration.
//------------------------------------------------------------------------------

`timescale 1ns/1ps

module capcxl_axi_sram #(
  parameter int AXI_ADDR_WIDTH  = 52,
  parameter int AXI_ID_WIDTH    = 8,
  parameter int AXI_LEN_WIDTH   = 10,
  parameter int AXI_DATA_WIDTH  = 512,
  parameter int AXI_STRB_WIDTH  = AXI_DATA_WIDTH / 8,
  parameter int SRAM_ADDR_BITS  = 12
)(
  input  logic                         clk,
  input  logic                         rst_n,

  input  logic                         awvalid,
  input  logic [AXI_ID_WIDTH-1:0]      awid,
  input  logic [AXI_ADDR_WIDTH-1:0]    awaddr,
  input  logic [AXI_LEN_WIDTH-1:0]     awlen,
  input  logic [3:0]                   awregion,
  input  logic                         awuser,
  input  logic [2:0]                   awsize,
  input  logic [1:0]                   awburst,
  input  logic [2:0]                   awprot,
  input  logic [3:0]                   awqos,
  input  logic [3:0]                   awcache,
  input  logic [1:0]                   awlock,
  output logic                         awready,

  input  logic                         wvalid,
  input  logic [AXI_DATA_WIDTH-1:0]    wdata,
  input  logic [AXI_STRB_WIDTH-1:0]    wstrb,
  input  logic                         wlast,
  input  logic                         wuser,
  output logic                         wready,

  output logic                         bvalid,
  output logic [AXI_ID_WIDTH-1:0]      bid,
  output logic                         buser,
  output logic [1:0]                   bresp,
  input  logic                         bready,

  input  logic                         arvalid,
  input  logic [AXI_ID_WIDTH-1:0]      arid,
  input  logic [AXI_ADDR_WIDTH-1:0]    araddr,
  input  logic [AXI_LEN_WIDTH-1:0]     arlen,
  input  logic [3:0]                   arregion,
  input  logic                         aruser,
  input  logic [2:0]                   arsize,
  input  logic [1:0]                   arburst,
  input  logic [2:0]                   arprot,
  input  logic [3:0]                   arqos,
  input  logic [3:0]                   arcache,
  input  logic [1:0]                   arlock,
  output logic                         arready,

  output logic                         rvalid,
  output logic                         rlast,
  output logic [AXI_ID_WIDTH-1:0]      rid,
  output logic [AXI_DATA_WIDTH-1:0]    rdata,
  output logic                         ruser,
  output logic [1:0]                   rresp,
  input  logic                         rready
);

  localparam int SRAM_DEPTH   = 1 << SRAM_ADDR_BITS;
  localparam int WORD_BYTES   = AXI_STRB_WIDTH;
  localparam int WORD_ADDR_LSB = $clog2(WORD_BYTES);

  (* ramstyle = "M20K" *) logic [AXI_DATA_WIDTH-1:0] sram [0:SRAM_DEPTH-1];

  logic                         mem_wr_en;
  logic [SRAM_ADDR_BITS-1:0]    mem_wr_idx;
  logic                         mem_rd_en;
  logic [SRAM_ADDR_BITS-1:0]    mem_rd_idx;
  logic [AXI_DATA_WIDTH-1:0]    rd_data_q;
  logic                         rd_issue_last;

  logic                         wr_active;
  logic [AXI_ID_WIDTH-1:0]      wr_id;
  logic [AXI_ADDR_WIDTH-1:0]    wr_addr;
  logic [AXI_LEN_WIDTH-1:0]     wr_beats_left;

  logic                         rd_active;
  logic [AXI_ID_WIDTH-1:0]      rd_id;
  logic [AXI_ADDR_WIDTH-1:0]    rd_addr;
  logic [AXI_LEN_WIDTH-1:0]     rd_beats_left;

  function automatic logic [SRAM_ADDR_BITS-1:0] sram_index(
    input logic [AXI_ADDR_WIDTH-1:0] addr
  );
    sram_index = addr[WORD_ADDR_LSB + SRAM_ADDR_BITS - 1:WORD_ADDR_LSB];
  endfunction

  function automatic logic [AXI_ADDR_WIDTH-1:0] next_word_addr(
    input logic [AXI_ADDR_WIDTH-1:0] addr
  );
    next_word_addr = addr + AXI_ADDR_WIDTH'(WORD_BYTES);
  endfunction

  assign awready = !wr_active && !bvalid;
  assign wready  = wr_active;
  assign arready = !rd_active && !rvalid && !mem_rd_en;

  assign buser = 1'b0;
  assign bresp = 2'b00;
  assign ruser = 1'b0;
  assign rresp = 2'b00;
  assign rdata = rd_data_q;
  assign mem_wr_en = wvalid && wready;
  assign mem_wr_idx = sram_index(wr_addr);

  always_ff @(posedge clk) begin
    if (mem_wr_en) begin
      for (int byte_idx = 0; byte_idx < AXI_STRB_WIDTH; byte_idx++) begin
        if (wstrb[byte_idx])
          sram[mem_wr_idx][byte_idx*8 +: 8] <= wdata[byte_idx*8 +: 8];
      end
    end

    if (mem_rd_en)
      rd_data_q <= sram[mem_rd_idx];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_active     <= 1'b0;
      wr_id         <= '0;
      wr_addr       <= '0;
      wr_beats_left <= '0;
      bvalid        <= 1'b0;
      bid           <= '0;
    end else begin
      if (bvalid && bready)
        bvalid <= 1'b0;

      if (awvalid && awready) begin
        wr_active     <= 1'b1;
        wr_id         <= awid;
        wr_addr       <= awaddr;
        wr_beats_left <= awlen;
      end

      if (mem_wr_en) begin
        if (wlast || (wr_beats_left == '0)) begin
          wr_active <= 1'b0;
          bvalid    <= 1'b1;
          bid       <= wr_id;
        end else begin
          wr_addr       <= next_word_addr(wr_addr);
          wr_beats_left <= wr_beats_left - 1'b1;
        end
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rd_active     <= 1'b0;
      rd_id         <= '0;
      rd_addr       <= '0;
      rd_beats_left <= '0;
      rvalid        <= 1'b0;
      rlast         <= 1'b0;
      rid           <= '0;
      mem_rd_en     <= 1'b0;
      mem_rd_idx    <= '0;
      rd_issue_last <= 1'b0;
    end else begin
      mem_rd_en <= 1'b0;

      if (mem_rd_en) begin
        rvalid <= 1'b1;
        rlast  <= rd_issue_last;
        rid    <= rd_id;
      end

      if (arvalid && arready) begin
        rd_active     <= 1'b1;
        rd_id         <= arid;
        rd_addr       <= next_word_addr(araddr);
        rd_beats_left <= arlen;
        mem_rd_en     <= 1'b1;
        mem_rd_idx    <= sram_index(araddr);
        rd_issue_last <= (arlen == '0);
      end else if (rvalid && rready) begin
        if (rlast) begin
          rd_active <= 1'b0;
          rvalid    <= 1'b0;
          rlast     <= 1'b0;
        end else begin
          rd_addr       <= next_word_addr(rd_addr);
          rd_beats_left <= rd_beats_left - 1'b1;
          rvalid        <= 1'b0;
          mem_rd_en     <= 1'b1;
          mem_rd_idx    <= sram_index(rd_addr);
          rd_issue_last <= (rd_beats_left == AXI_LEN_WIDTH'(1));
        end
      end
    end
  end

endmodule
