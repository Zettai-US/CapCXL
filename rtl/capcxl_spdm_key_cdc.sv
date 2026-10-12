// One SPDM key per CEU reset. The source mailbox holds the complete key
// throughout a four-phase request/acknowledge transfer between unrelated clocks.
// The SPDM producer holds key_valid and key until its next reset.
module capcxl_spdm_key_cdc #(
  parameter int KEY_WIDTH = 6,
  parameter int SYNC_STAGES = 3
)(
  input  logic                 src_clk,
  input  logic                 src_reset_n,
  input  logic [KEY_WIDTH-1:0] src_key,
  input  logic                 src_key_valid,
  input  logic                 dst_clk,
  input  logic                 dst_reset_n,
  (* altera_attribute = "-name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  output logic [KEY_WIDTH-1:0] dst_key,
  output logic                 dst_key_valid
);
  // Either reset cancels/rearms the mailbox. Release is synchronized separately
  // in each domain, including when one of the clocks is stopped during reset.
  wire mailbox_reset_n = src_reset_n && dst_reset_n;
  wire src_run_n, dst_run_n;
  capcxl_reset_sync u_src_reset_sync (
    .clk(src_clk), .async_reset_n(mailbox_reset_n), .reset_n(src_run_n)
  );
  capcxl_reset_sync u_dst_reset_sync (
    .clk(dst_clk), .async_reset_n(mailbox_reset_n), .reset_n(dst_run_n)
  );

  (* altera_attribute = "-name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [KEY_WIDTH-1:0] key_hold_q;
  logic offered_q, request_q, acknowledge_q;
  // Only the single-bit handshake controls are metastability synchronizers.
  // Payload coherence comes from holding key_hold_q until acknowledgement,
  // with the bus delay/skew bounded by capcxl_spdm_key_cdc.sdc.
  (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS; -name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [SYNC_STAGES-1:0] request_sync_q;
  (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS; -name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [SYNC_STAGES-1:0] acknowledge_sync_q;

  wire offer = src_run_n && src_key_valid && !offered_q && !acknowledge_sync_q[SYNC_STAGES-1];
  wire receive_key = dst_run_n && request_sync_q[SYNC_STAGES-1] && !acknowledge_q;

  // Intentionally no reset on the payload: a source reset must not change the
  // bus underneath a destination capture. The handshake owns its validity.
  always_ff @(posedge src_clk) begin
    if (offer) key_hold_q <= src_key;
  end

  always_ff @(posedge src_clk or negedge src_run_n) begin
    if (!src_run_n) begin
      offered_q <= 1'b0;
      request_q <= 1'b0;
      acknowledge_sync_q <= '0;
    end else begin
      acknowledge_sync_q <= {acknowledge_sync_q[SYNC_STAGES-2:0], acknowledge_q};
      if (offer) begin
        offered_q <= 1'b1;
        request_q <= 1'b1;
      end else if (acknowledge_sync_q[SYNC_STAGES-1]) begin
        request_q <= 1'b0;
      end
    end
  end

  always_ff @(posedge dst_clk or negedge dst_run_n) begin
    if (!dst_run_n) begin
      request_sync_q <= '0;
      acknowledge_q <= 1'b0;
    end else begin
      request_sync_q <= {request_sync_q[SYNC_STAGES-2:0], request_q};
      if (!request_sync_q[SYNC_STAGES-1]) acknowledge_q <= 1'b0;
      else if (receive_key) acknowledge_q <= 1'b1;
    end
  end

  // Preserve the CEU's existing first-key-per-reset policy. A CSR/SPDM reset
  // cancels an in-flight mailbox, but cannot overwrite an already delivered
  // key. A CEU reset clears validity and rearms the source, so a still-valid
  // SPDM session can be delivered again. Outputs only change on dst_clk or
  // its own reset, never directly in response to the source-domain reset.
  always_ff @(posedge dst_clk) begin
    if (receive_key && !dst_key_valid) dst_key <= key_hold_q;
  end
  always_ff @(posedge dst_clk or negedge dst_reset_n) begin
    if (!dst_reset_n) dst_key_valid <= 1'b0;
    else if (receive_key) dst_key_valid <= 1'b1;
  end

`ifndef SYNTHESIS
  initial begin
    if (KEY_WIDTH < 1 || SYNC_STAGES < 2) $fatal(1, "Invalid SPDM key CDC parameters");
  end
`endif
endmodule
