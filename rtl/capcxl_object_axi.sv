`timescale 1ns/1ps
// Board-only, atomic AW/W, single 64-byte line adapter. SAT/context CEU remains
// upstream. The object checker and management client share this stripe's real
// mc_top; metadata responses are never forwarded to a host response channel.
module capcxl_object_axi #(
  parameter bit MAPPING_WINDOWS = 1'b0,
  parameter logic [63:0] RAW_BYTES = capcxl_object_pkg::OBJECT_RAW_BYTES,
  parameter logic [63:0] PAYLOAD_BYTES = capcxl_object_pkg::OBJECT_PAYLOAD_BYTES,
  parameter int SLICE = 0,
  parameter int CACHE_LINES = capcxl_object_pkg::OBJECT_CACHE_LINES,
  parameter logic [51:0] RETIRED_PAGE = capcxl_object_pkg::OBJECT_RETIRED_PAGE,
  parameter logic [51:0] SPARE_PAGE = capcxl_object_pkg::OBJECT_SPARE_PAGE,
  parameter int TIMEOUT_CYCLES = 65536
)(
  input logic clk, rst_n,
  input logic lab_dax_bypass,
  input logic [15:0] host_id,
  input logic cfg_valid, cfg_quiesced,
  input logic [2:0] cfg_command,
  input logic [24:0] cfg_object,
  input logic [127:0] cfg_record,
  output logic cfg_ready, cfg_done, cfg_error,
  output logic [127:0] cfg_readback,
  output logic idle, armed, fault,
  output logic [63:0] lookups, hits, misses, fills, denied, invalidations,
  output logic window_valid, window_write,
  output logic [51:0] window_address,
  input logic window_ready, window_rsp_valid, window_allow,
  input logic [51:0] window_rsp_address,
  output logic window_rsp_ready,
  input logic  s_awvalid,
  input logic [8-1:0] s_awid,
  input logic [52-1:0] s_awaddr,
  input logic [10-1:0] s_awlen,
  input logic [3:0] s_awregion,
  input logic  s_awuser,
  input logic [2:0] s_awsize,
  input logic [1:0] s_awburst,
  input logic [2:0] s_awprot,
  input logic [3:0] s_awqos,
  input logic [3:0] s_awcache,
  input logic [1:0] s_awlock,
  output logic  s_awready,
  input logic  s_wvalid,
  input logic [512-1:0] s_wdata,
  input logic [64-1:0] s_wstrb,
  input logic  s_wlast,
  input logic  s_wuser,
  output logic  s_wready,
  output logic  s_bvalid,
  output logic [8-1:0] s_bid,
  output logic  s_buser,
  output logic [1:0] s_bresp,
  input logic  s_bready,
  input logic  s_arvalid,
  input logic [8-1:0] s_arid,
  input logic [52-1:0] s_araddr,
  input logic [10-1:0] s_arlen,
  input logic [3:0] s_arregion,
  input logic  s_aruser,
  input logic [2:0] s_arsize,
  input logic [1:0] s_arburst,
  input logic [2:0] s_arprot,
  input logic [3:0] s_arqos,
  input logic [3:0] s_arcache,
  input logic [1:0] s_arlock,
  output logic  s_arready,
  output logic  s_rvalid,
  output logic  s_rlast,
  output logic [8-1:0] s_rid,
  output logic [512-1:0] s_rdata,
  output logic  s_ruser,
  output logic [1:0] s_rresp,
  input logic  s_rready,
  output logic  m_awvalid,
  output logic [8-1:0] m_awid,
  output logic [52-1:0] m_awaddr,
  output logic [10-1:0] m_awlen,
  output logic [3:0] m_awregion,
  output logic  m_awuser,
  output logic [2:0] m_awsize,
  output logic [1:0] m_awburst,
  output logic [2:0] m_awprot,
  output logic [3:0] m_awqos,
  output logic [3:0] m_awcache,
  output logic [1:0] m_awlock,
  input logic  m_awready,
  output logic  m_wvalid,
  output logic [512-1:0] m_wdata,
  output logic [64-1:0] m_wstrb,
  output logic  m_wlast,
  output logic  m_wuser,
  input logic  m_wready,
  input logic  m_bvalid,
  input logic [8-1:0] m_bid,
  input logic  m_buser,
  input logic [1:0] m_bresp,
  output logic  m_bready,
  output logic  m_arvalid,
  output logic [8-1:0] m_arid,
  output logic [52-1:0] m_araddr,
  output logic [10-1:0] m_arlen,
  output logic [3:0] m_arregion,
  output logic  m_aruser,
  output logic [2:0] m_arsize,
  output logic [1:0] m_arburst,
  output logic [2:0] m_arprot,
  output logic [3:0] m_arqos,
  output logic [3:0] m_arcache,
  output logic [1:0] m_arlock,
  input logic  m_arready,
  input logic  m_rvalid,
  input logic  m_rlast,
  input logic [8-1:0] m_rid,
  input logic [512-1:0] m_rdata,
  input logic  m_ruser,
  input logic [1:0] m_rresp,
  output logic  m_rready
);
  typedef enum logic [3:0] {IDLE, CHECK_SEND, CHECK_WAIT, DATA_SEND,
                            DATA_WAIT, RESPONSE, WINDOW_SEND, WINDOW_WAIT,
                            BASELINE_PREPARE} state_t;
  state_t state;
  logic [51:0] address_q;
  logic [51:0] backend_address_q;
  logic [7:0] id_q;
  logic write_q, poison_q;
  logic [15:0] host_q;
  logic [511:0] data_q, response_data;
  logic [63:0] strb_q;
  logic [1:0] response_code;
  logic response_poison;
  logic check_valid, check_ready, check_rsp, check_allow, ceu_idle;
  logic meta_valid, meta_ready, meta_write, meta_rsp, meta_rsp_ready;
  logic [51:0] meta_address;
  logic [511:0] meta_data;
  logic [63:0] meta_strb;
  logic meta_pending, meta_pending_write;
  logic meta_response_valid, meta_error_q;
  logic [511:0] meta_rdata_q;
  wire host_take_write = s_awvalid && s_awready;
  wire host_take_read = s_arvalid && s_arready;
`ifdef CAPCXL_DAX_ABLATION
  wire dax_bypass = lab_dax_bypass;
