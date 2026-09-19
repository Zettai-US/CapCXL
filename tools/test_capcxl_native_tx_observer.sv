module test_capcxl_native_tx_observer;
  reg clk = 0;
  always #5 clk = !clk;
  reg [511:0] hdr_i = 0;
  reg [1023:0] data_i = 0;
  reg [127:0] prefix_i = 0;
  reg [31:0] control_i = 0;
  reg [47:0] credit_i = 0;
  reg [11:0] empty_i = 0;
  wire [511:0] hdr;
  wire [1023:0] data;
  wire [127:0] prefix;
  wire [31:0] control, ready_history;
  wire [47:0] credit;
  wire [11:0] empty;
  wire [63:0] cycles;
  capcxl_native_tx_observer dut (.*);
  initial begin
    #1;
    assert (cycles == 0 && ready_history == 0);
    hdr_i = {128'hfedcba98765432100123456789abcdef, 128'h0123456789abcdef,
             128'habcdef, 128'h1};
    data_i = '1;
    prefix_i = '1;
    credit_i = 48'h123456789abc;
    empty_i = 12'hcba;
    control_i = 32'h10000501;
    @(posedge clk); #1;
    assert (hdr == hdr_i && data == data_i && prefix == prefix_i);
    assert (control == control_i && credit == credit_i && empty == empty_i);
    assert (ready_history == 1 && cycles == 1);
    @(negedge clk);
    hdr_i = 0;
    data_i = 0;
    prefix_i = 0;
    control_i = 0;
    @(posedge clk); #1;
    assert (hdr == 0 && data == 0 && prefix == 0 && control == 0);
    assert (ready_history == 2 && cycles == 2);
    repeat (32) @(posedge clk);
    #1;
    assert (ready_history == 0 && cycles == 34);
    $display("PASS: exact snapshots, true zero bits, invalid cycles, ready history; not packet acceptance");
    $finish;
  end
endmodule
