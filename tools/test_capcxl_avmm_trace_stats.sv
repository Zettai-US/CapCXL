module test_capcxl_avmm_trace_stats;
  logic clk = 0;
  always #5 clk = ~clk;
  logic reset_n = 0, interface_reset_n = 1;
  logic [21:0] address = 22'h200e00;
  logic read = 0, write = 0, waitrequest = 0, readdatavalid = 0;
  logic [7:0] byteenable = 8'h0f;
  logic snapshot_req_toggle = 0;
  wire snapshot_ack_toggle;
  wire [127:0] stats;
  capcxl_avmm_trace_stats dut (.*);
  task automatic tick;
    @(posedge clk); #1;
  endtask
  task automatic snapshot;
    snapshot_req_toggle = ~snapshot_req_toggle;
    for (int i = 0; i < 8 && snapshot_ack_toggle != snapshot_req_toggle; i++)
      tick();
    if (snapshot_ack_toggle != snapshot_req_toggle)
      $fatal(1, "Snapshot acknowledgement timeout");
  endtask
  initial begin
    tick(); reset_n = 1; repeat (3) tick();
    @(negedge clk); read = 1; waitrequest = 1;
    tick(); snapshot();
    if (stats != 0) $fatal(1, "Backpressured read counted");
    @(negedge clk); waitrequest = 0;
    tick();
    @(negedge clk); read = 0;
    if (stats != 0) $fatal(1, "Live counters leaked into snapshot bus");
    snapshot();
    if (stats[63:32] != 1 || stats[31:0] != {1'b1,1'b0,byteenable,address})
      $fatal(1, "Accepted read/address not recorded");
    @(negedge clk); interface_reset_n = 0;
    repeat (3) tick();
    if (stats[63:32] != 1 || stats[95:64] != 0) $fatal(1, "Interface reset erased history");
    @(negedge clk); interface_reset_n = 1; readdatavalid = 1;
    tick();
    @(negedge clk); readdatavalid = 0;
    snapshot();
    if (stats[95:64] != 1) $fatal(1, "Response not counted");
    @(negedge clk); write = 1;
    tick();
    @(negedge clk); write = 0;
    snapshot();
    if (stats[127:96] != {1'b1,1'b0,byteenable,address}) $fatal(1, "Write not recorded");
    @(negedge clk); reset_n = 0; write = 0;
    tick(); if (stats != 0) $fatal(1, "POR did not clear counters");
    $display("PASS: coherent requested AVMM snapshots, counters and reset retention");
    $finish;
  end
endmodule
