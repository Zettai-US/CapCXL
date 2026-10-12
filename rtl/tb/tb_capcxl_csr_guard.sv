`timescale 1ns/1ps
module tb_capcxl_csr_guard;
  logic clk=0, rst_n=0, s_read=0, s_write=0;
  logic s_waitrequest, s_readdatavalid, m_read, m_write, fault;
  logic [63:0] s_readdata, m_readdata=64'h1234;
  logic m_waitrequest=0, m_readdatavalid=0, m_fault=0;
  int accepted=0, completed=0;
  always #5 clk=~clk;
  capcxl_csr_guard #(.TIMEOUT_CYCLES(4)) dut(.*);
  always @(posedge clk) if (rst_n) begin
    if (s_read && !s_waitrequest) accepted++;
    if (s_readdatavalid) begin
      completed++;
      if (completed>accepted) $fatal(1,"duplicate/unowned completion");
    end
  end
  task automatic reset;
    @(negedge clk); rst_n=0; s_read=0; s_write=0; m_waitrequest=0;
    m_readdatavalid=0; m_fault=0;
    repeat(4) @(negedge clk); rst_n=1;
    repeat(6) @(negedge clk);
  endtask
  task automatic finish_case(input logic [63:0] expected);
    if (!s_readdatavalid || s_readdata!==expected) $fatal(1,"missing or wrong boundary response");
    @(negedge clk); s_read=0; m_readdatavalid=0;
    repeat(5) @(negedge clk);
    if (accepted!=completed) $fatal(1,"lost completion");
  endtask
  initial begin
    reset();
    // Read acceptance coincides exactly with watchdog expiry. It must still
    // get one completion even though the master drops read after acceptance.
    s_read=1; m_waitrequest=1;
    repeat(3) @(negedge clk);
    m_waitrequest=0;
    @(posedge clk); #1;
    finish_case('1);
    if (!fault) $fatal(1,"boundary timeout not latched");
    reset();
    // A pre-existing mailbox fault and a fresh accepted read on the same edge.
    s_read=1; m_fault=1;
    @(posedge clk); #1;
    finish_case('1);
    reset();
    // Response on the final allowed edge wins over the watchdog, without a
    // duplicate error pulse after the successful response.
    s_read=1;
    @(negedge clk); s_read=0;
    repeat(2) @(negedge clk);
    m_readdatavalid=1;
    if (!s_readdatavalid) #1;
    finish_case(64'h1234);
    if (fault) $fatal(1,"on-time response incorrectly timed out");
    reset();
    s_read=1;
    @(negedge clk); s_read=0; m_fault=1; m_readdatavalid=1; m_readdata='1;
    #1; finish_case('1);
    $display("CSR_GUARD_PASS: %0d accepted reads, %0d unique completions",accepted,completed);
    $finish;
  end
  initial begin #10000; $fatal(1,"guard test deadlock"); end
endmodule
