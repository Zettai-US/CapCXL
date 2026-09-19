// Passive lifetime counters: interface reset never erases configuration history.
module capcxl_avmm_trace_stats (
  input logic clk, reset_n, interface_reset_n,
  input logic [21:0] address,
  input logic read, write, waitrequest, readdatavalid,
  input logic [7:0] byteenable,
  input logic snapshot_req_toggle,
  output logic snapshot_ack_toggle,
  output logic [127:0] stats
);
  (* async_reg = "true" *) logic [1:0] reset_release;
  wire local_reset_n = reset_release[1];
  logic [31:0] last_read, last_write, accepted_reads, read_responses;
  (* async_reg = "true" *) logic [2:0] snapshot_req_sync;
  always_ff @(posedge clk or negedge reset_n)
    if (!reset_n) reset_release <= 0;
    else reset_release <= {reset_release[0], 1'b1};
  always_ff @(posedge clk or negedge local_reset_n) begin
    if (!local_reset_n) begin
      last_read <= 0;
      last_write <= 0;
      accepted_reads <= 0;
      read_responses <= 0;
      snapshot_req_sync <= 0;
      snapshot_ack_toggle <= 0;
      stats <= 0;
    end else begin
      snapshot_req_sync <= {snapshot_req_sync[1:0], snapshot_req_toggle};
      if (interface_reset_n) begin
        if (read && !waitrequest) begin
          last_read <= {1'b1, 1'b0, byteenable, address};
          accepted_reads <= accepted_reads + 1'b1;
        end
        if (write && !waitrequest)
          last_write <= {1'b1, 1'b0, byteenable, address};
        if (readdatavalid)
          read_responses <= read_responses + 1'b1;
      end
      if (snapshot_req_sync[2] != snapshot_ack_toggle) begin
        stats <= {last_write, read_responses, accepted_reads, last_read};
        snapshot_ack_toggle <= snapshot_req_sync[2];
      end
    end
  end
endmodule
