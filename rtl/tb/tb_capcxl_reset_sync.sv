`timescale 1ns/1ps
module tb_capcxl_reset_sync;
  logic clk = 1'b0;
  logic async_reset_n = 1'b1;
  logic [6:0] reset_n;
  logic [2:0] reference_q;
  logic [6:0] extended_reset_n;
  int release_clocks = 0;
  int extended_releases = 0;
  int checks = 0;
  int assertions = 0;
  always #5 clk = ~clk;
  capcxl_reset_sync #(.LEAF_COUNT(7)) dut (.*);
  capcxl_reset_sync #(.LEAF_COUNT(7), .EXTRA_RELEASE_CYCLES(16)) extended (
    .clk, .async_reset_n, .reset_n(extended_reset_n));

  always @(posedge clk or negedge async_reset_n) begin
    if (!async_reset_n) release_clocks = 0;
    else if (release_clocks < 19) release_clocks++;
    #0.001;
    if (extended_reset_n !== {7{release_clocks == 19}})
      $fatal(1, "RESET_EXTENSION: release occurred outside the required nineteenth edge");
    if (release_clocks == 19) extended_releases++;
  end

  // Original three-register release sequence, with the same asynchronous input.
  always_ff @(posedge clk or negedge async_reset_n)
    if (!async_reset_n) reference_q <= '0;
    else reference_q <= {reference_q[1:0], 1'b1};

  always @(negedge clk) begin
    if (reset_n !== {7{reference_q[2]}})
      $fatal(1, "RESET_SEQUENCE: leaves differ from the original release sequence");
    checks++;
  end

  initial begin
    #1;
    repeat (200) begin
      async_reset_n = 1'b0;
      #0.001;
      if (reset_n !== '0 || extended_reset_n !== '0)
        $fatal(1, "RESET_ASSERT: reset did not assert asynchronously");
      assertions++;
      #($urandom_range(1, 23));
      async_reset_n = 1'b1;
      #($urandom_range(1, 260));
    end
    repeat (20) @(negedge clk);
    if (reset_n !== '1 || extended_reset_n !== '1 || extended_releases < 10 ||
        checks < 200 || assertions != 200)
      $fatal(1, "RESET_COVERAGE: missing release or reset coverage");
    $display("RESET_PASS: %0d assertions, %0d default-sequence comparisons, %0d extended released cycles",
             assertions, checks, extended_releases);
    $finish;
  end
endmodule
