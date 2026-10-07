//------------------------------------------------------------------------------
// CapCXL SAT HDM AXI-MM Interceptor (Port 1 - Type 3 Memory Expander)
//------------------------------------------------------------------------------
// Sits between the CXL IP's ip2hdm_aximm1 port and mc_top DDR channel 1.
// Routes every host memory request through the SAT (Source Address Table)
// access control module to verify the requesting host has permission to
// access the target DCD region.
//
// Unlike the Port 0 CEU interceptor which checks capability tokens,
// this interceptor checks inter-host access permissions using the SAT.
// The trusted host_id input is sampled with each accepted AW/AR request.
//
// AXI-MM signal widths match the CXL IP:
//   Address: 52-bit, ID: 8-bit, Len: 10-bit, Data: 512-bit, Strb: 64-bit
//------------------------------------------------------------------------------

module capcxl_sat_interceptor
  import capcxl_pkg::*;
#(
  parameter int AXI_ADDR_WIDTH = 52,
  parameter int AXI_ID_WIDTH   = 8,
  parameter int AXI_LEN_WIDTH  = 10,
  parameter int AXI_DATA_WIDTH = 512,
  parameter int AXI_STRB_WIDTH = 64,
  // mc_top samples one cache line with AW and W together, not general AXI.
  parameter bit MC_SINGLE_BEAT = 1'b0
)(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL IP side (ip2hdm_aximm1) - master interface ---
  // Write address channel
  input  logic                          ip_awvalid,
  input  logic [AXI_ID_WIDTH-1:0]      ip_awid,
  input  logic [AXI_ADDR_WIDTH-1:0]    ip_awaddr,
  input  logic [AXI_LEN_WIDTH-1:0]     ip_awlen,
  input  logic [3:0]                    ip_awregion,
  input  logic                          ip_awuser,
  input  logic [2:0]                    ip_awsize,
  input  logic [1:0]                    ip_awburst,
  input  logic [2:0]                    ip_awprot,
  input  logic [3:0]                    ip_awqos,
  input  logic [3:0]                    ip_awcache,
  input  logic [1:0]                    ip_awlock,
  output logic                          ip_awready,

  // Write data channel (pass-through)
  input  logic                          ip_wvalid,
  input  logic [AXI_DATA_WIDTH-1:0]    ip_wdata,
  input  logic [AXI_STRB_WIDTH-1:0]    ip_wstrb,
  input  logic                          ip_wlast,
  input  logic                          ip_wuser,
  output logic                          ip_wready,

  // Write response channel
  output logic                          ip_bvalid,
  output logic [AXI_ID_WIDTH-1:0]      ip_bid,
  output logic                          ip_buser,
  output logic [1:0]                    ip_bresp,
  input  logic                          ip_bready,

  // Read address channel
  input  logic                          ip_arvalid,
  input  logic [AXI_ID_WIDTH-1:0]      ip_arid,
  input  logic [AXI_ADDR_WIDTH-1:0]    ip_araddr,
  input  logic [AXI_LEN_WIDTH-1:0]     ip_arlen,
  input  logic [3:0]                    ip_arregion,
  input  logic                          ip_aruser,
  input  logic [2:0]                    ip_arsize,
  input  logic [1:0]                    ip_arburst,
  input  logic [2:0]                    ip_arprot,
  input  logic [3:0]                    ip_arqos,
  input  logic [3:0]                    ip_arcache,
  input  logic [1:0]                    ip_arlock,
  output logic                          ip_arready,

  // Read response channel
  output logic                          ip_rvalid,
  output logic                          ip_rlast,
  output logic [AXI_ID_WIDTH-1:0]      ip_rid,
  output logic [AXI_DATA_WIDTH-1:0]    ip_rdata,
  output logic                          ip_ruser,
  output logic [1:0]                    ip_rresp,
  input  logic                          ip_rready,

  // --- DDR/mc_top side - slave interface ---
  output logic                          mc_awvalid,
  output logic [AXI_ID_WIDTH-1:0]      mc_awid,
  output logic [AXI_ADDR_WIDTH-1:0]    mc_awaddr,
  output logic [AXI_LEN_WIDTH-1:0]     mc_awlen,
  output logic [3:0]                    mc_awregion,
  output logic                          mc_awuser,
  output logic [2:0]                    mc_awsize,
  output logic [1:0]                    mc_awburst,
  output logic [2:0]                    mc_awprot,
  output logic [3:0]                    mc_awqos,
  output logic [3:0]                    mc_awcache,
  output logic [1:0]                    mc_awlock,
  input  logic                          mc_awready,

  output logic                          mc_wvalid,
  output logic [AXI_DATA_WIDTH-1:0]    mc_wdata,
  output logic [AXI_STRB_WIDTH-1:0]    mc_wstrb,
  output logic                          mc_wlast,
  output logic                          mc_wuser,
  input  logic                          mc_wready,

  input  logic                          mc_bvalid,
  input  logic [AXI_ID_WIDTH-1:0]      mc_bid,
  input  logic                          mc_buser,
  input  logic [1:0]                    mc_bresp,
  output logic                          mc_bready,

  output logic                          mc_arvalid,
  output logic [AXI_ID_WIDTH-1:0]      mc_arid,
  output logic [AXI_ADDR_WIDTH-1:0]    mc_araddr,
  output logic [AXI_LEN_WIDTH-1:0]     mc_arlen,
  output logic [3:0]                    mc_arregion,
  output logic                          mc_aruser,
  output logic [2:0]                    mc_arsize,
  output logic [1:0]                    mc_arburst,
  output logic [2:0]                    mc_arprot,
  output logic [3:0]                    mc_arqos,
  output logic [3:0]                    mc_arcache,
  output logic [1:0]                    mc_arlock,
  input  logic                          mc_arready,

  input  logic                          mc_rvalid,
  input  logic                          mc_rlast,
  input  logic [AXI_ID_WIDTH-1:0]      mc_rid,
  input  logic [AXI_DATA_WIDTH-1:0]    mc_rdata,
  input  logic                          mc_ruser,
  input  logic [1:0]                    mc_rresp,
  output logic                          mc_rready,

  // --- Host ID input (from CXL IP configuration) ---
  input  logic [15:0]                   host_id,

  // --- SAT MMIO configuration interface ---
  input  logic [15:0]                   sat_cfg_address,
  input  logic                          sat_cfg_read,
  input  logic                          sat_cfg_write,
  input  logic [63:0]                   sat_cfg_writedata,
  output logic [63:0]                   sat_cfg_readdata,
  output logic                          sat_cfg_readdatavalid,
  output logic                          sat_cfg_waitrequest,

  // --- Violation output ---
  output logic                          violation_irq
);

  //--------------------------------------------------------------------------
  // SAT check state machine
  //--------------------------------------------------------------------------
  typedef enum logic [2:0] {
    SAT_IDLE,
    SAT_CHECK_WAIT,
    SAT_FORWARD,
    SAT_TRANSFER,
    SAT_WAIT_RSP,
    SAT_FAULT_DRAIN,
    SAT_FAULT_RSP
  } sat_state_t;

  sat_state_t aw_state, ar_state;

  // Board mode has one shared slot. Rotate priority only on admission, so a
  // continuously pending direction is bypassed by at most one competing grant.
  logic mc_prefer_read;
  logic aw_retiring, ar_retiring, aw_available, ar_available;
  assign aw_retiring = ip_bvalid && ip_bready;
  assign ar_retiring = ip_rvalid && ip_rready && ip_rlast;
  // Only board mode reuses a slot on its final response handshake. The old
  // response and buffered identity remain intact until that sampling edge.
  assign aw_available = (aw_state == SAT_IDLE) || (MC_SINGLE_BEAT && aw_retiring);
  assign ar_available = (ar_state == SAT_IDLE) || (MC_SINGLE_BEAT && ar_retiring);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      mc_prefer_read <= 1'b0;
    else if (ip_awvalid && ip_awready)
      mc_prefer_read <= 1'b1;
    else if (ip_arvalid && ip_arready)
      mc_prefer_read <= 1'b0;
  end

  // Buffered write address channel
  logic [AXI_ID_WIDTH-1:0]   aw_id_buf;
  logic [AXI_ADDR_WIDTH-1:0] aw_addr_buf;
  logic [AXI_LEN_WIDTH-1:0]  aw_len_buf;
  logic [3:0]                 aw_region_buf;
  logic                       aw_user_buf;
  logic [2:0]                 aw_size_buf;
  logic [1:0]                 aw_burst_buf;
  logic [2:0]                 aw_prot_buf;
  logic [3:0]                 aw_qos_buf;
  logic [3:0]                 aw_cache_buf;
  logic [1:0]                 aw_lock_buf;
  logic [15:0]                aw_host_buf;
  logic [AXI_LEN_WIDTH-1:0]    aw_remaining;

  // Buffered read address channel
  logic [AXI_ID_WIDTH-1:0]   ar_id_buf;
  logic [AXI_ADDR_WIDTH-1:0] ar_addr_buf;
  logic [AXI_LEN_WIDTH-1:0]  ar_len_buf;
  logic [3:0]                 ar_region_buf;
  logic                       ar_user_buf;
  logic [2:0]                 ar_size_buf;
  logic [1:0]                 ar_burst_buf;
  logic [2:0]                 ar_prot_buf;
  logic [3:0]                 ar_qos_buf;
  logic [3:0]                 ar_cache_buf;
  logic [1:0]                 ar_lock_buf;
  logic [15:0]                ar_host_buf;
  logic [AXI_LEN_WIDTH-1:0]    ar_remaining;

  // One lookup in flight; its owner cannot change when another channel arrives.
  logic                       sat_arb_wr;
  logic                       sat_busy, sat_owner_wr;

  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base;
    logic [PHYS_ADDR_WIDTH:0]   limit;
  } footprint_t;
  footprint_t aw_footprint, ar_footprint;

  // Both local backends operate on aligned full-width cache lines. Reject
  // narrow/unaligned/FIXED-multibeat/WRAP transfers instead of authorizing a
  // smaller footprint than those backends actually touch. One SAT entry must
  // cover the entire burst, independently of WSTRB. Empty ranges fail closed.
  function automatic footprint_t burst_footprint(
    input logic [AXI_ADDR_WIDTH-1:0] addr,
    input logic [AXI_LEN_WIDTH-1:0] len,
    input logic [2:0] size,
    input logic [1:0] burst
  );
    logic [PHYS_ADDR_WIDTH:0] first, span, limit;
    logic legal;
    first = (PHYS_ADDR_WIDTH+1)'(addr);
    if (MC_SINGLE_BEAT && AXI_STRB_WIDTH > 0 && AXI_STRB_WIDTH <= 4096 &&
        (AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0 &&
        AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH) && AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH) begin
      // One aligned power-of-two cache line cannot cross a 4 KiB page or
      // overflow the address space. Keep the extended exclusive end: the last
      // cache line may end exactly at 2**AXI_ADDR_WIDTH. Reject other lengths
      // directly, without putting burst arithmetic in the board's input path.
      span = (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (len == 0) && (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || burst == 2'b00);
    end else begin
      span = ((PHYS_ADDR_WIDTH+1)'(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || (burst == 2'b00 && len == 0)) &&
              (!MC_SINGLE_BEAT || len == 0) &&
              (limit > first) &&
              (limit <= ((PHYS_ADDR_WIDTH+1)'(1) << AXI_ADDR_WIDTH)) &&
              ((first >> 12) == ((limit - 1'b1) >> 12));
    end
    burst_footprint.base = first[PHYS_ADDR_WIDTH-1:0];
    burst_footprint.limit = legal ? limit : '0;
  endfunction

  // Sample idle/retiring slots without putting incoming VALID or arbitration
  // on the payload register enables. Every accepted address and host ID is
  // captured; occupied slots hold all metadata through authorization/response.
  always_ff @(posedge clk) begin
    if (aw_available) begin
      aw_footprint <= burst_footprint(ip_awaddr, ip_awlen, ip_awsize, ip_awburst);
      aw_id_buf <= ip_awid;
      aw_addr_buf <= ip_awaddr;
      aw_len_buf <= ip_awlen;
      aw_region_buf <= ip_awregion;
      aw_user_buf <= ip_awuser;
      aw_size_buf <= ip_awsize;
      aw_burst_buf <= ip_awburst;
      aw_prot_buf <= ip_awprot;
      aw_qos_buf <= ip_awqos;
      aw_cache_buf <= ip_awcache;
      aw_lock_buf <= ip_awlock;
      aw_host_buf <= host_id;
    end
    if (ar_available) begin
      ar_footprint <= burst_footprint(ip_araddr, ip_arlen, ip_arsize, ip_arburst);
      ar_id_buf <= ip_arid;
      ar_addr_buf <= ip_araddr;
      ar_len_buf <= ip_arlen;
      ar_region_buf <= ip_arregion;
      ar_user_buf <= ip_aruser;
      ar_size_buf <= ip_arsize;
      ar_burst_buf <= ip_arburst;
      ar_prot_buf <= ip_arprot;
      ar_qos_buf <= ip_arqos;
      ar_cache_buf <= ip_arcache;
      ar_lock_buf <= ip_arlock;
      ar_host_buf <= host_id;
    end
  end

  //--------------------------------------------------------------------------
  // SAT access control module
  //--------------------------------------------------------------------------
  logic                          sat_req_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   sat_req_addr;
  logic [PHYS_ADDR_WIDTH:0]     sat_req_end;
  logic [15:0]                   sat_req_host_id;
  logic [2:0]                    sat_req_type;
  logic [63:0]                   sat_req_data;
  logic                          sat_req_ready;

  logic                          sat_out_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   sat_out_addr;
  logic [2:0]                    sat_out_type;
  logic [63:0]                   sat_out_data;
  logic                          sat_out_ready;

  logic                          sat_violation;
  logic [15:0]                   sat_violation_host_id;
  logic [PHYS_ADDR_WIDTH-1:0]   sat_violation_addr;

  capcxl_access_control #(.PIPELINE_COMPARE(MC_SINGLE_BEAT),
                          .PIPELINE_CFG_READ(MC_SINGLE_BEAT)) u_sat (
    .clk                (clk),
    .rst_n              (rst_n),

    .mem_req_valid      (sat_req_valid),
    .mem_req_addr       (sat_req_addr),
    .mem_req_end        (sat_req_end),
    .mem_req_host_id    (sat_req_host_id),
    .mem_req_type       (sat_req_type),
    .mem_req_data       (sat_req_data),
    .mem_req_ready      (sat_req_ready),

    .mem_out_valid      (sat_out_valid),
    .mem_out_addr       (sat_out_addr),
    .mem_out_type       (sat_out_type),
    .mem_out_data       (sat_out_data),
    .mem_out_ready      (sat_out_ready),

    .access_violation   (sat_violation),
    .violation_host_id  (sat_violation_host_id),
    .violation_addr     (sat_violation_addr),

    .cfg_address        (sat_cfg_address),
    .cfg_read           (sat_cfg_read),
    .cfg_write          (sat_cfg_write),
    .cfg_writedata      (sat_cfg_writedata),
    .cfg_readdata       (sat_cfg_readdata),
    .cfg_readdatavalid  (sat_cfg_readdatavalid),
    .cfg_waitrequest    (sat_cfg_waitrequest),

    .violation_irq      (violation_irq)
  );

  // SAT output always consumed
  assign sat_out_ready = 1'b1;

  //--------------------------------------------------------------------------
  // Write address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aw_state      <= SAT_IDLE;
      aw_remaining  <= '0;
    end else begin
      case (aw_state)
        SAT_IDLE: aw_state <= SAT_IDLE;

        SAT_CHECK_WAIT: begin
          // Wait for the fixed-latency SAT compare/reduction pipeline.
          if (sat_busy && sat_owner_wr) begin
            if (sat_out_valid) begin
              aw_state <= SAT_FORWARD;
            end else if (sat_violation) begin
              aw_state <= SAT_FAULT_DRAIN;
            end
          end
        end

        SAT_FORWARD: begin
          if (mc_awvalid && mc_awready)
            aw_state <= MC_SINGLE_BEAT ? SAT_WAIT_RSP : SAT_TRANSFER;
        end

        SAT_TRANSFER, SAT_FAULT_DRAIN: begin
          if (ip_wvalid && ip_wready) begin
            if (aw_remaining == 0)
              aw_state <= (aw_state == SAT_FAULT_DRAIN) ? SAT_FAULT_RSP : SAT_WAIT_RSP;
            else
              aw_remaining <= aw_remaining - 1'b1;
          end
        end

        SAT_WAIT_RSP: begin
          if (mc_bvalid && ip_bready)
            aw_state <= SAT_IDLE;
        end

        SAT_FAULT_RSP: begin
          if (ip_bready)
            aw_state <= SAT_IDLE;
        end

        default: aw_state <= SAT_IDLE;
      endcase

      // Capture after retirement so a new handshake owns the next cycle.
      if (ip_awvalid && ip_awready) begin
        aw_remaining  <= ip_awlen;
        aw_state      <= SAT_CHECK_WAIT;
      end
    end
  end

  logic mc_wbuffer_valid;
  logic [AXI_DATA_WIDTH-1:0] mc_wdata_q;
  logic [AXI_STRB_WIDTH-1:0] mc_wstrb_q;
  logic mc_wlast_q, mc_wuser_q;

  assign ip_awready  = rst_n && aw_available &&
                      (!MC_SINGLE_BEAT || (ar_available &&
                       (!ip_arvalid || !mc_prefer_read)));
  assign mc_awvalid  = (aw_state == SAT_FORWARD) &&
                      (!MC_SINGLE_BEAT || (ip_wvalid && mc_wbuffer_valid));
  assign mc_awid     = aw_id_buf;
  assign mc_awaddr   = aw_addr_buf;
  assign mc_awlen    = aw_len_buf;
  assign mc_awregion = aw_region_buf;
  assign mc_awuser   = aw_user_buf;
  assign mc_awsize   = aw_size_buf;
  assign mc_awburst  = aw_burst_buf;
  assign mc_awprot   = aw_prot_buf;
  assign mc_awqos    = aw_qos_buf;
  assign mc_awcache  = aw_cache_buf;
  assign mc_awlock   = aw_lock_buf;

  // Ordinary AXI: W follows the accepted AW. Board mc_top: present its one
  // cache line atomically with AW (its AWREADY and WREADY are tied together).
  // Denied writes are always drained locally before issuing their B response.
  wire capture_mc_write = MC_SINGLE_BEAT && ip_wvalid &&
    ((ip_awvalid && ip_awready) || (!mc_wbuffer_valid &&
     (aw_state == SAT_CHECK_WAIT || aw_state == SAT_FORWARD)));

  // AXI requires W payload to remain stable until WREADY. Capture it during
  // the policy lookup, then acknowledge W only with the atomic backend write.
  // If W arrives after lookup, wait for this register before forwarding.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) mc_wbuffer_valid <= 1'b0;
    else begin
      if (aw_retiring) mc_wbuffer_valid <= 1'b0;
      if (ip_awvalid && ip_awready) mc_wbuffer_valid <= MC_SINGLE_BEAT && ip_wvalid;
      else if (capture_mc_write) mc_wbuffer_valid <= 1'b1;
    end
  end
  always_ff @(posedge clk) begin
    if (capture_mc_write) begin
      mc_wdata_q <= ip_wdata;
      mc_wstrb_q <= ip_wstrb;
      mc_wlast_q <= ip_wlast;
      mc_wuser_q <= ip_wuser;
    end
  end

  assign mc_wvalid = ip_wvalid && (MC_SINGLE_BEAT ?
                    (aw_state == SAT_FORWARD && mc_wbuffer_valid) : aw_state == SAT_TRANSFER);
  assign mc_wdata  = MC_SINGLE_BEAT ? mc_wdata_q : ip_wdata;
  assign mc_wstrb  = MC_SINGLE_BEAT ? mc_wstrb_q : ip_wstrb;
  assign mc_wlast  = MC_SINGLE_BEAT ? mc_wlast_q : ip_wlast;
  assign mc_wuser  = MC_SINGLE_BEAT ? mc_wuser_q : ip_wuser;
  assign ip_wready = (aw_state == SAT_FAULT_DRAIN) ||
                    (MC_SINGLE_BEAT ? (mc_awready && mc_wready && aw_state == SAT_FORWARD && mc_wbuffer_valid) :
                     (mc_wready && aw_state == SAT_TRANSFER));

  // Write response mux
  assign ip_bvalid = (aw_state == SAT_FAULT_RSP) ||
                    (aw_state == SAT_WAIT_RSP && mc_bvalid);
  assign ip_bid    = (aw_state == SAT_FAULT_RSP) ? aw_id_buf  : mc_bid;
  assign ip_buser  = (aw_state == SAT_FAULT_RSP) ? 1'b0      : mc_buser;
  assign ip_bresp  = (aw_state == SAT_FAULT_RSP) ? 2'b10     : mc_bresp; // SLVERR
  assign mc_bready = (aw_state == SAT_WAIT_RSP) && ip_bready;

  //--------------------------------------------------------------------------
  // Read address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_state      <= SAT_IDLE;
      ar_remaining  <= '0;
    end else begin
      case (ar_state)
        SAT_IDLE: ar_state <= SAT_IDLE;

        SAT_CHECK_WAIT: begin
          if (sat_busy && !sat_owner_wr) begin
            if (sat_out_valid) begin
              ar_state <= SAT_FORWARD;
            end else if (sat_violation) begin
              ar_state <= SAT_FAULT_RSP;
            end
          end
        end

        SAT_FORWARD: begin
          if (mc_arready)
            ar_state <= SAT_TRANSFER;
        end

        SAT_TRANSFER: begin
          if (mc_rvalid && ip_rready && mc_rlast)
            ar_state <= SAT_IDLE;
        end

        SAT_FAULT_RSP: begin
          if (ip_rready) begin
            if (ar_remaining == 0)
              ar_state <= SAT_IDLE;
            else
              ar_remaining <= ar_remaining - 1'b1;
          end
        end

        default: ar_state <= SAT_IDLE;
      endcase

      // Capture after retirement so a new handshake owns the next cycle.
      if (ip_arvalid && ip_arready) begin
        ar_remaining  <= ip_arlen;
        ar_state      <= SAT_CHECK_WAIT;
      end
    end
  end

  assign ip_arready  = rst_n && ar_available &&
                      (!MC_SINGLE_BEAT || (aw_available &&
                       (!ip_awvalid || mc_prefer_read)));
  assign mc_arvalid  = (ar_state == SAT_FORWARD);
  assign mc_arid     = ar_id_buf;
  assign mc_araddr   = ar_addr_buf;
  assign mc_arlen    = ar_len_buf;
  assign mc_arregion = ar_region_buf;
  assign mc_aruser   = ar_user_buf;
  assign mc_arsize   = ar_size_buf;
  assign mc_arburst  = ar_burst_buf;
  assign mc_arprot   = ar_prot_buf;
  assign mc_arqos    = ar_qos_buf;
  assign mc_arcache  = ar_cache_buf;
  assign mc_arlock   = ar_lock_buf;

  // Read response mux
  assign ip_rvalid = (ar_state == SAT_FAULT_RSP) ||
                    (ar_state == SAT_TRANSFER && mc_rvalid);
  assign ip_rlast  = (ar_state == SAT_FAULT_RSP) ? (ar_remaining == 0) : mc_rlast;
  assign ip_rid    = (ar_state == SAT_FAULT_RSP) ? ar_id_buf  : mc_rid;
  assign ip_rdata  = (ar_state == SAT_FAULT_RSP) ? '0         : mc_rdata;
  assign ip_ruser  = (ar_state == SAT_FAULT_RSP) ? 1'b0      : mc_ruser;
  assign ip_rresp  = (ar_state == SAT_FAULT_RSP) ? 2'b10     : mc_rresp; // SLVERR
  assign mc_rready = (ar_state == SAT_TRANSFER) && ip_rready;

  //--------------------------------------------------------------------------
  // SAT request arbitration
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sat_busy <= 1'b0;
      sat_owner_wr <= 1'b0;
    end else begin
      if (sat_req_valid && sat_req_ready) begin
        sat_busy <= 1'b1;
        sat_owner_wr <= sat_arb_wr;
      end else if (sat_busy && (sat_out_valid || sat_violation)) begin
        sat_busy <= 1'b0;
      end
    end
  end
  assign sat_arb_wr = (aw_state == SAT_CHECK_WAIT);

  // VALID controls acceptance. Select payload independently of busy/read
  // state so those global control nets do not precede every SAT comparator.
  // The unused payload is ignored whenever VALID is low.
  always_comb begin
    sat_req_valid   = !sat_busy && (sat_arb_wr || ar_state == SAT_CHECK_WAIT);
    sat_req_addr    = sat_arb_wr ? aw_footprint.base : ar_footprint.base;
    sat_req_end     = sat_arb_wr ? aw_footprint.limit : ar_footprint.limit;
    sat_req_host_id = sat_arb_wr ? aw_host_buf : ar_host_buf;
    sat_req_type    = sat_arb_wr ? 3'b010 : 3'b001;
    sat_req_data    = '0;
  end

`ifdef FORMAL
  // Local control proof only. The proof harness may abstract SAT decisions;
  // these properties do not prove the SAT policy or external memory progress.
  logic f_initialized = 1'b0;
  logic f_read_bypassed, f_write_bypassed;
  logic f_read_allowed, f_write_allowed;
  always @(posedge clk) begin
    f_initialized <= 1'b1;
    if (!f_initialized) assume (!rst_n);
    if (!rst_n) begin
      f_read_bypassed <= 1'b0;
      f_write_bypassed <= 1'b0;
      f_read_allowed <= 1'b0;
      f_write_allowed <= 1'b0;
    end else begin
      if (ip_awvalid && ip_awready) f_write_allowed <= 1'b0;
      if (ip_arvalid && ip_arready) f_read_allowed <= 1'b0;
      if (sat_busy && sat_out_valid) begin
        if (sat_owner_wr) f_write_allowed <= 1'b1;
        else f_read_allowed <= 1'b1;
      end
      assert (!mc_awvalid || f_write_allowed);
      assert (!mc_arvalid || f_read_allowed);
      assert (!(aw_state == SAT_FORWARD || aw_state == SAT_TRANSFER || aw_state == SAT_WAIT_RSP) ||
              f_write_allowed);
      assert (!(ar_state == SAT_FORWARD || ar_state == SAT_TRANSFER) || f_read_allowed);
      if (MC_SINGLE_BEAT) begin
        assert (!f_read_bypassed || mc_prefer_read);
        assert (!f_write_bypassed || !mc_prefer_read);
        assert (!(ip_awvalid && ip_awready && ip_arvalid && ip_arready));
        assert (aw_state == SAT_IDLE || ar_state == SAT_IDLE);
        assert (!mc_awvalid || (ip_wvalid && mc_wvalid));
        assert (!ip_awready || aw_state == SAT_IDLE || aw_retiring);
        assert (!ip_arready || ar_state == SAT_IDLE || ar_retiring);
        assert (!ip_awready || ar_state == SAT_IDLE || ar_retiring);
        assert (!ip_arready || aw_state == SAT_IDLE || aw_retiring);
        if (aw_available && ar_available)
          assert (!(ip_awvalid || ip_arvalid) ||
                  (ip_awvalid && ip_awready) || (ip_arvalid && ip_arready));
        if (!ip_arvalid || ip_arready)
          f_read_bypassed <= 1'b0;
        else if (ip_awvalid && ip_awready) begin
          assert (!f_read_bypassed);
          f_read_bypassed <= 1'b1;
        end
        if (!ip_awvalid || ip_awready)
          f_write_bypassed <= 1'b0;
        else if (ip_arvalid && ip_arready) begin
          assert (!f_write_bypassed);
          f_write_bypassed <= 1'b1;
        end
      end
    end
  end
`endif

endmodule
