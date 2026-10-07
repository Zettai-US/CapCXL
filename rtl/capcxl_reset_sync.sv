module capcxl_reset_sync #(
  parameter int LEAF_COUNT = 1,
  parameter int EXTRA_RELEASE_CYCLES = 0
)(
  input  logic clk,
  input  logic async_reset_n,
  output logic [LEAF_COUNT-1:0] reset_n
);

  // Two synchronizer stages followed by an optional reset extension. The
  // board uses the extension to cover the fitter's reset-sequence requirement.
  (* ASYNC_REG = "TRUE", PRESERVE = "TRUE" *) logic [EXTRA_RELEASE_CYCLES+1:0] sync_ff;
  // Separate final-stage registers let the fitter place each release source
  // near its consumers. All leaves release together after 3 + extra clocks.
  (* PRESERVE = "TRUE", DONT_MERGE = "TRUE" *) logic [LEAF_COUNT-1:0] release_q;

  always_ff @(posedge clk or negedge async_reset_n) begin
    if (!async_reset_n) begin
      sync_ff <= '0;
      release_q <= '0;
    end else begin
      sync_ff <= {sync_ff[EXTRA_RELEASE_CYCLES:0], 1'b1};
      release_q <= {LEAF_COUNT{sync_ff[EXTRA_RELEASE_CYCLES+1]}};
    end
  end

  assign reset_n = release_q;

endmodule
