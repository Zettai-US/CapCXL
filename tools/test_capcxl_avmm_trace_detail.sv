module test_capcxl_avmm_trace_detail;
  logic clk=0, reset_n=0, interface_reset_n=0;
  logic [21:0] address=22'h200104;
  logic read=0, write=0, waitrequest=0, readdatavalid=0;
  logic [7:0] byteenable=8'h0f;
  logic [63:0] writedata=64'h123456789abcdef0;
  wire [511:0] detail;
  capcxl_avmm_trace_detail dut (.*);
  always #5 clk=~clk;
  task tick;
    @(posedge clk); #1;
  endtask
  task check(input logic ok, input string message);
    if (!ok) $fatal(1, "%s", message);
  endtask
  initial begin
    tick(); reset_n=1;
    repeat(4) tick();
    @(negedge clk); interface_reset_n=1; write=1; waitrequest=1;
    repeat(5) tick();
    check(detail[0+:32]==1 && detail[32+:32]==0, "blocked offer must be visible once");
    check(detail[64+:32]==5 && detail[96+:32]==5, "stall cycle counters");
    check(detail[128+:32]=={1'b1,1'b0,byteenable,address}, "offered address and BE");
    check(detail[160+:64]==writedata, "offered write data");
    @(negedge clk); waitrequest=0;
    tick();
    check(detail[0+:32]==1 && detail[32+:32]==1, "blocked offer accepted");
    tick();
    check(detail[0+:32]==2 && detail[32+:32]==2, "back-to-back accepted beats");
    check(detail[256+:64]==writedata, "accepted write data");
    check(detail[384+:64]>=detail[320+:64]+5, "native timestamps include stall");
    @(negedge clk); interface_reset_n=0;
    repeat(3) tick();
    check(detail[0+:32]==2 && detail[32+:32]==2, "interface reset retains history");
    check(detail[488+:16]==1, "interface reset fall recorded");
    check(detail[448+:32]==0, "interface reset aborts active stall");
    @(negedge clk); interface_reset_n=1; write=0; read=1; readdatavalid=1;
    tick();
    check(detail[480+4] && detail[480+5] && detail[480+6], "read event markers");
    @(negedge clk); write=1; waitrequest=1; read=0; readdatavalid=0;
    repeat(2) tick();
    check(detail[0+:32]==3 && detail[96+:32]==5, "second shorter stall does not erase maximum");
    @(negedge clk); reset_n=0;
    tick();
    check(detail[0+:32]==0 && detail[32+:32]==0, "configuration POR clears counters");
    $display("PASS: offered/accepted, held stall, consecutive beats, payload, timestamps, interface reset, read markers, POR");
    $finish;
  end
endmodule
