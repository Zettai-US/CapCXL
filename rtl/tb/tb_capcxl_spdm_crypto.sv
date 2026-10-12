`timescale 1ns/1ps
module tb_capcxl_spdm_crypto;
  logic clk=0, rst_n=0;
  always #4 clk=~clk;
  logic start=0, busy, done, error;
  logic [255:0] key=0, digest, expected, vector_key;
  logic [511:0] message=0, vector_message;
  logic [6:0] message_bytes=0;
  integer fd, rc, length_bytes, vectors=0, cycles;
  string vector_path;
  capcxl_hmac_sha256 dut(.*);

  initial begin
    if (!$value$plusargs("VECTORS=%s",vector_path)) $fatal(1,"Missing vectors");
    fd=$fopen(vector_path,"r");
    if (!fd) $fatal(1,"Cannot open vectors");
    repeat(3) @(negedge clk);
    rst_n=1;
    while (!$feof(fd)) begin
      rc=$fscanf(fd,"%h %h %d %h\n",vector_key,vector_message,length_bytes,expected);
      if (rc!=4) $fatal(1,"Malformed vector %0d",vectors);
      @(negedge clk);
      key=vector_key; message=vector_message; message_bytes=7'(length_bytes); start=1;
      @(negedge clk); start=0;
      if (!busy || done || error) $fatal(1,"HMAC did not accept start");
      // Caller inputs and a second start while busy must not corrupt the job.
      key=~key; message=~message; message_bytes=127;
      repeat(5) @(negedge clk);
      start=1; @(negedge clk); start=0;
      cycles=0;
      while (!done && cycles<400) begin @(negedge clk); cycles++; end
      if (!done || busy || error || digest!==expected)
        $fatal(1,"HMAC vector %0d len=%0d got=%h expected=%h",vectors,length_bytes,digest,expected);
      @(negedge clk);
      if (done || digest!==expected) $fatal(1,"HMAC completion is not a pulse/stable result");
      vectors++;
    end
    $fclose(fd);
    // Reject out-of-range lengths without publishing a result.
    message_bytes=65; start=1; @(negedge clk); start=0;
    if (!error || busy || done || digest!==expected) $fatal(1,"Invalid length accepted");
    @(negedge clk);
    // Reset at several points spanning inner and outer hashing.
    for (int delay_cycles=1;delay_cycles<340;delay_cycles+=29) begin
      message_bytes=64; start=1; @(negedge clk); start=0;
      repeat(delay_cycles) @(negedge clk);
      rst_n=0; #1;
      if (busy || done || error || digest!==0) $fatal(1,"Reset did not cancel HMAC");
      repeat(2) @(negedge clk); rst_n=1;
      repeat(350) begin @(negedge clk); if (done) $fatal(1,"Cancelled result escaped"); end
    end
    $display("SPDM_HMAC_PASS vectors=%0d reset_positions=12",vectors);
    $finish;
  end
  initial begin #2000000; $fatal(1,"HMAC timeout"); end
endmodule
