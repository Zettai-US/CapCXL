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
  parameter bit MC_SINGLE_BEAT = 1'b0,
  parameter bit MEMORY_POLICY = 1'b0,
  // Opt-in native-board read window. Authorization remains serialized, but
  // approved reads need not wait for DDR completion before the next lookup.
  parameter int MC_READ_DEPTH = 1,
  parameter int SAT_LOOKUP_CACHE_ENTRIES = 0
)(
  input  logic                          clk,
  input  logic                          rst_n,

  // Trusted single-host policy; management must pause admission and drain
  // both slices before changing these fields or SAT entries.
  input logic memory_pause, memory_hdm_enable,
  input logic [63:0] memory_base, memory_size,
  input logic [255:0] memory_cap,
  output logic memory_idle,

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
  typedef enum logic [3:0] {
    SAT_IDLE,
    SAT_CHECK_WAIT,
    SAT_FORWARD,
    SAT_TRANSFER,
    SAT_WAIT_RSP,
    SAT_FAULT_DRAIN,
    SAT_FAULT_RSP,
    SAT_PREPARE,
    SAT_FOOTPRINT_WAIT
  } sat_state_t;

  sat_state_t aw_state, ar_state;
  localparam bit READ_PIPELINE = MC_SINGLE_BEAT && MC_READ_DEPTH > 1;
  localparam bit SPLIT_FOOTPRINT = MC_SINGLE_BEAT && AXI_STRB_WIDTH > 0 &&
    AXI_STRB_WIDTH <= 4096 && (AXI_STRB_WIDTH & (AXI_STRB_WIDTH-1)) == 0 &&
    AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH) && AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH;
  localparam int READ_COUNT_W = $clog2(MC_READ_DEPTH+1);
  logic [READ_COUNT_W-1:0] board_reads_pending;
  logic local_read_retiring;
  initial assert(MC_READ_DEPTH >= 1 && MC_READ_DEPTH <= 32 &&
                 ((MC_READ_DEPTH & (MC_READ_DEPTH-1)) == 0) &&
                 (MC_READ_DEPTH == 1 || MC_SINGLE_BEAT))
    else $fatal(1,"Read window requires a power-of-two board depth in 1..32");
  if (!READ_PIPELINE) begin : g_single_read_ownership
    assign board_reads_pending = '0;
    assign local_read_retiring = ip_rvalid && ip_rready;
  end

  // Board mode shares one authorization slot. Rotate priority on admission:
  // a waiting write stops new reads after at most one competing admission,
  // then waits until every older response has actually retired.
  logic mc_prefer_read;
  logic [AXI_ADDR_WIDTH-1:0] aw_dpa_buf, ar_dpa_buf;
  logic aw_retiring, ar_retiring, aw_available, ar_available;
  assign aw_retiring = ip_bvalid && ip_bready;
  assign ar_retiring = ip_rvalid && ip_rready && ip_rlast;
  // Only board mode reuses a slot on its final response handshake. The old
  // response and buffered identity remain intact until that sampling edge.
  assign aw_available = (aw_state == SAT_IDLE) || (MC_SINGLE_BEAT && aw_retiring);
  assign ar_available = (ar_state == SAT_IDLE) || (MC_SINGLE_BEAT && !READ_PIPELINE && ar_retiring);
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
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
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
  logic mc_wbuffer_valid;
  logic [AXI_DATA_WIDTH-1:0] mc_wdata_q;
  logic [AXI_STRB_WIDTH-1:0] mc_wstrb_q;
  logic mc_wlast_q, mc_wuser_q;

  // Buffered read address channel
  logic [AXI_ID_WIDTH-1:0]   ar_id_buf;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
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
  // Distribute pause through a local register. The idle acknowledgement is
  // withheld until that register has observed pause, including an admission
  // on the last edge before it closes. Policy writers must wait for idle.
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
  logic admission_pause_q;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) admission_pause_q <= 1'b1;
    else admission_pause_q <= memory_pause;
  end
  wire admission_pause = MC_SINGLE_BEAT ? admission_pause_q : memory_pause;
  assign memory_idle = aw_state == SAT_IDLE && ar_state == SAT_IDLE &&
                       !sat_busy && board_reads_pending == 0 &&
                       (!MEMORY_POLICY || !memory_pause || admission_pause);

  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base;
    logic [PHYS_ADDR_WIDTH:0]   limit;
  } footprint_t;
  // Keep the IP capture boundary: retiming these registers into the SAT/CEU
  // mux reconnects vendor VALID/state logic to the wide policy arithmetic.
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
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

  // The native IP's address is itself selected by request-state logic. Put
  // the full-line end calculation after raw capture, not on that long path.
  // PREPARE owns the captured request until the footprint is ready. The
  // generic AXI path retains its existing latency.
  if (SPLIT_FOOTPRINT) begin : g_board_split_footprint
    localparam int HALF = PHYS_ADDR_WIDTH/2;
    typedef struct packed {
      logic [PHYS_ADDR_WIDTH-1:0] base;
      logic [HALF:0] low_sum;
      logic [PHYS_ADDR_WIDTH-HALF:0] high_increment;
      logic legal;
    } split_t;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    split_t aw_split, ar_split;
    function automatic split_t split_line(
      input logic [AXI_ADDR_WIDTH-1:0] addr,
      input logic [AXI_LEN_WIDTH-1:0] len,
      input logic [2:0] size,
      input logic [1:0] burst
    );
      logic [PHYS_ADDR_WIDTH-1:0] first;
      first = PHYS_ADDR_WIDTH'(addr);
      split_line.base = first;
      split_line.low_sum = {1'b0,first[HALF-1:0]} + (HALF+1)'(AXI_STRB_WIDTH);
      split_line.high_increment = {1'b0,first[PHYS_ADDR_WIDTH-1:HALF]} + 1'b1;
      split_line.legal = len == 0 && size == 3'($clog2(AXI_STRB_WIDTH)) &&
        (first & PHYS_ADDR_WIDTH'(AXI_STRB_WIDTH-1)) == 0 &&
        (burst == 2'b01 || burst == 2'b00);
    endfunction
    function automatic footprint_t finish_line(input split_t part);
      finish_line.base = part.base;
      finish_line.limit = !part.legal ? '0 : {
        part.low_sum[HALF] ? part.high_increment : {1'b0,part.base[PHYS_ADDR_WIDTH-1:HALF]},
        part.low_sum[HALF-1:0]};
    endfunction
    always_ff @(posedge clk) begin
      aw_split <= split_line(aw_addr_buf, aw_len_buf, aw_size_buf, aw_burst_buf);
      ar_split <= split_line(ar_addr_buf, ar_len_buf, ar_size_buf, ar_burst_buf);
      aw_footprint <= finish_line(aw_split);
      ar_footprint <= finish_line(ar_split);
    end
  end else if (MC_SINGLE_BEAT) begin : g_board_footprint
    always_ff @(posedge clk) begin
      aw_footprint <= burst_footprint(aw_addr_buf, aw_len_buf, aw_size_buf, aw_burst_buf);
      ar_footprint <= burst_footprint(ar_addr_buf, ar_len_buf, ar_size_buf, ar_burst_buf);
    end
  end else begin : g_axi_footprint
    always_ff @(posedge clk) begin
      if (aw_available)
        aw_footprint <= burst_footprint(ip_awaddr, ip_awlen, ip_awsize, ip_awburst);
      if (ar_available)
        ar_footprint <= burst_footprint(ip_araddr, ip_arlen, ip_arsize, ip_arburst);
    end
  end

  // Translation runs behind the address capture while authorization is in
  // flight. Remove the full subtraction from the incoming-address stage.
  // The address and policy stay stable until retirement; forwarding occurs
  // only after the longer SAT/CEU decision pipeline has completed.
  always_ff @(posedge clk) begin
    aw_dpa_buf <= aw_addr_buf - AXI_ADDR_WIDTH'(memory_base);
    ar_dpa_buf <= ar_addr_buf - AXI_ADDR_WIDTH'(memory_base);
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

  logic raw_sat_out_valid, raw_sat_violation, raw_violation_irq;
  logic ceu_result_valid, ceu_fault, ceu_done, ceu_fault_q, hdm_fault_q;
  logic [64:0] hdm_limit;
  // A separate laboratory image can remove all policy lookups. The selector
  // lives in the existing pause/drain-protected bank; ordinary images ignore it.
`ifdef CAPCXL_DAX_ABLATION
  wire dax_bypass = MEMORY_POLICY && memory_cap[199];
`else
  wire dax_bypass = 1'b0;
`endif
  assign hdm_limit = {1'b0, memory_base} + {1'b0, memory_size};
  if (MEMORY_POLICY) begin : g_memory_ceu
    // Lab-only paired experiment, absent from production builds. Bit 198 is
    // writable only through the existing paused-and-drained policy bank.
    // SAT, HDM bounds, response ownership and DDR routing remain enforced.
`ifdef CAPCXL_CEU_ABLATION
    wire ceu_bypass = memory_cap[198] || dax_bypass;
`else
    wire ceu_bypass = dax_bypass;
`endif
    initial assert(MC_SINGLE_BEAT && AXI_STRB_WIDTH == 64) else $fatal(1,"Memory CEU requires the 64-byte board profile");
    logic policy_req_q;
    logic [PHYS_ADDR_WIDTH-1:0] policy_addr_q;
    logic [PHYS_ADDR_WIDTH:0] policy_end_q;
    logic [2:0] policy_type_q;
    logic hdm_req_q;
    logic hdm_base_hi_lt_q, hdm_base_hi_eq_q, hdm_base_lo_lt_q;
    logic hdm_end_hi_gt_q, hdm_end_hi_eq_q, hdm_end_lo_gt_q;
    logic hdm_invalid_q;
    logic bypass_result_q;
    // Separate read/write selection from full-width CEU/HDM comparisons.
    // SAT hits may finish before CEU/HDM. Retain that SAT result until the
    // other checks finish; all decisions belong to the one owned lookup.
    // Policy is immutable until drain.
    always_ff @(posedge clk) begin
      policy_addr_q <= sat_req_addr;
      policy_end_q <= sat_req_end;
      policy_type_q <= sat_req_type;
      // Split each 64/65-bit range comparison before its final decision.
      // These partials belong to the registered policy request; policy may
      // change only while all memory slots are drained.
      hdm_base_hi_lt_q <= policy_addr_q[63:32] < memory_base[63:32];
      hdm_base_hi_eq_q <= policy_addr_q[63:32] == memory_base[63:32];
      hdm_base_lo_lt_q <= policy_addr_q[31:0] < memory_base[31:0];
      hdm_end_hi_gt_q <= policy_end_q[64:32] > hdm_limit[64:32];
      hdm_end_hi_eq_q <= policy_end_q[64:32] == hdm_limit[64:32];
      hdm_end_lo_gt_q <= policy_end_q[31:0] > hdm_limit[31:0];
      hdm_invalid_q <= !memory_hdm_enable || memory_size == 0 ||
        memory_base[63:52] != 0 || hdm_limit > (65'd1 << 52) || policy_end_q == 0;
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin policy_req_q <= 1'b0; hdm_req_q <= 1'b0; bypass_result_q <= 0; end
      else begin
        policy_req_q <= sat_req_valid && sat_req_ready;
        hdm_req_q <= policy_req_q;
        // One-cycle completion after the registered HDM result. No request is
        // submitted to SAT, and no old SAT result may authorize this owner.
        bypass_result_q <= hdm_req_q && dax_bypass;
      end
    end
    // This checker consumes device-resident, privileged management metadata.
    // The physical link identifies one trusted host; AXI IDs are not identities.
    // This is context/range policy, not native pointer-capability provenance.
    capcxl_cheri_check #(.PIPELINE_BOUNDS(1'b1)) u_ceu (
      .clk, .rst_n, .req_valid(policy_req_q && !ceu_bypass), .req_ready(),
      .req_addr(policy_addr_q), .req_bytes(32'd64), .req_access(policy_type_q),
      .cap_base(memory_cap[63:0]), .cap_top(memory_cap[128:64]),
      .cap_epoch(memory_cap[160:129]), .current_epoch(memory_cap[192:161]),
      .cap_perms(memory_cap[195:193]), .cap_tag(memory_cap[196]),
      .cap_sealed(memory_cap[197]), .rsp_valid(ceu_result_valid), .rsp_ready(1'b1),
      .rsp_addr(), .rsp_fault(ceu_fault), .rsp_reason()
    );
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin ceu_done <= 0; ceu_fault_q <= 1; hdm_fault_q <= 1; end
      else begin
        if (sat_req_valid && sat_req_ready) begin
          ceu_done <= 0;
        end
        if (hdm_req_q) begin
          hdm_fault_q <= hdm_invalid_q || hdm_base_hi_lt_q ||
            (hdm_base_hi_eq_q && hdm_base_lo_lt_q) || hdm_end_hi_gt_q ||
            (hdm_end_hi_eq_q && hdm_end_lo_gt_q);
        end
        if (ceu_result_valid) begin ceu_done <= 1; ceu_fault_q <= ceu_fault; end
        if (ceu_bypass && hdm_req_q) begin ceu_done <= 1; ceu_fault_q <= 0; end
      end
    end
    assign sat_out_valid = dax_bypass ? (bypass_result_q && !hdm_fault_q) :
      (raw_sat_out_valid && ceu_done && !ceu_fault_q && !hdm_fault_q);
    assign sat_violation = dax_bypass ? (bypass_result_q && hdm_fault_q) :
      (raw_sat_violation || (raw_sat_out_valid && ceu_done && (ceu_fault_q || hdm_fault_q)));
    assign sat_out_ready = ceu_done;
    assign violation_irq = raw_violation_irq || sat_violation;
  end else begin : g_sat_only
    assign sat_out_valid = raw_sat_out_valid;
    assign sat_violation = raw_sat_violation;
    assign sat_out_ready = 1'b1;
    assign violation_irq = raw_violation_irq;
  end

  logic lookup_valid, lookup_ready;
  logic [PHYS_ADDR_WIDTH-1:0] lookup_addr;
  logic [PHYS_ADDR_WIDTH:0] lookup_end;
  logic [15:0] lookup_host;
  logic [2:0] lookup_type;
  logic [63:0] lookup_data;
  if (MC_SINGLE_BEAT) begin : g_board_lookup_input
    // One owned lookup is in flight. Capture read/write selection before
    // distributing the request to all SAT comparators. Busy includes this
    // stage, so policy management cannot commit until its response retires.
    logic valid_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *)
    logic [PHYS_ADDR_WIDTH-1:0] addr_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *)
    logic [PHYS_ADDR_WIDTH:0] end_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *)
    logic [15:0] host_q;
    logic [2:0] type_q;
    assign sat_req_ready = !valid_q;
    assign lookup_valid = valid_q;
    assign lookup_addr = addr_q;
    assign lookup_end = end_q;
    assign lookup_host = host_q;
    assign lookup_type = type_q;
    assign lookup_data = '0;
    always_ff @(posedge clk) begin
      if (!valid_q) begin
        addr_q <= sat_req_addr;
        end_q <= sat_req_end;
        host_q <= sat_req_host_id;
        type_q <= sat_req_type;
      end
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) valid_q <= 0;
      else if (sat_req_valid && sat_req_ready) valid_q <= 1;
      else if (lookup_ready) valid_q <= 0;
    end
  end else begin : g_direct_lookup_input
    assign lookup_valid = sat_req_valid;
    assign lookup_addr = sat_req_addr;
    assign lookup_end = sat_req_end;
    assign lookup_host = sat_req_host_id;
    assign lookup_type = sat_req_type;
    assign lookup_data = sat_req_data;
    assign sat_req_ready = lookup_ready;
  end

  capcxl_access_control #(.PIPELINE_COMPARE(MC_SINGLE_BEAT),
                          .PIPELINE_CFG_READ(MC_SINGLE_BEAT),
                          .LOOKUP_CACHE_ENTRIES(SAT_LOOKUP_CACHE_ENTRIES)) u_sat (
    .clk                (clk),
    .rst_n              (rst_n),

    .mem_req_valid      (lookup_valid && !dax_bypass),
    .mem_req_addr       (lookup_addr),
    .mem_req_end        (lookup_end),
    .mem_req_host_id    (lookup_host),
    .mem_req_type       (lookup_type),
    .mem_req_data       (lookup_data),
    .mem_req_ready      (lookup_ready),

    .mem_out_valid      (raw_sat_out_valid),
    .mem_out_addr       (sat_out_addr),
    .mem_out_type       (sat_out_type),
    .mem_out_data       (sat_out_data),
    .mem_out_ready      (sat_out_ready),

    .access_violation   (raw_sat_violation),
    .violation_host_id  (sat_violation_host_id),
    .violation_addr     (sat_violation_addr),

    .cfg_address        (sat_cfg_address),
    .cfg_read           (sat_cfg_read),
    .cfg_write          (sat_cfg_write),
    .cfg_writedata      (sat_cfg_writedata),
    .cfg_readdata       (sat_cfg_readdata),
    .cfg_readdatavalid  (sat_cfg_readdatavalid),
    .cfg_waitrequest    (sat_cfg_waitrequest),

    .violation_irq      (raw_violation_irq)
  );

  //--------------------------------------------------------------------------
  // Write address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aw_state      <= SAT_IDLE;
      aw_remaining  <= '0;
    end else begin
      case (aw_state)
        SAT_IDLE: begin
          if (ip_awvalid && ip_awready)
            aw_state <= MC_SINGLE_BEAT ? SAT_PREPARE : SAT_CHECK_WAIT;
        end

        SAT_PREPARE: aw_state <= SPLIT_FOOTPRINT ? SAT_FOOTPRINT_WAIT : SAT_CHECK_WAIT;
        SAT_FOOTPRINT_WAIT: aw_state <= SAT_CHECK_WAIT;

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
          if ((MC_SINGLE_BEAT && aw_state == SAT_FAULT_DRAIN && mc_wbuffer_valid) ||
              (ip_wvalid && ip_wready)) begin
            if (aw_remaining == 0)
              aw_state <= (aw_state == SAT_FAULT_DRAIN) ? SAT_FAULT_RSP : SAT_WAIT_RSP;
            else
              aw_remaining <= aw_remaining - 1'b1;
          end
        end

        SAT_WAIT_RSP, SAT_FAULT_RSP: begin
          if (aw_retiring) begin
            if (MC_SINGLE_BEAT && ip_awvalid && ip_awready)
              aw_state <= SAT_PREPARE;
            else
              aw_state <= SAT_IDLE;
          end
        end

        default: aw_state <= SAT_IDLE;
      endcase

      // A new handshake owns the next payload after retirement. Keep state
      // admission in IDLE/response states: a global state override would put
      // the other channel's retirement/arbitration cone on CHECK_WAIT's D pin.
      if (ip_awvalid && ip_awready) begin
        aw_remaining  <= ip_awlen;
      end
    end
  end

  assign ip_awready  = rst_n && (!MEMORY_POLICY || !admission_pause) && aw_available &&
                      (!READ_PIPELINE || board_reads_pending == 0) &&
                      (!MC_SINGLE_BEAT || (ar_available &&
                       (!ip_arvalid || !mc_prefer_read)));
  assign mc_awvalid  = (aw_state == SAT_FORWARD) &&
                      (!MC_SINGLE_BEAT || mc_wbuffer_valid);
  assign mc_awid     = aw_id_buf;
  assign mc_awaddr   = MEMORY_POLICY ? aw_dpa_buf : aw_addr_buf;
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
  wire capture_mc_write = MC_SINGLE_BEAT && ip_wvalid && ip_wready &&
                          aw_state != SAT_FAULT_DRAIN;

  // Acknowledge the first W beat into the local buffer. Backend AW/W are
  // issued atomically from that buffer, independently of upstream WVALID.
  // This cuts object-directory READY from the hard IP's request FIFO path.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) mc_wbuffer_valid <= 1'b0;
    else begin
      if (aw_retiring) mc_wbuffer_valid <= 1'b0;
      if (aw_state == SAT_FAULT_DRAIN) mc_wbuffer_valid <= 1'b0;
      if (ip_awvalid && ip_awready) mc_wbuffer_valid <= capture_mc_write;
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

  assign mc_wvalid = MC_SINGLE_BEAT ?
                    (aw_state == SAT_FORWARD && mc_wbuffer_valid) :
                    (ip_wvalid && aw_state == SAT_TRANSFER);
  assign mc_wdata  = MC_SINGLE_BEAT ? mc_wdata_q : ip_wdata;
  assign mc_wstrb  = MC_SINGLE_BEAT ? mc_wstrb_q : ip_wstrb;
  assign mc_wlast  = MC_SINGLE_BEAT ? mc_wlast_q : ip_wlast;
  assign mc_wuser  = MC_SINGLE_BEAT ? mc_wuser_q : ip_wuser;
  assign ip_wready = rst_n && (MC_SINGLE_BEAT ?
                    ((aw_state == SAT_FAULT_DRAIN && !mc_wbuffer_valid) ||
                     (!mc_wbuffer_valid && (aw_state == SAT_PREPARE || aw_state == SAT_FOOTPRINT_WAIT ||
                      aw_state == SAT_CHECK_WAIT || aw_state == SAT_FORWARD)) ||
                     (ip_awvalid && ip_awready)) :
                    (aw_state == SAT_FAULT_DRAIN ||
                     (mc_wready && aw_state == SAT_TRANSFER)));

  // Ordinary AXI keeps its streaming response path. The single-outstanding
  // board path below registers both response directions at the IP boundary.
  if (!MC_SINGLE_BEAT) begin : g_axi_b_response
  assign ip_bvalid = (aw_state == SAT_FAULT_RSP) ||
                    (aw_state == SAT_WAIT_RSP && mc_bvalid);
  assign ip_bid    = (aw_state == SAT_FAULT_RSP) ? aw_id_buf  : mc_bid;
  assign ip_buser  = (aw_state == SAT_FAULT_RSP) ? 1'b0      : mc_buser;
  assign ip_bresp  = (aw_state == SAT_FAULT_RSP) ? 2'b10     : mc_bresp; // SLVERR
  assign mc_bready = (aw_state == SAT_WAIT_RSP) && ip_bready;
  end

  //--------------------------------------------------------------------------
  // Read address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_state      <= SAT_IDLE;
      ar_remaining  <= '0;
    end else begin
      case (ar_state)
        SAT_IDLE: begin
          if (ip_arvalid && ip_arready)
            ar_state <= MC_SINGLE_BEAT ? SAT_PREPARE : SAT_CHECK_WAIT;
        end

        SAT_PREPARE: ar_state <= SPLIT_FOOTPRINT ? SAT_FOOTPRINT_WAIT : SAT_CHECK_WAIT;
        SAT_FOOTPRINT_WAIT: ar_state <= SAT_CHECK_WAIT;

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
            ar_state <= READ_PIPELINE ? SAT_IDLE : SAT_TRANSFER;
        end

        SAT_TRANSFER: begin
          if (ar_retiring) begin
            if (MC_SINGLE_BEAT && !READ_PIPELINE && ip_arvalid && ip_arready)
              ar_state <= SAT_PREPARE;
            else
              ar_state <= SAT_IDLE;
          end
        end

        SAT_FAULT_RSP: begin
          if (local_read_retiring) begin
            if (ar_remaining == 0) begin
              if (MC_SINGLE_BEAT && !READ_PIPELINE && ip_arvalid && ip_arready)
                ar_state <= SAT_PREPARE;
              else
                ar_state <= SAT_IDLE;
            end else
              ar_remaining <= ar_remaining - 1'b1;
          end
        end

        default: ar_state <= SAT_IDLE;
      endcase

      // Payload capture retains response-edge reuse without an admission
      // override on every state bit (see the write-state admission above).
      if (ip_arvalid && ip_arready) begin
        ar_remaining  <= ip_arlen;
      end
    end
  end

  assign ip_arready  = rst_n && (!MEMORY_POLICY || !admission_pause) && ar_available &&
                      (!READ_PIPELINE || board_reads_pending < READ_COUNT_W'(MC_READ_DEPTH)) &&
                      (!MC_SINGLE_BEAT || (aw_available &&
                       (!ip_awvalid || mc_prefer_read)));
  assign mc_arvalid  = (ar_state == SAT_FORWARD);
  assign mc_arid     = ar_id_buf;
  assign mc_araddr   = MEMORY_POLICY ? ar_dpa_buf : ar_addr_buf;
  assign mc_arlen    = ar_len_buf;
  assign mc_arregion = ar_region_buf;
  assign mc_aruser   = ar_user_buf;
  assign mc_arsize   = ar_size_buf;
  assign mc_arburst  = ar_burst_buf;
  assign mc_arprot   = ar_prot_buf;
  assign mc_arqos    = ar_qos_buf;
  assign mc_arcache  = ar_cache_buf;
  assign mc_arlock   = ar_lock_buf;

  if (!MC_SINGLE_BEAT) begin : g_axi_r_response
  assign ip_rvalid = (ar_state == SAT_FAULT_RSP) ||
                    (ar_state == SAT_TRANSFER && mc_rvalid);
  assign ip_rlast  = (ar_state == SAT_FAULT_RSP) ? (ar_remaining == 0) : mc_rlast;
  assign ip_rid    = (ar_state == SAT_FAULT_RSP) ? ar_id_buf  : mc_rid;
  assign ip_rdata  = (ar_state == SAT_FAULT_RSP) ? '0         : mc_rdata;
  assign ip_ruser  = (ar_state == SAT_FAULT_RSP) ? 1'b0      : mc_ruser;
  assign ip_rresp  = (ar_state == SAT_FAULT_RSP) ? 2'b10     : mc_rresp; // SLVERR
  assign mc_rready = (ar_state == SAT_TRANSFER) && ip_rready;
  end

  if (MC_SINGLE_BEAT && !READ_PIPELINE) begin : g_board_response
    // One backend cache line owns the shared board slot. Arm a registered
    // credit on backend admission and consume it once, independently of the
    // IP receiver's READY. This breaks READY feedback into mc_top. Keep slot
    // ownership until the buffered IP response actually retires, including
    // stalled errors, reset cancellation, and same-edge next admission.
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic b_credit_q, r_credit_q, b_valid_q, r_valid_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic [AXI_ID_WIDTH-1:0] b_id_q, r_id_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic [AXI_DATA_WIDTH-1:0] r_data_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic b_user_q, r_user_q, r_last_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic [1:0] b_resp_q, r_resp_q;
    wire b_take = mc_bvalid && b_credit_q;
    wire r_take = mc_rvalid && r_credit_q;
    wire b_error = aw_state == SAT_FAULT_RSP && !b_valid_q;
    wire r_error = ar_state == SAT_FAULT_RSP && !r_valid_q;

    assign mc_bready = b_credit_q;
    assign mc_rready = r_credit_q;
    assign ip_bvalid = b_valid_q;
    assign ip_bid = b_id_q;
    assign ip_buser = b_user_q;
    assign ip_bresp = b_resp_q;
    assign ip_rvalid = r_valid_q;
    assign ip_rdata = r_data_q;
    assign ip_rid = r_id_q;
    assign ip_ruser = r_user_q;
    assign ip_rresp = r_resp_q;
    assign ip_rlast = r_last_q;

    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        b_credit_q <= 1'b0;
        r_credit_q <= 1'b0;
        b_valid_q <= 1'b0;
        r_valid_q <= 1'b0;
      end else begin
        if (mc_awvalid && mc_awready) b_credit_q <= 1'b1;
        else if (b_take) b_credit_q <= 1'b0;
        if (mc_arvalid && mc_arready) r_credit_q <= 1'b1;
        else if (r_take) r_credit_q <= 1'b0;
        if (b_take || b_error) b_valid_q <= 1'b1;
        else if (aw_retiring) b_valid_q <= 1'b0;
        if (r_take || r_error) r_valid_q <= 1'b1;
        else if (ip_rvalid && ip_rready) r_valid_q <= 1'b0;
      end
    end
    // Data needs no reset. Empty buffers may sample freely, but a presented
    // response holds every field under backpressure. Error data is zeroed
    // here, before the register, rather than on the 512-bit vendor input bus.
    always_ff @(posedge clk) begin
      if (!b_valid_q) begin
        b_id_q <= b_error ? aw_id_buf : mc_bid;
        b_user_q <= b_error ? 1'b0 : mc_buser;
        b_resp_q <= b_error ? 2'b10 : mc_bresp;
      end
      if (!r_valid_q) begin
        r_id_q <= r_error ? ar_id_buf : mc_rid;
        r_data_q <= r_error ? '0 : mc_rdata;
        r_user_q <= r_error ? 1'b0 : mc_ruser;
        r_resp_q <= r_error ? 2'b10 : mc_rresp;
        r_last_q <= r_error ? ar_remaining == 0 : mc_rlast;
      end
    end
  end

  if (READ_PIPELINE) begin : g_board_read_pipeline
    localparam int PTR_W = $clog2(MC_READ_DEPTH);
    logic [PTR_W-1:0] issue_ptr, receive_ptr;
    logic [AXI_ID_WIDTH-1:0] issued_id [MC_READ_DEPTH];
    logic [READ_COUNT_W-1:0] receive_credits;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic r_valid_q, r_fault_q, b_valid_q, b_credit_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic [AXI_DATA_WIDTH-1:0] r_data_q;
    logic [AXI_ID_WIDTH-1:0] r_id_q, b_id_q;
    logic [1:0] r_resp_q, b_resp_q;
    logic r_user_q, r_last_q, b_user_q;
    wire issue = mc_arvalid && mc_arready;
    wire take = mc_rvalid && mc_rready;
    wire retire = ip_rvalid && ip_rready && !r_fault_q;
    wire fault = ar_state == SAT_FAULT_RSP && board_reads_pending == 0 && !r_valid_q;
    wire b_take = mc_bvalid && b_credit_q;
    wire b_error = aw_state == SAT_FAULT_RSP && !b_valid_q;
    // One registered response slot is sufficient for the slower authorization
    // pipeline. Never feed IP RREADY through to the vendor response channel.
    assign mc_rready = rst_n && receive_credits != 0 && !r_valid_q;
    assign ip_rvalid = r_valid_q;
    assign ip_rdata = r_data_q;
    assign ip_rid = r_id_q;
    assign ip_rresp = r_resp_q;
    assign ip_ruser = r_user_q;
    assign ip_rlast = r_last_q;
    assign local_read_retiring = ip_rvalid && ip_rready && r_fault_q;
    assign mc_bready = b_credit_q;
    assign ip_bvalid = b_valid_q;
    assign ip_bid = b_id_q;
    assign ip_buser = b_user_q;
    assign ip_bresp = b_resp_q;
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        issue_ptr <= '0;
        receive_ptr <= '0;
        receive_credits <= '0;
        board_reads_pending <= '0;
        r_valid_q <= 0;
        r_fault_q <= 0;
        b_valid_q <= 0;
        b_credit_q <= 0;
      end else begin
        case ({issue,take})
          2'b10: receive_credits <= receive_credits + 1'b1;
          2'b01: receive_credits <= receive_credits - 1'b1;
          default: ;
        endcase
        case ({issue,retire})
          2'b10: board_reads_pending <= board_reads_pending + 1'b1;
          2'b01: board_reads_pending <= board_reads_pending - 1'b1;
          default: ;
        endcase
        if (issue) issue_ptr <= issue_ptr + 1'b1;
        if (take) receive_ptr <= receive_ptr + 1'b1;
        if (take || fault) begin
          r_valid_q <= 1;
          r_fault_q <= fault;
        end else if (ip_rvalid && ip_rready) r_valid_q <= 0;
        if (mc_awvalid && mc_awready) b_credit_q <= 1;
        else if (b_take) b_credit_q <= 0;
        if (b_take || b_error) b_valid_q <= 1;
        else if (aw_retiring) b_valid_q <= 0;
      end
    end
    // mc_top's read-ID FIFO preserves request order. Keep our own owner IDs:
    // even a corrupt backend ID produces an error for the admitted owner,
    // never another request's successful response. Denials wait behind all
    // older reads, and writes wait for full read retirement (including stalls).
    always_ff @(posedge clk) begin
      if (issue) issued_id[issue_ptr] <= ar_id_buf;
      if (!r_valid_q) begin
        r_id_q <= fault ? ar_id_buf : issued_id[receive_ptr];
        r_data_q <= (fault || mc_rid != issued_id[receive_ptr] || !mc_rlast) ? '0 : mc_rdata;
        r_resp_q <= (fault || mc_rid != issued_id[receive_ptr] || !mc_rlast) ? 2'b10 : mc_rresp;
        r_user_q <= fault ? 1'b0 : mc_ruser;
        r_last_q <= fault ? ar_remaining == 0 : 1'b1;
      end
      if (!b_valid_q) begin
        b_id_q <= b_error ? aw_id_buf : mc_bid;
        b_user_q <= b_error ? 1'b0 : mc_buser;
        b_resp_q <= b_error ? 2'b10 : mc_bresp;
      end
    end
`ifndef SYNTHESIS
    always @(posedge clk) if (rst_n) begin
      assert(board_reads_pending <= READ_COUNT_W'(MC_READ_DEPTH));
      assert(receive_credits <= board_reads_pending);
      assert(!take || receive_credits != 0);
      assert(!retire || board_reads_pending != 0);
      assert(!mc_awvalid || board_reads_pending == 0);
      assert(!memory_idle || (receive_credits == 0 && !r_valid_q));
    end
`endif
  end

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
        assert (!mc_awvalid || (mc_wbuffer_valid && mc_wvalid));
        assert (!ip_awready || aw_state == SAT_IDLE || aw_retiring);
        assert (!ip_arready || ar_state == SAT_IDLE || ar_retiring);
        assert (!ip_awready || ar_state == SAT_IDLE || ar_retiring);
        assert (!ip_arready || aw_state == SAT_IDLE || aw_retiring);
        if (aw_available && ar_available && (!READ_PIPELINE || board_reads_pending == 0))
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
