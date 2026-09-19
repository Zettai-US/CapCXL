// Passive HIP-clock snapshots. No outputs feed the protocol datapath.
module capcxl_native_tx_observer (
  input wire clk,
  input wire [511:0] hdr_i,
  input wire [1023:0] data_i,
  input wire [127:0] prefix_i,
  input wire [31:0] control_i,
  input wire [47:0] credit_i,
  input wire [11:0] empty_i,
  (* preserve, noprune, dont_merge *) output reg [511:0] hdr,
  (* preserve, noprune, dont_merge *) output reg [1023:0] data,
  (* preserve, noprune, dont_merge *) output reg [127:0] prefix,
  (* preserve, noprune, dont_merge *) output reg [31:0] control,
  (* preserve, noprune, dont_merge *) output reg [47:0] credit,
  (* preserve, noprune, dont_merge *) output reg [11:0] empty,
  (* preserve, noprune, dont_merge *) output reg [31:0] ready_history,
  (* preserve, noprune, dont_merge *) output reg [63:0] cycles
);
  initial begin
    ready_history = 0;
    cycles = 0;
  end
  always @(posedge clk) begin
    hdr <= hdr_i;
    data <= data_i;
    prefix <= prefix_i;
    control <= control_i;
    credit <= credit_i;
    empty <= empty_i;
    ready_history <= {ready_history[30:0], control_i[28]};
    cycles <= cycles + 1'b1;
  end
endmodule
