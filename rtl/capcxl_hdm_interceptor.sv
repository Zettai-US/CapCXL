//------------------------------------------------------------------------------
// CapCXL HDM AXI-MM Interceptor
//------------------------------------------------------------------------------
// Sits between the CXL IP's ip2hdm_aximm port and the mc_top DDR controller.
// Intercepts AXI-MM write/read address channels, extracts the physical address,
// routes it through the CEU for token verification, then forwards the
// (potentially modified) address to DDR or blocks the transaction on fault.
//
// For Port 0 (Type 2): CEU verifies LAM-based capability tokens
// For Port 1 (Type 3): SAT-based access control (host_id check)
//
// AXI-MM signal widths from CXL IP:
//   Address: 52-bit, ID: 8-bit, Len: 10-bit, Data: 512-bit, Strb: 64-bit
//------------------------------------------------------------------------------

module capcxl_hdm_interceptor
  import capcxl_pkg::*;
#(
  parameter int AXI_ADDR_WIDTH = 52,
  parameter int AXI_ID_WIDTH   = 8,
  parameter int AXI_LEN_WIDTH  = 10,
  parameter int AXI_DATA_WIDTH = 512,
  parameter int AXI_STRB_WIDTH = 64
)(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL IP side (ip2hdm_aximm) - master interface ---
  // Write address channel (from CXL IP)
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

  // Write response channel (pass-through from DDR side)
  output logic                          ip_bvalid,
  output logic [AXI_ID_WIDTH-1:0]      ip_bid,
  output logic                          ip_buser,
  output logic [1:0]                    ip_bresp,
  input  logic                          ip_bready,

  // Read address channel (from CXL IP)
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

  // Read response channel (pass-through from DDR side)
  output logic                          ip_rvalid,
  output logic                          ip_rlast,
  output logic [AXI_ID_WIDTH-1:0]      ip_rid,
  output logic [AXI_DATA_WIDTH-1:0]    ip_rdata,
  output logic                          ip_ruser,
  output logic [1:0]                    ip_rresp,
  input  logic                          ip_rready,

  // --- DDR/mc_top side - slave interface ---
  // Write address channel (to mc_top)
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

  // Write data channel (pass-through)
  output logic                          mc_wvalid,
  output logic [AXI_DATA_WIDTH-1:0]    mc_wdata,
  output logic [AXI_STRB_WIDTH-1:0]    mc_wstrb,
  output logic                          mc_wlast,
  output logic                          mc_wuser,
  input  logic                          mc_wready,

  // Write response channel (from mc_top)
  input  logic                          mc_bvalid,
  input  logic [AXI_ID_WIDTH-1:0]      mc_bid,
  input  logic                          mc_buser,
  input  logic [1:0]                    mc_bresp,
  output logic                          mc_bready,

  // Read address channel (to mc_top)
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

  // Read response channel (from mc_top)
  input  logic                          mc_rvalid,
  input  logic                          mc_rlast,
  input  logic [AXI_ID_WIDTH-1:0]      mc_rid,
  input  logic [AXI_DATA_WIDTH-1:0]    mc_rdata,
  input  logic                          mc_ruser,
  input  logic [1:0]                    mc_rresp,
  output logic                          mc_rready,

  // --- CEU interface ---
  output logic                          ceu_req_valid,
  output logic [PHYS_ADDR_WIDTH-1:0]   ceu_req_addr,
  output logic [PHYS_ADDR_WIDTH-1:0]   ceu_req_end_addr,
  output logic                          ceu_req_is_cxl,
  output logic [2:0]                    ceu_req_access_type,
  input  logic                          ceu_req_ready,
  input  logic                          ceu_rsp_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   ceu_rsp_addr,
  input  logic                          ceu_rsp_fault,
  input  ceu_status_t                   ceu_rsp_status,
  output logic                          ceu_rsp_ready,

  // --- Fault output ---
  output logic                          fault_irq
);

  //--------------------------------------------------------------------------
  // Address interception state machine
  //--------------------------------------------------------------------------
  typedef enum logic [2:0] {
    INT_IDLE,
    INT_CEU_WAIT,
    INT_ADDR_FORWARD,
    INT_DATA_FORWARD,
    INT_RESP_WAIT,
    INT_FAULT_DRAIN,
    INT_FAULT_RSP
  } int_state_t;

  int_state_t aw_state, ar_state;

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
  logic [AXI_LEN_WIDTH:0]     ar_fault_beats_left;

  // CEU-verified addresses
  logic [AXI_ADDR_WIDTH-1:0] aw_verified_addr;
  logic [AXI_ADDR_WIDTH-1:0] ar_verified_addr;
  logic                       aw_fault, ar_fault;

  // One CEU request may be outstanding.  Lock the selected channel from the
  // request handshake through the matching response so simultaneous AW/AR
  // traffic cannot change ownership or submit the same address twice.
  logic                       ceu_busy;
  logic                       ceu_owner_wr;
  logic                       ceu_select_wr;

  //--------------------------------------------------------------------------
  // Write address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aw_state        <= INT_IDLE;
      aw_id_buf       <= '0;
      aw_addr_buf     <= '0;
      aw_len_buf      <= '0;
      aw_region_buf   <= '0;
      aw_user_buf     <= '0;
      aw_size_buf     <= '0;
      aw_burst_buf    <= '0;
      aw_prot_buf     <= '0;
      aw_qos_buf      <= '0;
      aw_cache_buf    <= '0;
      aw_lock_buf     <= '0;
      aw_verified_addr <= '0;
      aw_fault        <= 1'b0;
    end else begin
      case (aw_state)
        INT_IDLE: begin
          aw_fault <= 1'b0;
          if (ip_awvalid) begin
            // Buffer the write address and send to CEU
            aw_id_buf     <= ip_awid;
            aw_addr_buf   <= ip_awaddr;
            aw_len_buf    <= ip_awlen;
            aw_region_buf <= ip_awregion;
            aw_user_buf   <= ip_awuser;
            aw_size_buf   <= ip_awsize;
            aw_burst_buf  <= ip_awburst;
            aw_prot_buf   <= ip_awprot;
            aw_qos_buf    <= ip_awqos;
            aw_cache_buf  <= ip_awcache;
            aw_lock_buf   <= ip_awlock;
            aw_state      <= INT_CEU_WAIT;
          end
        end

        INT_CEU_WAIT: begin
          if (ceu_rsp_valid && ceu_rsp_ready && ceu_owner_wr) begin
            aw_verified_addr <= ceu_rsp_addr[AXI_ADDR_WIDTH-1:0];
            aw_fault         <= ceu_rsp_fault;
            aw_state         <= ceu_rsp_fault ? INT_FAULT_DRAIN : INT_ADDR_FORWARD;
          end
        end

        INT_ADDR_FORWARD: begin
          if (mc_awready) begin
            if (ip_wvalid && mc_wready && ip_wlast)
              aw_state <= INT_RESP_WAIT;
            else
              aw_state <= INT_DATA_FORWARD;
          end
        end

        INT_DATA_FORWARD: begin
          if (ip_wvalid && mc_wready && ip_wlast)
            aw_state <= INT_RESP_WAIT;
        end

        INT_RESP_WAIT: begin
          if (mc_bvalid && ip_bready)
            aw_state <= INT_IDLE;
        end

        INT_FAULT_DRAIN: begin
          // AXI requires every W beat to be consumed before B.  Discard the
          // denied burst locally so neither the requester nor mc_top wedges.
          if (ip_wvalid && ip_wlast)
            aw_state <= INT_FAULT_RSP;
        end

        INT_FAULT_RSP: begin
          // Return error response to CXL IP
          if (ip_bready) begin
            aw_state <= INT_IDLE;
          end
        end

        default: aw_state <= INT_IDLE;
      endcase
    end
  end

  // Write address channel output mux
  assign ip_awready  = (aw_state == INT_IDLE);
  assign mc_awvalid  = (aw_state == INT_ADDR_FORWARD);
  assign mc_awid     = aw_id_buf;
  assign mc_awaddr   = aw_verified_addr;
  assign mc_awlen    = aw_len_buf;
  assign mc_awregion = aw_region_buf;
  assign mc_awuser   = aw_user_buf;
  assign mc_awsize   = aw_size_buf;
  assign mc_awburst  = aw_burst_buf;
  assign mc_awprot   = aw_prot_buf;
  assign mc_awqos    = aw_qos_buf;
  assign mc_awcache  = aw_cache_buf;
  assign mc_awlock   = aw_lock_buf;

  // Never release W before AW has passed CEU.  Forwarding data while the
  // address is still unverified can strand an orphan W burst in mc_top.
  assign mc_wvalid = ip_wvalid &&
                     (aw_state == INT_ADDR_FORWARD ||
                      aw_state == INT_DATA_FORWARD);
  assign mc_wdata  = ip_wdata;
  assign mc_wstrb  = ip_wstrb;
  assign mc_wlast  = ip_wlast;
  assign mc_wuser  = ip_wuser;
  assign ip_wready = (aw_state == INT_FAULT_DRAIN) ? 1'b1 :
                     (mc_wready &&
                      (aw_state == INT_ADDR_FORWARD ||
                       aw_state == INT_DATA_FORWARD));

  // Write response: normally from mc_top, but on fault generate error response
  assign ip_bvalid = (aw_state == INT_FAULT_RSP) ? 1'b1     : mc_bvalid;
  assign ip_bid    = (aw_state == INT_FAULT_RSP) ? aw_id_buf : mc_bid;
  assign ip_buser  = (aw_state == INT_FAULT_RSP) ? 1'b0     : mc_buser;
  assign ip_bresp  = (aw_state == INT_FAULT_RSP) ? 2'b10    : mc_bresp; // SLVERR
  assign mc_bready = (aw_state == INT_RESP_WAIT) ? ip_bready : 1'b0;

  //--------------------------------------------------------------------------
  // Read address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_state        <= INT_IDLE;
      ar_id_buf       <= '0;
      ar_addr_buf     <= '0;
      ar_len_buf      <= '0;
      ar_region_buf   <= '0;
      ar_user_buf     <= '0;
      ar_size_buf     <= '0;
      ar_burst_buf    <= '0;
      ar_prot_buf     <= '0;
      ar_qos_buf      <= '0;
      ar_cache_buf    <= '0;
      ar_lock_buf     <= '0;
      ar_verified_addr <= '0;
      ar_fault        <= 1'b0;
      ar_fault_beats_left <= '0;
    end else begin
      case (ar_state)
        INT_IDLE: begin
          ar_fault <= 1'b0;
          if (ip_arvalid) begin
            ar_id_buf     <= ip_arid;
            ar_addr_buf   <= ip_araddr;
            ar_len_buf    <= ip_arlen;
            ar_region_buf <= ip_arregion;
            ar_user_buf   <= ip_aruser;
            ar_size_buf   <= ip_arsize;
            ar_burst_buf  <= ip_arburst;
            ar_prot_buf   <= ip_arprot;
            ar_qos_buf    <= ip_arqos;
            ar_cache_buf  <= ip_arcache;
            ar_lock_buf   <= ip_arlock;
            ar_state      <= INT_CEU_WAIT;
          end
        end

        INT_CEU_WAIT: begin
          if (ceu_rsp_valid && ceu_rsp_ready && !ceu_owner_wr) begin
            ar_verified_addr <= ceu_rsp_addr[AXI_ADDR_WIDTH-1:0];
            ar_fault         <= ceu_rsp_fault;
            if (ceu_rsp_fault)
              ar_fault_beats_left <= {1'b0, ar_len_buf} + 1'b1;
            ar_state         <= ceu_rsp_fault ? INT_FAULT_RSP : INT_ADDR_FORWARD;
          end
        end

        INT_ADDR_FORWARD: begin
          if (mc_arready) begin
            ar_state <= INT_IDLE;
          end
        end

        INT_FAULT_RSP: begin
          // AXI errors still return ARLEN+1 beats.  Retire only after the
          // final synthetic SLVERR beat is accepted.
          if (ip_rready) begin
            if (ar_fault_beats_left == 1) begin
              ar_fault_beats_left <= '0;
              ar_state <= INT_IDLE;
            end else begin
              ar_fault_beats_left <= ar_fault_beats_left - 1'b1;
            end
          end
        end

        default: ar_state <= INT_IDLE;
      endcase
    end
  end

  // Read address channel output mux
  assign ip_arready  = (ar_state == INT_IDLE);
  assign mc_arvalid  = (ar_state == INT_ADDR_FORWARD);
  assign mc_arid     = ar_id_buf;
  assign mc_araddr   = ar_verified_addr;
  assign mc_arlen    = ar_len_buf;
  assign mc_arregion = ar_region_buf;
  assign mc_aruser   = ar_user_buf;
  assign mc_arsize   = ar_size_buf;
  assign mc_arburst  = ar_burst_buf;
  assign mc_arprot   = ar_prot_buf;
  assign mc_arqos    = ar_qos_buf;
  assign mc_arcache  = ar_cache_buf;
  assign mc_arlock   = ar_lock_buf;

  // Read response: normally from mc_top, but on fault generate error response
  assign ip_rvalid = (ar_state == INT_FAULT_RSP) ? 1'b1      : mc_rvalid;
  assign ip_rlast  = (ar_state == INT_FAULT_RSP) ?
                     (ar_fault_beats_left == 1) : mc_rlast;
  assign ip_rid    = (ar_state == INT_FAULT_RSP) ? ar_id_buf  : mc_rid;
  assign ip_rdata  = (ar_state == INT_FAULT_RSP) ? '0         : mc_rdata;
  assign ip_ruser  = (ar_state == INT_FAULT_RSP) ? 1'b0      : mc_ruser;
  assign ip_rresp  = (ar_state == INT_FAULT_RSP) ? 2'b10     : mc_rresp; // SLVERR
  assign mc_rready = (ar_state == INT_FAULT_RSP) ? 1'b0      : ip_rready;

  //--------------------------------------------------------------------------
  // CEU request arbitration
  //--------------------------------------------------------------------------
  // Writes win when both channels become eligible in the same cycle.  The
  // owner is captured only when CEU accepts the request and stays unchanged
  // until that response is consumed.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ceu_busy     <= 1'b0;
      ceu_owner_wr <= 1'b0;
    end else begin
      if (!ceu_busy && ceu_req_valid && ceu_req_ready) begin
        ceu_busy     <= 1'b1;
        ceu_owner_wr <= ceu_select_wr;
      end else if (ceu_busy && ceu_rsp_valid && ceu_rsp_ready) begin
        ceu_busy <= 1'b0;
      end
    end
  end

  // Drive CEU request
  function automatic logic [PHYS_ADDR_WIDTH-1:0] burst_end_addr(
    input logic [AXI_ADDR_WIDTH-1:0] addr,
    input logic [AXI_LEN_WIDTH-1:0] len,
    input logic [2:0] size
  );
    logic [PHYS_ADDR_WIDTH:0] bytes;
    logic [PHYS_ADDR_WIDTH:0] expanded_addr;
    logic [PHYS_ADDR_WIDTH:0] end_full;
    begin
      bytes = ({{(PHYS_ADDR_WIDTH+1-AXI_LEN_WIDTH){1'b0}}, len} +
               {{PHYS_ADDR_WIDTH{1'b0}}, 1'b1}) << size;
      expanded_addr = {{(PHYS_ADDR_WIDTH+1-AXI_ADDR_WIDTH){1'b0}}, addr};
      end_full = expanded_addr + bytes - 1'b1;
      burst_end_addr = end_full[PHYS_ADDR_WIDTH-1:0];
    end
  endfunction

  always_comb begin
    ceu_select_wr = (aw_state == INT_CEU_WAIT);
    ceu_req_valid = 1'b0;
    ceu_req_addr  = '0;
    ceu_req_end_addr = '0;
    ceu_req_is_cxl = 1'b1;
    ceu_req_access_type = 3'b000;
    ceu_rsp_ready = 1'b0;

    if (!ceu_busy && aw_state == INT_CEU_WAIT) begin
      ceu_req_valid       = 1'b1;
      ceu_req_addr        = {{(PHYS_ADDR_WIDTH-AXI_ADDR_WIDTH){1'b0}}, aw_addr_buf};
      ceu_req_end_addr    = burst_end_addr(aw_addr_buf, aw_len_buf, aw_size_buf);
      ceu_req_access_type = 3'b010; // Write
    end else if (!ceu_busy && ar_state == INT_CEU_WAIT) begin
      ceu_select_wr       = 1'b0;
      ceu_req_valid       = 1'b1;
      ceu_req_addr        = {{(PHYS_ADDR_WIDTH-AXI_ADDR_WIDTH){1'b0}}, ar_addr_buf};
      ceu_req_end_addr    = burst_end_addr(ar_addr_buf, ar_len_buf, ar_size_buf);
      ceu_req_access_type = 3'b001; // Read
    end

    ceu_rsp_ready = ceu_busy &&
                    ((ceu_owner_wr && aw_state == INT_CEU_WAIT) ||
                     (!ceu_owner_wr && ar_state == INT_CEU_WAIT));
  end

  // Fault interrupt
  assign fault_irq = (aw_fault && (aw_state == INT_FAULT_DRAIN ||
                                   aw_state == INT_FAULT_RSP)) ||
                     (ar_fault && ar_state == INT_FAULT_RSP);

endmodule
