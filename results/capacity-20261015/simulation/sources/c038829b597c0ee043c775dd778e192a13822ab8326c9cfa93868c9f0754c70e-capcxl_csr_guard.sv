// CAFU-facing watchdog, reset only by the CAFU domain. The CDC mailbox must
// reset both halves together, so its own watchdog cannot protect a request
// while the destination reset is asserted (or cancels an accepted request).
module capcxl_csr_guard #(
  parameter int TIMEOUT_CYCLES = 1024
)(
  input logic clk, rst_n,
  input logic s_read, s_write,
  output logic s_waitrequest, s_readdatavalid,
  output logic [63:0] s_readdata,
  output logic m_read, m_write,
  input logic m_waitrequest, m_readdatavalid, m_fault,
  input logic [63:0] m_readdata,
  output logic fault
);
  localparam int TIMER_W = $clog2(TIMEOUT_CYCLES + 1);
  wire run_n;
  capcxl_reset_sync u_reset_sync (
    .clk, .async_reset_n(rst_n), .reset_n(run_n)
  );
  logic pending_read_q, fault_q, error_valid_q;
  logic [TIMER_W-1:0] timer_q;

  assign m_read = run_n && !fault_q && !pending_read_q && s_read;
  assign m_write = run_n && !fault_q && !pending_read_q && s_write;
  assign s_waitrequest = !run_n || (!fault_q && (pending_read_q || m_waitrequest));
  assign s_readdatavalid = run_n &&
                          (fault_q ? error_valid_q : (pending_read_q && m_readdatavalid));
  assign s_readdata = fault_q ? 64'hffff_ffff_ffff_ffff : m_readdata;
  assign fault = fault_q || m_fault;

  always_ff @(posedge clk or negedge run_n) begin
    if (!run_n) begin
      pending_read_q <= 0;
      fault_q <= 0;
      error_valid_q <= 0;
      timer_q <= 0;
    end else begin
      error_valid_q <= 0;
      if (fault_q) begin
        // Every new request fails locally. Never forward or reuse a late reply.
        error_valid_q <= s_read;
      end else if (m_fault) begin
        fault_q <= 1;
        // A mailbox timeout can already be returning the failed read this
        // cycle. Do not send a duplicate completion in that case.
        error_valid_q <= (pending_read_q && !m_readdatavalid) || (s_read && !s_waitrequest);
        pending_read_q <= 0;
        timer_q <= 0;
      end else if (pending_read_q && m_readdatavalid) begin
        pending_read_q <= 0;
        timer_q <= 0;
      end else if (s_write && !s_waitrequest) begin
        // The mailbox accepts a write only after destination execution.
        timer_q <= 0;
      end else if (pending_read_q || s_read || s_write) begin
        if (timer_q == TIMER_W'(TIMEOUT_CYCLES - 1)) begin
          fault_q <= 1;
          // A stalled, unaccepted read first sees waitrequest go low, then
          // receives its error next cycle via the fault_q branch above.
          error_valid_q <= pending_read_q || (s_read && !s_waitrequest);
          pending_read_q <= 0;
        end else begin
          timer_q <= timer_q + 1'b1;
          if (s_read && !s_waitrequest) pending_read_q <= 1;
        end
      end else timer_q <= 0;
    end
  end
`ifndef SYNTHESIS
  initial if (TIMEOUT_CYCLES < 2) $fatal(1, "Invalid CSR guard timeout");
`endif
endmodule