`else
  wire dax_bypass = 1'b0;
`endif
  wire host_send = state == DATA_SEND;
  wire metadata_send = !host_send && meta_valid && !meta_pending;
  wire backend_write = host_send ? write_q : meta_write;
  wire backend_valid = host_send || metadata_send;
  wire backend_take = backend_valid && (backend_write ? (m_awready && m_wready) : m_arready);
  wire meta_error = meta_pending_write ? (m_bid != 0 || m_bresp != 0 || m_buser) :
                     (m_rid != 0 || m_rresp != 0 || m_ruser || !m_rlast);

  assign idle = state == IDLE && ceu_idle && !meta_pending && !fault;
  assign s_awready = rst_n && idle && !cfg_valid && s_wvalid;
  assign s_wready = s_awready && s_awvalid;
  assign s_arready = rst_n && idle && !cfg_valid && !s_awvalid;
  assign check_valid = state == CHECK_SEND;
  assign window_valid = MAPPING_WINDOWS && state == WINDOW_SEND;
  assign window_address = address_q;
  assign window_write = write_q;
  assign window_rsp_ready = state == WINDOW_WAIT;
  assign s_bvalid = state == RESPONSE && write_q;
  assign s_rvalid = state == RESPONSE && !write_q;
  assign s_bid = id_q;
  assign s_rid = id_q;
  assign s_bresp = response_code;
  assign s_rresp = response_code;
  assign s_buser = response_poison;
  assign s_ruser = response_poison;
  assign s_rlast = 1;
  assign s_rdata = response_data;

  assign m_awvalid = rst_n && backend_valid && backend_write;
  assign m_wvalid = m_awvalid;
  assign m_arvalid = rst_n && backend_valid && !backend_write;
  assign m_awaddr = host_send ? backend_address_q : meta_address;
  assign m_araddr = host_send ? backend_address_q : meta_address;
  assign m_awid = host_send ? id_q : 8'b0;
  assign m_arid = host_send ? id_q : 8'b0;
  assign m_wdata = host_send ? data_q : meta_data;
  assign m_wstrb = host_send ? strb_q : meta_strb;
  assign m_wuser = host_send && poison_q;
  assign m_wlast = 1;
  assign m_awlen = 0; assign m_arlen = 0;
  assign m_awsize = 6; assign m_arsize = 6;
  assign m_awburst = 1; assign m_arburst = 1;
  assign m_awregion = 0; assign m_arregion = 0;
  assign m_awuser = 0; assign m_aruser = 0;
  assign m_awprot = 0; assign m_arprot = 0;
  assign m_awqos = 0; assign m_arqos = 0;
  assign m_awcache = 0; assign m_arcache = 0;
  assign m_awlock = 0; assign m_arlock = 0;
  assign m_bready = meta_pending ? (meta_pending_write && !meta_response_valid) :
                    state == DATA_WAIT && write_q;
  assign m_rready = meta_pending ? (!meta_pending_write && !meta_response_valid) :
                    state == DATA_WAIT && !write_q;
  assign meta_ready = metadata_send && backend_take;
  assign meta_rsp = meta_response_valid;

  capcxl_object_ceu #(.RAW_BYTES(RAW_BYTES), .PAYLOAD_BYTES(PAYLOAD_BYTES),
    .SLICE(SLICE), .CACHE_LINES(CACHE_LINES), .TIMEOUT_CYCLES(TIMEOUT_CYCLES)) u_directory (
    .clk, .rst_n, .req_valid(check_valid), .req_ready(check_ready),
    .req_dpa(address_q), .req_write(write_q), .req_host(host_q),
    .rsp_valid(check_rsp), .rsp_ready(state == CHECK_WAIT), .rsp_allow(check_allow),
    .cfg_valid, .cfg_ready, .cfg_quiesced, .cfg_command, .cfg_object, .cfg_record,
    .cfg_done, .cfg_error, .cfg_readback, .idle(ceu_idle), .armed, .fault,
    .lookups, .hits, .misses, .fills, .denied, .invalidations,
    .mem_valid(meta_valid), .mem_ready(meta_ready), .mem_write(meta_write),
    .mem_address(meta_address), .mem_wdata(meta_data), .mem_wstrb(meta_strb),
    .mem_rsp_valid(meta_rsp), .mem_rsp_ready(meta_rsp_ready), .mem_rdata(meta_rdata_q),
    .mem_error(meta_error_q)
  );
  // One owned response slot separates the checker state/compare logic from
  // mc_top's response-FIFO ready path. Ownership remains meta_pending until
  // the checker consumes this slot, including late replies drained in LOCKED.
  always_ff @(posedge clk) begin
    if (meta_pending && (meta_pending_write ? (m_bvalid && m_bready) : (m_rvalid && m_rready))) begin
      meta_rdata_q <= m_rdata;
      meta_error_q <= meta_error;
    end
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin meta_pending <= 0; meta_pending_write <= 0; meta_response_valid <= 0; end
    else begin
      if (meta_valid && meta_ready) begin meta_pending <= 1; meta_pending_write <= meta_write; end
      else if (meta_rsp && meta_rsp_ready) meta_pending <= 0;
      if (meta_pending && (meta_pending_write ? (m_bvalid && m_bready) : (m_rvalid && m_rready)))
        meta_response_valid <= 1;
      else if (meta_rsp && meta_rsp_ready) meta_response_valid <= 0;
    end
  end
  always_ff @(posedge clk) begin
    if (host_take_write || host_take_read) begin
      address_q <= host_take_write ? s_awaddr : s_araddr;
      id_q <= host_take_write ? s_awid : s_arid;
      data_q <= s_wdata; strb_q <= s_wstrb; poison_q <= s_wuser;
      host_q <= host_id;
    end
    if (MAPPING_WINDOWS && state == WINDOW_WAIT && window_rsp_valid && window_allow)
      address_q <= window_rsp_address;
    // Remap after capturing the logical DPA. Authorization continues to use
    // address_q; only the final payload backend address changes. Metadata
    // requests cannot enter this mux, and host accesses to the spare are denied.
    backend_address_q <= address_q[51:12] == RETIRED_PAGE[51:12] ?
                         {SPARE_PAGE[51:12],address_q[11:0]} : address_q;
    if (state == IDLE) response_data <= 0;
    else if (state == DATA_WAIT && !write_q && m_rvalid)
      response_data <= (m_rid == id_q && m_rresp == 0 && !m_ruser && m_rlast) ? m_rdata : 512'b0;
  end
  initial begin
    assert(RETIRED_PAGE[11:0] == 0 && SPARE_PAGE[11:0] == 0 &&
           {12'b0,SPARE_PAGE} >= PAYLOAD_BYTES+(PAYLOAD_BYTES >> 5) &&
           {12'b0,SPARE_PAGE}+4096 <= RAW_BYTES)
      else $fatal(1,"Retired-page replacement overlaps payload/metadata or physical limit");
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE; write_q <= 0; response_code <= 0; response_poison <= 0;
    end else begin
      case (state)
        IDLE: if (host_take_write || host_take_read) begin
          write_q <= host_take_write; response_poison <= 0; response_code <= 2'b10;
          // Fail closed if a future upstream revision violates the board's
          // single-line profile. This is deliberately not a general AXI bridge.
          if (host_take_write ? (s_awlen != 0 || s_awsize != 6 || !s_wlast) :
                                (s_arlen != 0 || s_arsize != 6)) state <= RESPONSE;
          else state <= dax_bypass ? BASELINE_PREPARE :
                        (MAPPING_WINDOWS ? WINDOW_SEND : CHECK_SEND);
        end
        // Raw DPA addressing in the laboratory DAX arm: no window, key,
        // descriptor or directory lookup. Retain identical payload capacity,
        // line/stripe geometry, retired-page remapping and response ownership.
        // This stage also lets backend_address_q capture the current DPA.
        BASELINE_PREPARE: state <= address_q[5:0] == 0 &&
          address_q[6] == 1'(SLICE) && {12'b0,address_q} <= PAYLOAD_BYTES-64 ?
          DATA_SEND : RESPONSE;
        WINDOW_SEND: if (window_ready) state <= WINDOW_WAIT;
        WINDOW_WAIT: if (window_rsp_valid) state <= window_allow ? CHECK_SEND : RESPONSE;
        CHECK_SEND: if (fault) state <= RESPONSE;
                    else if (check_ready) state <= CHECK_WAIT;
        CHECK_WAIT: if (fault) state <= RESPONSE;
                    else if (check_rsp) state <= check_allow ? DATA_SEND : RESPONSE;
        DATA_SEND: if (backend_take) state <= DATA_WAIT;
        DATA_WAIT: begin
          if (write_q && m_bvalid) begin
            response_code <= m_bid == id_q ? m_bresp : 2'b10;
            response_poison <= m_buser; state <= RESPONSE;
          end else if (!write_q && m_rvalid) begin
            response_code <= m_rid == id_q && m_rlast ? m_rresp : 2'b10;
            response_poison <= m_ruser; state <= RESPONSE;
          end
        end
        RESPONSE: if (write_q ? s_bready : s_rready) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
`ifndef SYNTHESIS
  always @(posedge clk) if (rst_n) begin
    assert(!m_awvalid || m_awready == m_wready) else $fatal(1,"Non-atomic board backend");
    assert(!(host_send && (meta_valid || meta_pending))) else $fatal(1,"Metadata/payload ownership overlap");
    if (cfg_valid && cfg_ready) assert(state == IDLE && cfg_quiesced)
      else $fatal(1,"Management command without drained AXI path");
  end
`endif
endmodule
