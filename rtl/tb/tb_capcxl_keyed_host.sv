`timescale 1ns/1ps
module tb_capcxl_keyed_host;
  import capcxl_key_transport_pkg::*;
  logic clk=0,rst_n=0,freeze=1,fence_ack,idle,fault,cfg_valid=0,cfg_ready;
  always #2 clk=~clk;
  logic [63:0] cfg_domain=1,cfg_epoch=1,domain,epoch;
  logic cpu_valid=0,cpu_ready,cpu_write=0,cpu_lam_u57=1,cpu_rsp_valid,cpu_rsp_ready=0;
  logic [15:0] cpu_id=7,cpu_rsp_id;
  logic [63:0] cpu_va=64'h6a00123400000080;
  logic [127:0] cpu_key=128'h01234567_abcdef00_76543210_00000005;
  logic [511:0] cpu_wdata='1,cpu_rdata;
  logic [2:0] cpu_status;
  logic xlate_valid,xlate_ready=0,xlate_write,xlate_rsp_valid=0,xlate_rsp_ready,xlate_error=0;
  logic [63:0] xlate_va,xlate_id,xlate_rsp_id=0,xlate_pa=64'h4100000080;
  logic tx_valid,tx_ready=0,rx_valid=0,rx_ready;
  logic [511:0] tx_header,tx_data,rx_header=0,rx_data='1;
  logic [2:0] rx_status=0;
  int cases=0;
  logic [511:0] saved;
  logic [63:0] saved_txn;
  capcxl_keyed_host #(.TIMEOUT_CYCLES(64)) dut(.*);
  task automatic reset_host;
    @(negedge clk);rst_n=0;freeze=1;cfg_valid=0;cpu_valid=0;cpu_rsp_ready=0;
    xlate_ready=0;xlate_rsp_valid=0;tx_ready=0;rx_valid=0;xlate_error=0;rx_status=0;
    repeat(3) @(negedge clk);rst_n=1;
    @(negedge clk);cfg_valid=1;
    @(negedge clk);cfg_valid=0;freeze=0;
  endtask
  task automatic issue;
    @(negedge clk);cpu_valid=1;
    do @(posedge clk);while(!cpu_ready);
    @(negedge clk);cpu_valid=0;
    assert(xlate_valid && xlate_va==64'h123400000080)
      else $fatal(1,"KEYED_HOST_TRANSLATION");
    saved_txn=xlate_id;
    repeat(3) @(negedge clk);
    xlate_ready=1;@(negedge clk);xlate_ready=0;
  endtask
  task automatic translate(input bit wrong_id=0);
    repeat(3) @(negedge clk);
    xlate_rsp_valid=1;xlate_rsp_id=saved_txn+64'(wrong_id);
    @(negedge clk);xlate_rsp_valid=0;
  endtask
  task automatic send_packet;
    assert(tx_valid && tx_data==0) else $fatal(1,"KEYED_HOST_TX");
    saved=tx_header;
    assert(saved[319:192]==cpu_key && saved[383:320]==xlate_pa)
      else $fatal(1,"KEYED_HOST_CAPTURE");
    repeat(4) begin @(negedge clk);assert(tx_valid && tx_header==saved) else $fatal(1,"KEYED_HOST_STALL");end
    tx_ready=1;@(negedge clk);tx_ready=0;
  endtask
  task automatic receive_cpu(input logic [2:0] status,input bit locked);
    for(int i=0;i<160;i++) begin
      @(negedge clk);
      if(cpu_rsp_valid) begin
        assert(cpu_rsp_id==cpu_id && cpu_status==status && fault==locked &&
          cpu_rdata==(status==CKT_OK ? rx_data : 512'b0))
          else $fatal(1,"KEYED_HOST_ORACLE: case=%0d status=%0d expected=%0d fault=%b",cases,cpu_status,status,fault);
        freeze=1;
        repeat(4) begin
          @(negedge clk);
          assert(!fence_ack && cpu_rsp_valid && cpu_rdata==(status==CKT_OK ? rx_data : 512'b0))
            else $fatal(1,"KEYED_HOST_RESPONSE_DRAIN");
        end
        cpu_rsp_ready=1;@(negedge clk);cpu_rsp_ready=0;
        assert(fence_ack==!locked) else $fatal(1,"KEYED_HOST_ACK_FAULT");
        cases++;return;
      end
    end
    $fatal(1,"KEYED_HOST_TIMEOUT");
  endtask
  initial begin
    // Wrong echoed transaction, key, PA, epoch, operation and domain must all
    // fail before arbitrary attacker-supplied response bytes reach the CPU.
    for(int field=0;field<6;field++) begin
      reset_host();issue();translate();send_packet();
      rx_header=saved;
      case(field)
        0:rx_header[64]=~rx_header[64];
        1:rx_header[255]=~rx_header[255];
        2:rx_header[326]=~rx_header[326];
        3:rx_header[128]=~rx_header[128];
        4:rx_header[32]=~rx_header[32];
        5:rx_header[384]=~rx_header[384];
      endcase
      rx_valid=1;@(negedge clk);rx_valid=0;
      receive_cpu(CKT_PROTOCOL,1);
    end
    reset_host();issue();translate(1);receive_cpu(CKT_PROTOCOL,1);
    reset_host();issue();receive_cpu(CKT_PROTOCOL,1);
    // Late translation after timeout must never create a transport request.
    xlate_rsp_valid=1;xlate_rsp_id=saved_txn;
    repeat(8) begin @(negedge clk);assert(!tx_valid && !cpu_ready) else $fatal(1,"KEYED_HOST_LATE_TRANSLATION");end
    xlate_rsp_valid=0;
    reset_host();issue();translate();send_packet();receive_cpu(CKT_PROTOCOL,1);
    rx_valid=1;rx_header=saved;
    repeat(8) begin @(negedge clk);assert(!cpu_rsp_valid && !cpu_ready) else $fatal(1,"KEYED_HOST_LATE_RESPONSE");end
    reset_host();issue();translate();send_packet();rx_header=saved;rx_valid=1;rx_status=CKT_DENIED;
    @(negedge clk);rx_valid=0;receive_cpu(CKT_DENIED,0);
    reset_host();issue();translate();send_packet();rx_header=saved;rx_valid=1;rx_status=CKT_OK;
    @(negedge clk);rx_valid=0;receive_cpu(CKT_OK,0);
    reset_host();
    force dut.next_txn=64'hffff_ffff_ffff_ffff;
    @(negedge clk);cpu_valid=1;
    do @(posedge clk);while(!cpu_ready);
    @(negedge clk);cpu_valid=0;release dut.next_txn;
    receive_cpu(CKT_PROTOCOL,1);
    assert(!tx_valid && !xlate_valid) else $fatal(1,"KEYED_HOST_TXN_WRAP");
    // Timeout must close CPU admission WITHOUT withdrawing an offered request.
    // A ready/valid receiver may already be relying on VALID/payload stability.
    reset_host();
    @(negedge clk);cpu_valid=1;
    do @(posedge clk);while(!cpu_ready);
    @(negedge clk);cpu_valid=0;saved_txn=xlate_id;
    receive_cpu(CKT_PROTOCOL,1);
    repeat(8) begin
      @(negedge clk);
      assert(xlate_valid && xlate_id==saved_txn && xlate_va==64'h123400000080)
        else $fatal(1,"KEYED_HOST_TIMEOUT_HOLD: translation request withdrawn");
    end
    xlate_ready=1;@(negedge clk);xlate_ready=0;
    assert(!xlate_valid) else $fatal(1,"KEYED_HOST_TIMEOUT_DRAIN");
    xlate_rsp_valid=1;xlate_rsp_id=saved_txn;
    repeat(4) begin @(negedge clk);assert(!tx_valid && !cpu_ready && !cpu_rsp_valid && !fence_ack)
      else $fatal(1,"KEYED_HOST_TIMEOUT_REOPEN");end
    reset_host();issue();translate();saved=tx_header;
    receive_cpu(CKT_PROTOCOL,1);
    repeat(8) begin
      @(negedge clk);
      assert(tx_valid && tx_header==saved && tx_data==0)
        else $fatal(1,"KEYED_HOST_TIMEOUT_HOLD: link request withdrawn");
    end
    tx_ready=1;@(negedge clk);tx_ready=0;
    assert(!tx_valid) else $fatal(1,"KEYED_HOST_TIMEOUT_DRAIN");
    rx_valid=1;rx_header=saved;rx_status=CKT_OK;
    repeat(4) begin @(negedge clk);assert(!cpu_ready && !cpu_rsp_valid && !fence_ack)
      else $fatal(1,"KEYED_HOST_TIMEOUT_REOPEN");end
    // Completion at the exact timeout edge is consumed but cannot beat timeout.
    reset_host();issue();translate();send_packet();
    do @(negedge clk);while(dut.timer!=63);
    rx_valid=1;rx_header=saved;rx_status=CKT_OK;
    @(negedge clk);rx_valid=0;receive_cpu(CKT_PROTOCOL,1);
    assert(cases==15) else $fatal(1,"KEYED_HOST_COVERAGE");
    $display("KEYED_HOST_PASS: cases=%0d full_reply_binding_fields=6 wrong_translation_id=1 translation_timeout=1 link_timeout=1 late_completions=4 response_drain=1 txn_exhaustion=1 stalled_valid_timeout_hold=2 timeout_collision=1",cases);
    $finish;
  end
  initial begin #1000000;$fatal(1,"KEYED_HOST_GLOBAL_TIMEOUT");end
endmodule
