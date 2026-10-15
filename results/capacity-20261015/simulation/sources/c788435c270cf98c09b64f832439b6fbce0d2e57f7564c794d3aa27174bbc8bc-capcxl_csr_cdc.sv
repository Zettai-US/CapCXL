// Single-outstanding Avalon-MM bundled-data mailbox. Only toggle controls
// traverse synchronizers; payload is held for the entire round trip.
module capcxl_csr_cdc #(
  parameter int TIMEOUT_CYCLES = 1024,
  parameter int SYNC_STAGES = 3
)(
  input logic src_clk, src_reset_n,
  input logic [21:0] s_address,
  input logic s_read, s_write,
  input logic [63:0] s_writedata,
  input logic [7:0] s_byteenable,
  output logic s_waitrequest, s_readdatavalid,
  output logic [63:0] s_readdata,
  output logic fault,
  input logic dst_clk, dst_reset_n,
  output logic [21:0] m_address,
  output logic m_read, m_write,
  output logic [63:0] m_writedata,
  output logic [7:0] m_byteenable,
  input logic m_waitrequest, m_readdatavalid, m_writeresponsevalid,
  input logic [63:0] m_readdata
);
  localparam int TIMER_W = $clog2(TIMEOUT_CYCLES + 1);
  wire mailbox_reset_n = src_reset_n && dst_reset_n;
  wire src_run_n, dst_run_n;
  capcxl_reset_sync u_src_reset_sync (
    .clk(src_clk), .async_reset_n(mailbox_reset_n), .reset_n(src_run_n)
  );
  capcxl_reset_sync u_dst_reset_sync (
    .clk(dst_clk), .async_reset_n(mailbox_reset_n), .reset_n(dst_run_n)
  );
  (* altera_attribute = "-name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [94:0] request_hold_q, request_capture_q;
  (* altera_attribute = "-name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [63:0] response_hold_q, response_capture_q;
  (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS; -name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [SYNC_STAGES-1:0] request_sync_q, acknowledge_sync_q;
  logic request_q, acknowledge_q, busy_q, read_q, write_ack_q;
  logic [TIMER_W-1:0] timer_q;
  typedef enum logic [1:0] {IDLE, ISSUE, WAIT_DATA} state_t;
  state_t state;
  // Reads accept immediately; writes hold waitrequest until the destination
  // confirms execution. This also orders subsequent accesses via the PIO path.
  wire offer = src_run_n && !busy_q && !write_ack_q && (s_read || s_write);
  wire receive_request = dst_run_n && state == IDLE &&
                         request_sync_q[SYNC_STAGES-1] != acknowledge_q;
  wire receive_response = src_run_n && busy_q && !fault &&
                          acknowledge_sync_q[SYNC_STAGES-1] == request_q;
  wire issue_done = state == ISSUE && !m_waitrequest;
  // The destination arbiter returns registered responses (minimum latency 1).
  // Ignore response-valid during acceptance: after a source-only reset this
  // can still be the cancelled transaction's completion from the arbiter.
  wire read_done = request_capture_q[94] && m_readdatavalid && state == WAIT_DATA;
  wire complete = read_done || (state == WAIT_DATA &&
                   !request_capture_q[94] && m_writeresponsevalid);

  assign s_waitrequest = !src_run_n ||
                         (s_write ? (!write_ack_q && !fault) : (busy_q || write_ack_q));
  assign s_readdata = fault ? 64'hffff_ffff_ffff_ffff : response_capture_q;
  assign {m_address, m_writedata, m_byteenable} = request_capture_q[93:0];
  assign m_read = dst_run_n && state == ISSUE && request_capture_q[94];
  assign m_write = dst_run_n && state == ISSUE && !request_capture_q[94];

  // Payload registers have no asynchronous reset. Either reset cancels both
  // control halves before new transfers; data is valid only after handshake.
  always_ff @(posedge src_clk) begin
    if (offer && !fault) request_hold_q <= {s_read, s_address, s_writedata, s_byteenable};
    if (receive_response) response_capture_q <= response_hold_q;
  end
  always_ff @(posedge dst_clk) begin
    if (receive_request) request_capture_q <= request_hold_q;
    if (dst_run_n && complete) response_hold_q <= m_readdata;
  end
  always_ff @(posedge src_clk or negedge src_run_n) begin
    if (!src_run_n) begin
      request_q <= 0;
      acknowledge_sync_q <= 0;
      busy_q <= 0;
      read_q <= 0;
      write_ack_q <= 0;
      timer_q <= 0;
      fault <= 0;
      s_readdatavalid <= 0;
    end else begin
      acknowledge_sync_q <= {acknowledge_sync_q[SYNC_STAGES-2:0], acknowledge_q};
      s_readdatavalid <= 0;
      write_ack_q <= 0;
      if (offer) begin
        if (fault) s_readdatavalid <= s_read;
        else begin
          request_q <= !request_q;
          busy_q <= 1;
          read_q <= s_read;
          timer_q <= 0;
        end
      end else if (busy_q) begin
        if (receive_response) begin
          busy_q <= 0;
          s_readdatavalid <= read_q;
          write_ack_q <= !read_q;
        end else if (timer_q == TIMER_W'(TIMEOUT_CYCLES - 1)) begin
          // A stopped destination clock must not strand the PCIe read. Hold
          // the original request forever and reject new work until reset.
          // An already accepted write may still execute when that clock resumes.
          fault <= 1;
          busy_q <= 0;
          s_readdatavalid <= read_q;
        end else timer_q <= timer_q + 1'b1;
      end
    end
  end
  always_ff @(posedge dst_clk or negedge dst_run_n) begin
    if (!dst_run_n) begin
      request_sync_q <= 0;
      acknowledge_q <= 0;
      state <= IDLE;
    end else begin
      request_sync_q <= {request_sync_q[SYNC_STAGES-2:0], request_q};
      if (receive_request) state <= ISSUE;
      else if (complete) begin
        acknowledge_q <= request_sync_q[SYNC_STAGES-1];
        state <= IDLE;
      end else if (issue_done) state <= WAIT_DATA;
    end
  end
`ifndef SYNTHESIS
  initial if (SYNC_STAGES < 2 || TIMEOUT_CYCLES < 2)
    $fatal(1, "Invalid CSR CDC parameters");
`endif
endmodule
