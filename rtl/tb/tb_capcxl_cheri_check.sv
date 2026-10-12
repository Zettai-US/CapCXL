`timescale 1ns/1ps
module tb_capcxl_cheri_check;
  logic clk = 0;
  always #5 clk <= ~clk;
  logic rst_n = 0, req_valid = 0, req_ready;
  logic [63:0] req_addr = 64'h1000;
  logic [31:0] req_bytes = 4;
  logic [2:0] req_access = 3'b001;
  logic cap_tag = 1, cap_sealed = 0;
  logic [63:0] cap_base = 64'h1000;
  logic [64:0] cap_top = 65'h2000;
  logic [2:0] cap_perms = 3'b011;
  logic [31:0] cap_epoch = 7, current_epoch = 7;
  logic rsp_valid, rsp_ready = 1, rsp_fault;
  logic [63:0] rsp_addr;
  logic [3:0] rsp_reason;
  int checks = 0;
  capcxl_cheri_check dut (.*);

  task automatic check(input logic [3:0] expected);
    @(negedge clk);
    req_valid = 1;
    @(posedge clk);
    #1;
    assert (rsp_valid && rsp_reason == expected && rsp_fault == (expected != 0))
      else $fatal(1, "reason expected=%d got=%d", expected, rsp_reason);
    assert (rsp_addr == (expected == 0 ? req_addr : 64'b0))
      else $fatal(1, "forwarding address");
    checks++;
    @(negedge clk);
    req_valid = 0;
    @(posedge clk);
    #1;
  endtask

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    check(0);
    cap_tag = 0; check(1); cap_tag = 1;
    cap_sealed = 1; check(2); cap_sealed = 0;
    current_epoch = 8; check(3); current_epoch = 7;
    req_access = 3'b101; check(4);
    req_access = 0; check(4); req_access = 1;
    req_addr = 64'hfff; check(5);
    req_addr = 64'h2000; check(5);
    req_addr = 64'h1fff; req_bytes = 2; check(5);
    req_bytes = 1; check(0);
    req_bytes = 0; check(5);
    req_addr = 64'h1000; req_bytes = 4;
    cap_top = 65'h1000; check(5);
    cap_top = {1'b1, 64'b1}; check(5);
    cap_top = {1'b1, 64'b0}; cap_base = 0;
    req_addr = 64'hffffffffffffffff; req_bytes = 1; check(0);
    req_bytes = 2; check(5);

    // A response cannot be overwritten while its downstream is blocked.
    rsp_ready = 0;
    req_addr = 64'h1000; req_bytes = 4;
    @(negedge clk); req_valid = 1;
    @(posedge clk); #1;
    assert (rsp_valid && !rsp_fault && !req_ready) else $fatal(1, "stall setup");
    @(negedge clk); req_addr = 64'h2000; cap_tag = 0;
    repeat (4) begin
      @(posedge clk); #1;
      assert (rsp_valid && !rsp_fault && rsp_addr == 64'h1000 && !req_ready)
        else $fatal(1, "unstable blocked response");
    end
    @(negedge clk); rsp_ready = 1;
    @(posedge clk); #1;
    assert (rsp_valid && rsp_fault && rsp_reason == 1 && rsp_addr == 0)
      else $fatal(1, "back-to-back replacement");
    @(negedge clk); req_valid = 0; rst_n = 0;
    #1;
    assert (!rsp_valid) else $fatal(1, "reset held response");
    $display("PASS: %0d capability cases, backpressure, replacement and reset", checks);
    $finish;
  end
  initial begin
    #10000;
    $fatal(1, "test timeout");
  end
endmodule
