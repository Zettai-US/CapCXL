module capcxl_reset_sync #(
  parameter int LEAF_COUNT = 1,
  parameter int EXTRA_RELEASE_CYCLES = 0
)(
  input  logic clk,
  input  logic async_reset_n,
  output logic [LEAF_COUNT-1:0] reset_n
);

  // Synchronize once, then distribute through a separate extension chain per
  // leaf. A shared last extension flop had to reach every distant reset leaf
  // in one 450 MHz cycle. The local chains preserve the exact release edge.
  (* ASYNC_REG = "TRUE", PRESERVE = "TRUE" *) logic [1:0] sync_ff;
  // Separate final-stage registers let the fitter place each release source
  // near its consumers. All leaves release together after 3 + extra clocks.
  (* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [LEAF_COUNT-1:0] release_q;

  always_ff @(posedge clk or negedge async_reset_n) begin
    if (!async_reset_n) begin
      sync_ff <= '0;
    end else begin
      sync_ff <= {sync_ff[0], 1'b1};
    end
  end

  for (genvar leaf = 0; leaf < LEAF_COUNT; leaf++) begin : g_leaf
    if (EXTRA_RELEASE_CYCLES > 0) begin : g_extended
      (* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *)
      logic [EXTRA_RELEASE_CYCLES-1:0] extension_q;
      always_ff @(posedge clk or negedge async_reset_n) begin
        if (!async_reset_n) begin
          extension_q <= '0;
          release_q[leaf] <= 1'b0;
        end else begin
          extension_q <= (extension_q << 1) | EXTRA_RELEASE_CYCLES'(sync_ff[1]);
          release_q[leaf] <= extension_q[EXTRA_RELEASE_CYCLES-1];
        end
      end
    end else begin : g_direct
      always_ff @(posedge clk or negedge async_reset_n)
        if (!async_reset_n) release_q[leaf] <= 1'b0;
        else release_q[leaf] <= sync_ff[1];
    end
  end

  assign reset_n = release_q;

endmodule
