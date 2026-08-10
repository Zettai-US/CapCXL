module capcxl_reset_sync (
  input  logic clk,
  input  logic async_reset_n,
  output logic reset_n
);

  (* ASYNC_REG = "TRUE", PRESERVE = "TRUE" *) logic [2:0] sync_ff;

  always_ff @(posedge clk or negedge async_reset_n) begin
    if (!async_reset_n)
      sync_ff <= '0;
    else
      sync_ff <= {sync_ff[1:0], 1'b1};
  end

  assign reset_n = sync_ff[2];

endmodule
