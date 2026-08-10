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
// The host_id is extracted from AXI AW/AR user bits (requester ID).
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
  parameter int AXI_STRB_WIDTH = 64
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
    SAT_FAULT_RSP
  } sat_state_t;

  sat_state_t aw_state, ar_state;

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
  logic                       aw_fault;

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
  logic                       ar_fault;

  // Arbitration: writes take priority
  logic                       sat_arb_wr;

  //--------------------------------------------------------------------------
  // SAT access control module
  //--------------------------------------------------------------------------
  logic                          sat_req_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   sat_req_addr;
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

  capcxl_access_control u_sat (
    .clk                (clk),
    .rst_n              (rst_n),

    .mem_req_valid      (sat_req_valid),
    .mem_req_addr       (sat_req_addr),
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
      aw_id_buf     <= '0;
      aw_addr_buf   <= '0;
      aw_len_buf    <= '0;
      aw_region_buf <= '0;
      aw_user_buf   <= '0;
      aw_size_buf   <= '0;
      aw_burst_buf  <= '0;
      aw_prot_buf   <= '0;
      aw_qos_buf    <= '0;
      aw_cache_buf  <= '0;
      aw_lock_buf   <= '0;
      aw_fault      <= 1'b0;
    end else begin
      case (aw_state)
        SAT_IDLE: begin
          aw_fault <= 1'b0;
          if (ip_awvalid) begin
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
            aw_state      <= SAT_CHECK_WAIT;
          end
        end

        SAT_CHECK_WAIT: begin
          // Wait for the fixed-latency SAT compare/reduction pipeline.
          if (sat_arb_wr) begin
            if (sat_out_valid) begin
              aw_state <= SAT_FORWARD;
            end else if (sat_violation) begin
              aw_fault <= 1'b1;
              aw_state <= SAT_FAULT_RSP;
            end
          end
        end

        SAT_FORWARD: begin
          if (mc_awready)
            aw_state <= SAT_IDLE;
        end

        SAT_FAULT_RSP: begin
          if (ip_bready)
            aw_state <= SAT_IDLE;
        end

        default: aw_state <= SAT_IDLE;
      endcase
    end
  end

  assign ip_awready  = (aw_state == SAT_IDLE);
  assign mc_awvalid  = (aw_state == SAT_FORWARD);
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

  // Write data pass-through
  assign mc_wvalid = ip_wvalid && (aw_state == SAT_FORWARD || aw_state == SAT_IDLE);
  assign mc_wdata  = ip_wdata;
  assign mc_wstrb  = ip_wstrb;
  assign mc_wlast  = ip_wlast;
  assign mc_wuser  = ip_wuser;
  assign ip_wready = mc_wready && (aw_state == SAT_FORWARD || aw_state == SAT_IDLE);

  // Write response mux
  assign ip_bvalid = (aw_state == SAT_FAULT_RSP) ? 1'b1      : mc_bvalid;
  assign ip_bid    = (aw_state == SAT_FAULT_RSP) ? aw_id_buf  : mc_bid;
  assign ip_buser  = (aw_state == SAT_FAULT_RSP) ? 1'b0      : mc_buser;
  assign ip_bresp  = (aw_state == SAT_FAULT_RSP) ? 2'b10     : mc_bresp; // SLVERR
  assign mc_bready = (aw_state == SAT_FAULT_RSP) ? 1'b0      : ip_bready;

  //--------------------------------------------------------------------------
  // Read address path
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_state      <= SAT_IDLE;
      ar_id_buf     <= '0;
      ar_addr_buf   <= '0;
      ar_len_buf    <= '0;
      ar_region_buf <= '0;
      ar_user_buf   <= '0;
      ar_size_buf   <= '0;
      ar_burst_buf  <= '0;
      ar_prot_buf   <= '0;
      ar_qos_buf    <= '0;
      ar_cache_buf  <= '0;
      ar_lock_buf   <= '0;
      ar_fault      <= 1'b0;
    end else begin
      case (ar_state)
        SAT_IDLE: begin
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
            ar_state      <= SAT_CHECK_WAIT;
          end
        end

        SAT_CHECK_WAIT: begin
          if (!sat_arb_wr) begin
            if (sat_out_valid) begin
              ar_state <= SAT_FORWARD;
            end else if (sat_violation) begin
              ar_fault <= 1'b1;
              ar_state <= SAT_FAULT_RSP;
            end
          end
        end

        SAT_FORWARD: begin
          if (mc_arready)
            ar_state <= SAT_IDLE;
        end

        SAT_FAULT_RSP: begin
          if (ip_rready)
            ar_state <= SAT_IDLE;
        end

        default: ar_state <= SAT_IDLE;
      endcase
    end
  end

  assign ip_arready  = (ar_state == SAT_IDLE);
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
  assign ip_rvalid = (ar_state == SAT_FAULT_RSP) ? 1'b1      : mc_rvalid;
  assign ip_rlast  = (ar_state == SAT_FAULT_RSP) ? 1'b1      : mc_rlast;
  assign ip_rid    = (ar_state == SAT_FAULT_RSP) ? ar_id_buf  : mc_rid;
  assign ip_rdata  = (ar_state == SAT_FAULT_RSP) ? '0         : mc_rdata;
  assign ip_ruser  = (ar_state == SAT_FAULT_RSP) ? 1'b0      : mc_ruser;
  assign ip_rresp  = (ar_state == SAT_FAULT_RSP) ? 2'b10     : mc_rresp; // SLVERR
  assign mc_rready = (ar_state == SAT_FAULT_RSP) ? 1'b0      : ip_rready;

  //--------------------------------------------------------------------------
  // SAT request arbitration
  //--------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      sat_arb_wr <= 1'b0;
    else if (aw_state == SAT_CHECK_WAIT && ar_state != SAT_CHECK_WAIT)
      sat_arb_wr <= 1'b1;
    else if (ar_state == SAT_CHECK_WAIT && aw_state != SAT_CHECK_WAIT)
      sat_arb_wr <= 1'b0;
    else if (aw_state == SAT_CHECK_WAIT && ar_state == SAT_CHECK_WAIT)
      sat_arb_wr <= 1'b1; // Write priority
  end

  // Drive SAT request
  always_comb begin
    sat_req_valid   = 1'b0;
    sat_req_addr    = '0;
    sat_req_host_id = host_id;
    sat_req_type    = 3'b000;
    sat_req_data    = '0;

    if (sat_arb_wr && aw_state == SAT_CHECK_WAIT) begin
      sat_req_valid = 1'b1;
      sat_req_addr  = {{(PHYS_ADDR_WIDTH-AXI_ADDR_WIDTH){1'b0}}, aw_addr_buf};
      sat_req_type  = 3'b010; // Write
    end else if (!sat_arb_wr && ar_state == SAT_CHECK_WAIT) begin
      sat_req_valid = 1'b1;
      sat_req_addr  = {{(PHYS_ADDR_WIDTH-AXI_ADDR_WIDTH){1'b0}}, ar_addr_buf};
      sat_req_type  = 3'b001; // Read
    end
  end

endmodule
