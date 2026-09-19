`timescale 1ns/1ps
module test_capcxl_bar_scratch;
  logic clk = 0;
  always #5 clk = ~clk;
  logic reset_n = 0;
  logic [21:0] address = 0;
  logic read = 0, write = 0, poison = 0;
  logic [7:0] byteenable = 8'hff;
  logic [63:0] writedata = 0, readdata;
  logic readdatavalid, waitrequest;
  capcxl_type3_pf1_terminator #(.SCRATCH_ENABLE(1'b1)) dut (.*);
  task automatic tick;
    @(posedge clk); #1;
  endtask
  task automatic rd(input logic [21:0] a, input logic [63:0] expected,
                    input logic [7:0] be = 8'hff);
    @(negedge clk); address = a; read = 1; write = 0; byteenable = be;
    tick();
    assert (!waitrequest && readdatavalid && readdata == expected)
      else $fatal(1, "scratch read %h: got %h expected %h", a, readdata, expected);
    tick();
    assert (waitrequest && !readdatavalid);
    @(negedge clk); read = 0;
    tick();
  endtask
  task automatic wr(input logic [21:0] a, input logic [63:0] value,
                    input logic [7:0] be = 8'hff, input bit poisoned = 0);
    @(negedge clk); address = a; write = 1; read = 0;
    writedata = value; byteenable = be; poison = poisoned;
    tick();
    assert (!waitrequest && !readdatavalid);
    tick();
    assert (waitrequest && !readdatavalid);
    @(negedge clk); write = 0; poison = 0;
    tick();
  endtask
  initial begin
    tick();
    @(negedge clk); reset_n = 1;
    rd(0, 64'h43415043584c0001);
    rd(8, 1); rd(16, 64'h5343524154434801); rd(24, 512);
    rd(32, 0); rd(40, 0);
    for (int i = 0; i < 64; i++) rd(22'h1000 + 22'(i*8), 0);
    for (int i = 0; i < 64; i++) wr(22'h1000 + 22'(i*8), 64'(i)+1);
    for (int i = 0; i < 64; i++) rd(22'h1000 + 22'(i*8), 64'(i)+1);
    rd(32, 512); rd(40, 64);
    wr(22'h1000, 64'hffeeddccbbaa9988, 8'h55);
    rd(22'h1000, 64'h00ee00cc00aa0088);
    rd(22'h1000, 64'h0000000000aa0088, 8'h0f);
    wr(22'h1000, 64'hffffffffffffffff, 0);
    wr(22'h1000, 64'hffffffffffffffff, 8'hff, 1);
    rd(22'h1000, 64'h00ee00cc00aa0088);
    rd(32, 516); rd(40, 66);
    wr(0, 0); wr(8, 0); wr(16, 0); wr(32, 0);
    wr(22'h1200, 64'hffffffffffffffff);
    wr(22'h1001, 64'hffffffffffffffff);
    wr(22'h201000, 64'hffffffffffffffff);
    rd(0, 64'h43415043584c0001); rd(8, 1);
    rd(32, 516); rd(40, 66); rd(22'h201000, 0);
    // Reset before the write acceptance edge must discard the offer.
    @(negedge clk); address = 22'h1000; write = 1; writedata = 64'h1234;
    byteenable = 8'hff;
    tick(); assert (!waitrequest);
    @(negedge clk); reset_n = 0;
    tick(); assert (waitrequest && !readdatavalid);
    @(negedge clk); write = 0; reset_n = 1;
    tick();
    rd(32, 0); rd(40, 0); rd(22'h1000, 0); rd(22'h11f8, 0);
    $display("PASS: scratch ABI, all words, byte masks, poison, bounds, configuration isolation, counters, reset cancellation");
    $finish;
  end
endmodule
