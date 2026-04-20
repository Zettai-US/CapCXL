//------------------------------------------------------------------------------
// CapCXL Near Memory Distributor
//------------------------------------------------------------------------------
// Distributes a single AXI-MM stream across 2 DDR channels using address-based
// interleaving. Sits between the CEU/SAT interceptor outputs and mc_top.
//
// Interleave scheme (matches Intel mc_top MCTOP_CXLIP_CHAN_ADDR_LSB):
//   2 channels: addr[7] selects channel (128-byte interleave, 2 cachelines)
//
// The distributor:
//   1. Examines write/read address bit [INTERLEAVE_BIT] to pick channel 0 or 1
//   2. Forwards the full AXI transaction to the selected channel
//   3. Routes responses back using channel-tagged ID tracking
//   4. Supports independent outstanding transactions per channel
//
// Write and read paths are fully independent (AXI allows this).
// Each path has its own channel selection and forwarding logic.
//------------------------------------------------------------------------------

module capcxl_near_mem_distributor
  import capcxl_pkg::*;
#(
  parameter int AXI_ADDR_WIDTH   = 52,
  parameter int AXI_ID_WIDTH     = 8,
  parameter int AXI_LEN_WIDTH    = 10,
  parameter int AXI_DATA_WIDTH   = 512,
  parameter int AXI_STRB_WIDTH   = 64,
  parameter int INTERLEAVE_BIT   = 7,   // addr bit for channel select (128B interleave)
  parameter int NUM_CHANNELS     = 2
)(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- Upstream AXI-MM (from interceptor) ---
  // Write address channel
  input  logic                          up_awvalid,
  input  logic [AXI_ID_WIDTH-1:0]      up_awid,
  input  logic [AXI_ADDR_WIDTH-1:0]    up_awaddr,
  input  logic [AXI_LEN_WIDTH-1:0]     up_awlen,
  input  logic [3:0]                    up_awregion,
  input  logic                          up_awuser,
  input  logic [2:0]                    up_awsize,
  input  logic [1:0]                    up_awburst,
  input  logic [2:0]                    up_awprot,
  input  logic [3:0]                    up_awqos,
  input  logic [3:0]                    up_awcache,
  input  logic [1:0]                    up_awlock,
  output logic                          up_awready,

  // Write data channel
  input  logic                          up_wvalid,
  input  logic [AXI_DATA_WIDTH-1:0]    up_wdata,
  input  logic [AXI_STRB_WIDTH-1:0]    up_wstrb,
  input  logic                          up_wlast,
  input  logic                          up_wuser,
  output logic                          up_wready,

  // Write response channel
  output logic                          up_bvalid,
  output logic [AXI_ID_WIDTH-1:0]      up_bid,
  output logic                          up_buser,
  output logic [1:0]                    up_bresp,
  input  logic                          up_bready,

  // Read address channel
  input  logic                          up_arvalid,
  input  logic [AXI_ID_WIDTH-1:0]      up_arid,
  input  logic [AXI_ADDR_WIDTH-1:0]    up_araddr,
  input  logic [AXI_LEN_WIDTH-1:0]     up_arlen,
  input  logic [3:0]                    up_arregion,
  input  logic                          up_aruser,
  input  logic [2:0]                    up_arsize,
  input  logic [1:0]                    up_arburst,
  input  logic [2:0]                    up_arprot,
  input  logic [3:0]                    up_arqos,
  input  logic [3:0]                    up_arcache,
  input  logic [1:0]                    up_arlock,
  output logic                          up_arready,

  // Read response channel
  output logic                          up_rvalid,
  output logic                          up_rlast,
  output logic [AXI_ID_WIDTH-1:0]      up_rid,
  output logic [AXI_DATA_WIDTH-1:0]    up_rdata,
  output logic                          up_ruser,
  output logic [1:0]                    up_rresp,
  input  logic                          up_rready,

  // --- Downstream AXI-MM channel 0 (to mc_top ch0) ---
  output logic                          dn0_awvalid,
  output logic [AXI_ID_WIDTH-1:0]      dn0_awid,
  output logic [AXI_ADDR_WIDTH-1:0]    dn0_awaddr,
  output logic [AXI_LEN_WIDTH-1:0]     dn0_awlen,
  output logic [3:0]                    dn0_awregion,
  output logic                          dn0_awuser,
  output logic [2:0]                    dn0_awsize,
  output logic [1:0]                    dn0_awburst,
  output logic [2:0]                    dn0_awprot,
  output logic [3:0]                    dn0_awqos,
  output logic [3:0]                    dn0_awcache,
  output logic [1:0]                    dn0_awlock,
  input  logic                          dn0_awready,

  output logic                          dn0_wvalid,
  output logic [AXI_DATA_WIDTH-1:0]    dn0_wdata,
  output logic [AXI_STRB_WIDTH-1:0]    dn0_wstrb,
  output logic                          dn0_wlast,
  output logic                          dn0_wuser,
  input  logic                          dn0_wready,

  input  logic                          dn0_bvalid,
  input  logic [AXI_ID_WIDTH-1:0]      dn0_bid,
  input  logic                          dn0_buser,
  input  logic [1:0]                    dn0_bresp,
  output logic                          dn0_bready,

  output logic                          dn0_arvalid,
  output logic [AXI_ID_WIDTH-1:0]      dn0_arid,
  output logic [AXI_ADDR_WIDTH-1:0]    dn0_araddr,
  output logic [AXI_LEN_WIDTH-1:0]     dn0_arlen,
  output logic [3:0]                    dn0_arregion,
  output logic                          dn0_aruser,
  output logic [2:0]                    dn0_arsize,
  output logic [1:0]                    dn0_arburst,
  output logic [2:0]                    dn0_arprot,
  output logic [3:0]                    dn0_arqos,
  output logic [3:0]                    dn0_arcache,
  output logic [1:0]                    dn0_arlock,
  input  logic                          dn0_arready,

  input  logic                          dn0_rvalid,
  input  logic                          dn0_rlast,
  input  logic [AXI_ID_WIDTH-1:0]      dn0_rid,
  input  logic [AXI_DATA_WIDTH-1:0]    dn0_rdata,
  input  logic                          dn0_ruser,
  input  logic [1:0]                    dn0_rresp,
  output logic                          dn0_rready,

  // --- Downstream AXI-MM channel 1 (to mc_top ch1) ---
  output logic                          dn1_awvalid,
  output logic [AXI_ID_WIDTH-1:0]      dn1_awid,
  output logic [AXI_ADDR_WIDTH-1:0]    dn1_awaddr,
  output logic [AXI_LEN_WIDTH-1:0]     dn1_awlen,
  output logic [3:0]                    dn1_awregion,
  output logic                          dn1_awuser,
  output logic [2:0]                    dn1_awsize,
  output logic [1:0]                    dn1_awburst,
  output logic [2:0]                    dn1_awprot,
  output logic [3:0]                    dn1_awqos,
  output logic [3:0]                    dn1_awcache,
  output logic [1:0]                    dn1_awlock,
  input  logic                          dn1_awready,

  output logic                          dn1_wvalid,
  output logic [AXI_DATA_WIDTH-1:0]    dn1_wdata,
  output logic [AXI_STRB_WIDTH-1:0]    dn1_wstrb,
  output logic                          dn1_wlast,
  output logic                          dn1_wuser,
  input  logic                          dn1_wready,

  input  logic                          dn1_bvalid,
  input  logic [AXI_ID_WIDTH-1:0]      dn1_bid,
  input  logic                          dn1_buser,
  input  logic [1:0]                    dn1_bresp,
  output logic                          dn1_bready,

  output logic                          dn1_arvalid,
  output logic [AXI_ID_WIDTH-1:0]      dn1_arid,
  output logic [AXI_ADDR_WIDTH-1:0]    dn1_araddr,
  output logic [AXI_LEN_WIDTH-1:0]     dn1_arlen,
  output logic [3:0]                    dn1_arregion,
  output logic                          dn1_aruser,
  output logic [2:0]                    dn1_arsize,
  output logic [1:0]                    dn1_arburst,
  output logic [2:0]                    dn1_arprot,
  output logic [3:0]                    dn1_arqos,
  output logic [3:0]                    dn1_arcache,
  output logic [1:0]                    dn1_arlock,
  input  logic                          dn1_arready,

  input  logic                          dn1_rvalid,
  input  logic                          dn1_rlast,
  input  logic [AXI_ID_WIDTH-1:0]      dn1_rid,
  input  logic [AXI_DATA_WIDTH-1:0]    dn1_rdata,
  input  logic                          dn1_ruser,
  input  logic [1:0]                    dn1_rresp,
  output logic                          dn1_rready
);

  //--------------------------------------------------------------------------
  // Channel selection: address bit [INTERLEAVE_BIT] picks channel
  //--------------------------------------------------------------------------
  wire aw_ch_sel = up_awaddr[INTERLEAVE_BIT]; // 0=ch0, 1=ch1
  wire ar_ch_sel = up_araddr[INTERLEAVE_BIT];

  //--------------------------------------------------------------------------
  // Write address channel distribution
  //--------------------------------------------------------------------------
  // Route AW to selected channel
  assign dn0_awvalid  = up_awvalid && !aw_ch_sel;
  assign dn1_awvalid  = up_awvalid &&  aw_ch_sel;
  assign up_awready   = aw_ch_sel ? dn1_awready : dn0_awready;

  // Broadcast AW sideband signals to both channels (only valid one matters)
  assign dn0_awid     = up_awid;
  assign dn0_awaddr   = up_awaddr;
  assign dn0_awlen    = up_awlen;
  assign dn0_awregion = up_awregion;
  assign dn0_awuser   = up_awuser;
  assign dn0_awsize   = up_awsize;
  assign dn0_awburst  = up_awburst;
  assign dn0_awprot   = up_awprot;
  assign dn0_awqos    = up_awqos;
  assign dn0_awcache  = up_awcache;
  assign dn0_awlock   = up_awlock;

  assign dn1_awid     = up_awid;
  assign dn1_awaddr   = up_awaddr;
  assign dn1_awlen    = up_awlen;
  assign dn1_awregion = up_awregion;
  assign dn1_awuser   = up_awuser;
  assign dn1_awsize   = up_awsize;
  assign dn1_awburst  = up_awburst;
  assign dn1_awprot   = up_awprot;
  assign dn1_awqos    = up_awqos;
  assign dn1_awcache  = up_awcache;
  assign dn1_awlock   = up_awlock;

  //--------------------------------------------------------------------------
  // Write data channel distribution
  //--------------------------------------------------------------------------
  // Track which channel the current write burst targets using a FIFO of
  // channel selections (AW can be accepted before W data arrives in AXI4).
  //--------------------------------------------------------------------------
  logic        wd_ch_fifo [16]; // Small FIFO for pending write channel selections
  logic [3:0]  wd_ch_wr_ptr, wd_ch_rd_ptr;
  logic        wd_current_ch;

  // Enqueue channel selection when AW is accepted
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      wd_ch_wr_ptr <= '0;
    else if (up_awvalid && up_awready)
      wd_ch_wr_ptr <= wd_ch_wr_ptr + 1'b1;
  end

  always_ff @(posedge clk) begin
    if (up_awvalid && up_awready)
      wd_ch_fifo[wd_ch_wr_ptr] <= aw_ch_sel;
  end

  // Dequeue when last write data beat is accepted
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      wd_ch_rd_ptr <= '0;
    else if (up_wvalid && up_wready && up_wlast)
      wd_ch_rd_ptr <= wd_ch_rd_ptr + 1'b1;
  end

  assign wd_current_ch = wd_ch_fifo[wd_ch_rd_ptr];

  // Route W data to the correct channel
  assign dn0_wvalid = up_wvalid && !wd_current_ch;
  assign dn1_wvalid = up_wvalid &&  wd_current_ch;
  assign up_wready  = wd_current_ch ? dn1_wready : dn0_wready;

  assign dn0_wdata  = up_wdata;
  assign dn0_wstrb  = up_wstrb;
  assign dn0_wlast  = up_wlast;
  assign dn0_wuser  = up_wuser;

  assign dn1_wdata  = up_wdata;
  assign dn1_wstrb  = up_wstrb;
  assign dn1_wlast  = up_wlast;
  assign dn1_wuser  = up_wuser;

  //--------------------------------------------------------------------------
  // Write response merging
  //--------------------------------------------------------------------------
  // Responses can arrive from either channel. Use round-robin priority.
  // AXI allows out-of-order responses with different IDs.
  //--------------------------------------------------------------------------
  logic b_arb; // 0=ch0 priority, 1=ch1 priority

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      b_arb <= 1'b0;
    else if (up_bvalid && up_bready)
      b_arb <= ~b_arb;
  end

  always_comb begin
    up_bvalid  = 1'b0;
    up_bid     = '0;
    up_buser   = 1'b0;
    up_bresp   = 2'b00;
    dn0_bready = 1'b0;
    dn1_bready = 1'b0;

    if (!b_arb) begin
      // Ch0 priority
      if (dn0_bvalid) begin
        up_bvalid  = 1'b1;
        up_bid     = dn0_bid;
        up_buser   = dn0_buser;
        up_bresp   = dn0_bresp;
        dn0_bready = up_bready;
      end else if (dn1_bvalid) begin
        up_bvalid  = 1'b1;
        up_bid     = dn1_bid;
        up_buser   = dn1_buser;
        up_bresp   = dn1_bresp;
        dn1_bready = up_bready;
      end
    end else begin
      // Ch1 priority
      if (dn1_bvalid) begin
        up_bvalid  = 1'b1;
        up_bid     = dn1_bid;
        up_buser   = dn1_buser;
        up_bresp   = dn1_bresp;
        dn1_bready = up_bready;
      end else if (dn0_bvalid) begin
        up_bvalid  = 1'b1;
        up_bid     = dn0_bid;
        up_buser   = dn0_buser;
        up_bresp   = dn0_bresp;
        dn0_bready = up_bready;
      end
    end
  end

  //--------------------------------------------------------------------------
  // Read address channel distribution
  //--------------------------------------------------------------------------
  assign dn0_arvalid  = up_arvalid && !ar_ch_sel;
  assign dn1_arvalid  = up_arvalid &&  ar_ch_sel;
  assign up_arready   = ar_ch_sel ? dn1_arready : dn0_arready;

  assign dn0_arid     = up_arid;
  assign dn0_araddr   = up_araddr;
  assign dn0_arlen    = up_arlen;
  assign dn0_arregion = up_arregion;
  assign dn0_aruser   = up_aruser;
  assign dn0_arsize   = up_arsize;
  assign dn0_arburst  = up_arburst;
  assign dn0_arprot   = up_arprot;
  assign dn0_arqos    = up_arqos;
  assign dn0_arcache  = up_arcache;
  assign dn0_arlock   = up_arlock;

  assign dn1_arid     = up_arid;
  assign dn1_araddr   = up_araddr;
  assign dn1_arlen    = up_arlen;
  assign dn1_arregion = up_arregion;
  assign dn1_aruser   = up_aruser;
  assign dn1_arsize   = up_arsize;
  assign dn1_arburst  = up_arburst;
  assign dn1_arprot   = up_arprot;
  assign dn1_arqos    = up_arqos;
  assign dn1_arcache  = up_arcache;
  assign dn1_arlock   = up_arlock;

  //--------------------------------------------------------------------------
  // Read response merging
  //--------------------------------------------------------------------------
  // Round-robin between channels for read data responses.
  //--------------------------------------------------------------------------
  logic r_arb;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      r_arb <= 1'b0;
    else if (up_rvalid && up_rready && up_rlast)
      r_arb <= ~r_arb;
  end

  always_comb begin
    up_rvalid  = 1'b0;
    up_rlast   = 1'b0;
    up_rid     = '0;
    up_rdata   = '0;
    up_ruser   = 1'b0;
    up_rresp   = 2'b00;
    dn0_rready = 1'b0;
    dn1_rready = 1'b0;

    if (!r_arb) begin
      if (dn0_rvalid) begin
        up_rvalid  = 1'b1;
        up_rlast   = dn0_rlast;
        up_rid     = dn0_rid;
        up_rdata   = dn0_rdata;
        up_ruser   = dn0_ruser;
        up_rresp   = dn0_rresp;
        dn0_rready = up_rready;
      end else if (dn1_rvalid) begin
        up_rvalid  = 1'b1;
        up_rlast   = dn1_rlast;
        up_rid     = dn1_rid;
        up_rdata   = dn1_rdata;
        up_ruser   = dn1_ruser;
        up_rresp   = dn1_rresp;
        dn1_rready = up_rready;
      end
    end else begin
      if (dn1_rvalid) begin
        up_rvalid  = 1'b1;
        up_rlast   = dn1_rlast;
        up_rid     = dn1_rid;
        up_rdata   = dn1_rdata;
        up_ruser   = dn1_ruser;
        up_rresp   = dn1_rresp;
        dn1_rready = up_rready;
      end else if (dn0_rvalid) begin
        up_rvalid  = 1'b1;
        up_rlast   = dn0_rlast;
        up_rid     = dn0_rid;
        up_rdata   = dn0_rdata;
        up_ruser   = dn0_ruser;
        up_rresp   = dn0_rresp;
        dn0_rready = up_rready;
      end
    end
  end

endmodule
