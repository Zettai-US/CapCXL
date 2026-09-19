module stp_smoke(input logic clk, reset_n, output logic [7:0] count);
  (* preserve *) logic [7:0] unused_count;
  (* keep *) wire [7:0] unused_alias = unused_count;
  always_ff @(posedge clk or negedge reset_n)
    if (!reset_n) count <= 0;
    else count <= count + 1'b1;
  always_ff @(posedge clk or negedge reset_n)
    if (!reset_n) unused_count <= 0;
    else unused_count <= unused_count + 8'd3;
endmodule
