`timescale 1ns/1ps
module tb_capcxl_spdm_engine;
  logic clk=0, rst_n=0;
  always #4 clk=~clk;
  logic [21:0] doe_avmm_address=0;
  logic doe_avmm_read=0, doe_avmm_write=0;
  logic [63:0] doe_avmm_writedata=0, doe_avmm_readdata;
  logic [7:0] doe_avmm_byteenable=8'hff;
  logic doe_avmm_readdatavalid, doe_avmm_waitrequest;
  logic [5:0] spdm_derived_key;
  logic spdm_key_valid, spdm_session_established, spdm_error;
  logic [255:0] spdm_session_key;
  logic [63:0] dev_serial_num=64'h0123456789abcdef;
  logic dev_serial_num_valid=1;
  logic [3:0] spdm_state;
  logic [255:0] host_nonce, device_nonce, held_key;
  logic [63:0] word_data;
  integer cycles;
  capcxl_spdm_engine dut(.*);
  task automatic write_word(input logic [21:0] address,input logic [63:0] data);
    @(negedge clk); doe_avmm_write=1; doe_avmm_address=address; doe_avmm_writedata=data;
    do begin @(posedge clk); end while (doe_avmm_waitrequest);
    @(negedge clk); doe_avmm_write=0;
  endtask
  task automatic read_word(output logic [63:0] data);
    @(negedge clk); doe_avmm_read=1; doe_avmm_address=22'h20;
    do begin @(posedge clk); end while (doe_avmm_waitrequest);
    #1;
    if (!doe_avmm_readdatavalid) $fatal(1,"Missing accepted read response");
    data=doe_avmm_readdata;
    @(negedge clk); doe_avmm_read=0;
  endtask
  task automatic command(input logic [7:0] code,input bit nonce_present,input logic [255:0] nonce);
    write_word(22'h18,{48'b0,code,8'h12});
    if (nonce_present) for (int j=0;j<4;j++) write_word(22'h18,nonce[j*64 +: 64]);
    write_word(22'h8,64'h1);
    repeat(3) @(negedge clk);
  endtask
  task automatic reset_engine;
    @(negedge clk); rst_n=0; doe_avmm_read=0; doe_avmm_write=0;
    repeat(3) @(negedge clk); rst_n=1;
    repeat(2) @(negedge clk);
    if (spdm_key_valid || spdm_session_established || spdm_session_key!==0) $fatal(1,"Engine reset");
  endtask
  task automatic negotiate;
    command(8'h84,0,0); command(8'he1,0,0); command(8'he3,0,0);
    if (spdm_state!=6) $fatal(1,"Negotiation state %h",spdm_state);
  endtask
  task automatic challenge;
    // Distinct from KEY_EXCHANGE nonce: catches the original stale-nonce bug.
    command(8'h83,1,~host_nonce);
    read_word(word_data);
    for (int j=0;j<4;j++) begin
      read_word(word_data); device_nonce[j*64 +: 64]=word_data;
    end
    if (spdm_key_valid || spdm_state!=7) $fatal(1,"Premature key after challenge");
  endtask
  initial begin
    for (int session_index=0;session_index<40;session_index++) begin
      reset_engine();
      host_nonce={64'hbaadf00d01234567,64'h9876543210012345,64'(session_index),64'h123456789abcdef0};
      negotiate(); challenge(); command(8'he4,1,host_nonce);
      if (!doe_avmm_waitrequest || spdm_key_valid || dut.doe_data_ready)
        $fatal(1,"Key exchange did not wait for HMAC");
      // Inject a write while waitrequest is high: it must not touch the FIFO.
      @(negedge clk); doe_avmm_write=1; doe_avmm_address=22'h18; doe_avmm_writedata=64'hbad;
      repeat(12) @(negedge clk); doe_avmm_write=0;
      if (spdm_key_valid) $fatal(1,"Key published before hash completion");
      cycles=0;
      while (!spdm_key_valid && cycles<400) begin @(negedge clk); cycles++; end
      if (!spdm_key_valid || !spdm_session_established || spdm_state!=8 || spdm_error)
        $fatal(1,"Key exchange failed");
      if (spdm_derived_key!==spdm_session_key[5:0]) $fatal(1,"Truncation mismatch");
      $display("SPDM_ENGINE_RESULT host=%h nonce=%h key=%h",host_nonce,device_nonce,spdm_session_key);
      held_key=spdm_session_key;
      read_word(word_data);
      if (word_data[15:8]!=8'h64) $fatal(1,"Wrong key exchange response");
      for (int j=0;j<4;j++) begin
        read_word(word_data);
        if (word_data!==device_nonce[j*64 +: 64]) $fatal(1,"Response leaked key or nonce mismatch");
      end
      command(8'he4,1,~host_nonce);
      repeat(20) @(negedge clk);
      if (!spdm_key_valid || spdm_session_key!==held_key) $fatal(1,"Published key changed");
    end
    // Incomplete messages must not reuse prior FIFO payload.
    reset_engine(); negotiate(); command(8'h83,0,0);
    repeat(3) @(negedge clk);
    if (!spdm_error || spdm_key_valid) $fatal(1,"Short challenge accepted");
    reset_engine(); negotiate(); challenge(); command(8'he4,0,0);
    repeat(3) @(negedge clk);
    if (!spdm_error || spdm_key_valid) $fatal(1,"Short key exchange accepted");
    reset_engine(); negotiate(); challenge(); command(8'he4,1,host_nonce);
    repeat(100) @(negedge clk); reset_engine();
    repeat(400) begin @(negedge clk); if (spdm_key_valid) $fatal(1,"Reset result escaped"); end
    // A full 16-word request cannot wrap into a zero count or overwrite word0.
    reset_engine();
    for (int j=0;j<17;j++) write_word(22'h18,64'(j));
    if (dut.doe_wr_count!=16 || dut.doe_wr_fifo[0]!==0 || dut.doe_wr_fifo[15]!==15)
      $fatal(1,"Mailbox overflow corrupted request");
    $display("SPDM_ENGINE_PASS sessions=40 malformed=2 cancelled=1 overflow=1");
    $finish;
  end
  initial begin #2000000; $fatal(1,"Engine timeout"); end
endmodule
