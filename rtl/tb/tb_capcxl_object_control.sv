`timescale 1ns/1ps
// Temporal acceptance checks for the registered global admission hold.
// These model privileged commands and stripe completions, not DDR latency.
module tb_capcxl_object_control;
  import capcxl_object_pkg::*;
  logic clk=0, rst_n=0, quiesced=0, read=0, write=0;
  logic [7:0] address=0, byteenable='1;
  logic [63:0] writedata=0, readdata;
  logic readdatavalid, admission_hold;
  logic [1:0] cfg_valid, cfg_ready=3, cfg_done=0, cfg_error=0, armed=0, fault=0;
  logic [2:0] cfg_command;
  logic [24:0] cfg_object;
  logic [127:0] cfg_record;
  logic [1:0][127:0] cfg_readback='0;
  capcxl_object_csr dut(.*,
    .lookups('0), .hits('0), .misses('0), .fills('0), .denied('0), .invalidations('0));
  always #2 clk=~clk;

  task automatic step;
    @(negedge clk);
  endtask
  task automatic reset_control;
    rst_n=0; armed=0; fault=0; cfg_done=0; cfg_error=0;
    cfg_ready=3; cfg_readback=0; quiesced=0; write=0; read=0;
    repeat(3) step();
    assert(admission_hold && cfg_valid==0) else $fatal(1,"Reset must hold admission");
    rst_n=1; repeat(2) step();
    assert(admission_hold) else $fatal(1,"Unarmed engines opened admission");
    armed=3; repeat(2) step();
    assert(!admission_hold) else $fatal(1,"Ready idle engines never opened admission");
  endtask
  task automatic command(input logic [2:0] operation);
    quiesced=1; address=8'h48; writedata={61'b0,operation}; write=1;
    step(); write=0;
    assert(cfg_valid==3 && admission_hold && dut.busy)
      else $fatal(1,"Command acceptance must close admission on the same edge");
  endtask

  // No busy cycle may expose open ingress, including the first command edge.
  always @(negedge clk) if(rst_n && dut.busy)
    assert(admission_hold) else $fatal(1,"Busy management exposed an admission gap");

  initial begin
    reset_control();
    // A stale/unqualified command must not start either engine.
    address=8'h48; writedata=OBJ_INVALIDATE; write=1;
    step(); write=0;
    assert(cfg_valid==0 && !dut.busy && dut.error_q)
      else $fatal(1,"Unqualified management command accepted");
    command(OBJ_INVALIDATE);
    quiesced=0; // Model software resuming too early after command acceptance.
    cfg_ready=1; step();
    assert(cfg_valid==2 && admission_hold) else $fatal(1,"Second stripe was not held");
    cfg_ready=3; step();
    repeat(7) begin step(); assert(admission_hold) else $fatal(1,"Early resume opened busy path"); end
    cfg_done=1; step(); cfg_done=0; repeat(3) step();
    assert(admission_hold && dut.busy) else $fatal(1,"One replica completed the pair");
    cfg_done=2; step(); cfg_done=0;
    assert(!dut.busy && admission_hold && dut.sequence_q==1)
      else $fatal(1,"Completion/release ordering changed");
    step(); assert(!admission_hold) else $fatal(1,"Verified pair failed to release");

    // Mismatching readback must retain the hold across the busy -> idle edge.
    cfg_readback[0]=128'h1234; cfg_readback[1]=128'h5678;
    command(OBJ_READ); step(); cfg_done=3; step(); cfg_done=0;
    assert(dut.replica_fault && admission_hold) else $fatal(1,"Replica mismatch leaked admission");
    repeat(6) begin step(); assert(admission_hold) else $fatal(1,"Replica fault was not sticky"); end
    address=8'h48; writedata=OBJ_INVALIDATE; write=1; step(); write=0;
    assert(cfg_valid==0 && admission_hold) else $fatal(1,"Faulted mailbox accepted a new command");

    reset_control();
    fault=1; step();
    assert(admission_hold) else $fatal(1,"Runtime fault did not close registered ingress");
    repeat(4) begin step(); assert(admission_hold) else $fatal(1,"Faulted stripe opened ingress"); end
    reset_control();
    armed=1; step(); assert(admission_hold) else $fatal(1,"Loss of one armed replica was ignored");
    $display("tb_capcxl_object_control: PASS same-edge hold, staggered completion, early resume, mismatch, fault and reset");
    $finish;
  end
  initial begin #100000; $fatal(1,"Object-control test watchdog"); end
endmodule
