module test_capcxl_type3_pf1_terminator;
  logic clk = 0;
  always #5 clk = ~clk;
  logic reset_n = 0;
  logic [21:0] address = 0;
  logic read = 0, write = 0;
  logic [7:0] byteenable = 8'hff;
  logic [63:0] writedata = 0;
  logic poison = 0;
  logic [63:0] readdata;
  logic readdatavalid, waitrequest;
  int accepted_reads = 0, accepted_writes = 0, responses = 0;
  capcxl_type3_pf1_terminator #(.SCRATCH_ENABLE(1'b0)) dut (.*);

  always @(posedge clk) if (reset_n) begin
    if (read && !write && !waitrequest) accepted_reads++;
    if (write && !waitrequest) accepted_writes++;
    if (readdatavalid) responses++;
    assert (!readdatavalid || (read && !write));
    assert (responses == accepted_reads);
  end

  task automatic tick;
    @(posedge clk); #1;
  endtask

  task automatic transfer(input logic [21:0] addr, input bit wr,
                          input logic [7:0] enables, input logic [63:0] expected);
    @(negedge clk); address = addr; write = wr; read = !wr; byteenable = enables;
    #1; assert (waitrequest && !readdatavalid);
    tick();
    assert (!waitrequest && readdatavalid == !wr);
    if (!wr) assert (readdata == expected);
    tick();
    assert (waitrequest && !readdatavalid);
    @(negedge clk); read = 0; write = 0;
    tick();
  endtask

  initial begin
    tick(); assert (waitrequest && !readdatavalid);
    @(negedge clk); reset_n = 1;
    transfer(22'h200e00, 0, 8'h0f, 0);
    transfer(22'h200e08, 0, 8'hff, 0);
    transfer(22'h200ffc, 0, 8'hff, 0);
    transfer(22'h000008, 0, 8'hff, 0);
    transfer(22'h000000, 0, 8'hff, 64'h43415043584C0001);
    transfer(22'h000000, 0, 8'h0f, 64'h00000000584C0001);
    transfer(22'h000000, 0, 8'hf0, 64'h4341504300000000);
    transfer(22'h000000, 0, 8'h00, 0);
    // Every read-only/reserved write is accepted, without a read response.
    transfer(22'h200e00, 1, 8'hff, 0);
    transfer(22'h200e08, 1, 8'h00, 0);
    transfer(22'h000000, 1, 8'hff, 0);
    transfer(22'h000000, 0, 8'hff, 64'h43415043584C0001);
    for (int i = 0; i < 64; i++) begin
      transfer(22'h200000 + 22'(i*8), 0, 8'hff, 0);
      transfer(22'h200000 + 22'(i*8), 1, 8'hff, 0);
    end
    @(negedge clk); address = 22'h200e00; read = 1;
    repeat (16) tick();
    @(negedge clk); read = 0;
    tick();
    assert (accepted_reads == responses);
    @(negedge clk); write = 1;
    repeat (16) tick();
    @(negedge clk); write = 0;
    tick();
    assert (accepted_writes == 75);
    // Reset cancels an offer that has not reached its acceptance edge.
    @(negedge clk); read = 1;
    tick(); assert (readdatavalid);
    @(negedge clk); reset_n = 0;
    #1; assert (waitrequest && !readdatavalid);
    tick();
    @(negedge clk); read = 0; reset_n = 1;
    tick(); assert (waitrequest && !readdatavalid);
    assert (accepted_reads == responses);
    $display("PASS: bounded PF1 reads/writes, reserved configuration, identity, byte enables, sustained traffic, reset");
    $finish;
  end
endmodule
