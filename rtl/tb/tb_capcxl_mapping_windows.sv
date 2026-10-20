`timescale 1ns/1ps
module tb_capcxl_mapping_windows;
  import capcxl_object_pkg::*;
  logic clk=0, rst_n=0, quiesced=0;
  always #1 clk=~clk;
  logic [7:0] address=0, byteenable=8'hff;
  logic read=0, write=0, readdatavalid, idle;
  logic [63:0] writedata=0, readdata;
  logic [1:0] req_valid=0, req_write=0, req_ready, rsp_valid, rsp_allow, rsp_ready=0;
  logic [1:0][51:0] req_address=0, rsp_address;
  capcxl_mapping_windows dut (.*);
  int queries=0, commands=0, denials=0;
  logic [63:0] result;
  logic [127:0] key=128'h123456789abcdef0fedcba9876543210;
  task automatic wr(input int a, input logic [63:0] d);
    @(negedge clk); address=8'(a); writedata=d; write=1;
    @(negedge clk); write=0;
  endtask
  task automatic rd(input int a, output logic [63:0] d);
    @(negedge clk); address=8'(a); read=1;
    @(negedge clk); read=0;
    for(int n=0;n<8 && !readdatavalid;n++) @(negedge clk);
    assert(readdatavalid) else $fatal(1,"WINDOW_CSR read timeout");
    d=readdata;
  endtask
  task automatic stage(input int slot, input logic [127:0] k,
                       input logic [63:0] base, size, input int rights);
    wr('h40,4); wr('h10,64'(slot)); wr('h18,k[63:0]); wr('h20,k[127:64]);
    wr('h28,base); wr('h30,size); wr('h38,64'(rights));
  endtask
  task automatic command(input int op, input bit pass);
    logic [63:0] s, before_seq, after_seq;
    rd('h48,before_seq); wr('h40,64'(op));
    for(int n=0;n<20;n++) begin rd('h48,after_seq); if(after_seq==before_seq+1) break; end
    rd('h08,s);
    assert(after_seq == before_seq+1 && s[0] == !pass)
      else $fatal(1,"WINDOW_COMMAND op=%0d status=%h seq=%0d/%0d",op,s,before_seq,after_seq);
    commands++;
  endtask
  task automatic query(input int c, input logic [51:0] a, input bit wr_op,
                       input bit allow, input logic [51:0] mapped);
    @(negedge clk); req_address[c]=a; req_write[c]=wr_op; req_valid[c]=1;
    do @(posedge clk); while(!req_ready[c]);
    @(negedge clk); req_valid[c]=0;
    for(int n=0;n<80;n++) begin
      if(rsp_valid[c]) begin
        assert(rsp_allow[c]===allow && (!allow || rsp_address[c]===mapped))
          else $fatal(1,"WINDOW_ORACLE c=%0d a=%h allow=%b/%b mapped=%h/%h",c,a,rsp_allow[c],allow,rsp_address[c],mapped);
        repeat(7) begin
          @(negedge clk);
          assert(rsp_valid[c] && rsp_allow[c]===allow && (!allow || rsp_address[c]===mapped))
            else $fatal(1,"WINDOW_STALL unstable response");
        end
        rsp_ready[c]=1;
        @(negedge clk); rsp_ready[c]=0;
        queries++; if(!allow) denials++;
        return;
      end
      @(negedge clk);
    end
    $fatal(1,"WINDOW_TIMEOUT");
  endtask
  initial begin
    repeat(4) @(negedge clk); rst_n=1;
    rd(0,result); assert(result==64'h43415057494e0001) else $fatal(1,"WINDOW_MAGIC");
    // Reset must discard a CSR read in either pipeline stage.
    for(int delay_cycles=0;delay_cycles<2;delay_cycles++) begin
      @(negedge clk); read=1; address=0;
      @(negedge clk); read=0;
      repeat(delay_cycles) @(negedge clk);
      rst_n=0;
      #0.001;
      assert(!readdatavalid) else $fatal(1,"WINDOW_CSR_RESET");
      repeat(2) @(negedge clk); rst_n=1;
      repeat(3) begin
        @(negedge clk);
        assert(!readdatavalid) else $fatal(1,"WINDOW_CSR_RESET stale response");
      end
    end
    // A CSR read accepted on the MINT completion edge sees the old row,
    // even though its response is returned after the new row is installed.
    quiesced=1;
    stage(0,key,0,4096,3); wr('h40,1);
    repeat(3) @(negedge clk);
    assert(dut.command_pending==4) else $fatal(1,"WINDOW_CSR_SNAPSHOT setup");
    address='h50; read=1;
    @(negedge clk); read=0;
    assert(!readdatavalid) else $fatal(1,"WINDOW_CSR_LATENCY");
    @(negedge clk);
    assert(readdatavalid && readdata==0) else $fatal(1,"WINDOW_CSR_SNAPSHOT commit edge");
    rd('h50,result); assert(result==1) else $fatal(1,"WINDOW_CSR_SNAPSHOT new row");
    @(negedge clk); rst_n=0;
    repeat(2) @(negedge clk); rst_n=1; quiesced=0;
    // Reset is fail closed even at addresses with no LAM metadata.
    for(int c=0;c<2;c++) query(c,0,0,0,0);
    quiesced=1;
    // Commands are asynchronous: a write during compare/reduction must not
    // change staging or publish a grant, even on the final completion edge.
    for(int late=0;late<2;late++) begin
      stage(0,key,0,4096,3); wr('h40,1);
      if(late) begin
        repeat(3) @(negedge clk);
        address='h28; writedata=4096; write=1;
        @(negedge clk); write=0;
      end else wr('h28,4096);
      repeat(6) @(negedge clk);
      rd('h08,result);
      assert(result[0] && result[18:3]==0 && idle)
        else $fatal(1,"WINDOW_PENDING_WRITE published interrupted grant");
      rd('h28,result); assert(result==0) else $fatal(1,"WINDOW_PENDING_STAGING");
    end
    for(int s=0;s<16;s++) begin
      stage(s,key+128'(s),64'(s)*4096,4096,3); command(1,1);
      rd('h50,result); assert(result==1) else $fatal(1,"WINDOW_GENERATION");
    end
    // Consecutive CSR responses must retain their address and snapshot. A
    // simultaneous slot write returns the pre-write slot, then the new row.
    wr('h10,0);
    @(negedge clk); address='h10; writedata=1; read=1; write=1;
    @(negedge clk); address='h58; write=0;
    assert(!readdatavalid) else $fatal(1,"WINDOW_CSR_LATENCY consecutive");
    @(negedge clk);
    assert(readdatavalid && readdata==0) else $fatal(1,"WINDOW_CSR_SNAPSHOT slot write");
    address='h50;
    @(negedge clk);
    assert(readdatavalid && readdata==4096) else $fatal(1,"WINDOW_CSR_SNAPSHOT backing");
    address='h68;
    @(negedge clk);
    assert(readdatavalid && readdata==1) else $fatal(1,"WINDOW_CSR_SNAPSHOT generation");
    read=0;
    @(negedge clk);
    assert(readdatavalid && readdata==3) else $fatal(1,"WINDOW_CSR_SNAPSHOT rights");
    @(negedge clk);
    assert(!readdatavalid) else $fatal(1,"WINDOW_CSR_SNAPSHOT duplicate response");
    $display("WINDOW_CSR_PIPELINE_PASS commit_snapshot=1 simultaneous_slot_write=1 consecutive_reads=4 reset_flush=2");
    quiesced=0;
    // Every slot, both interleaving stripes, first/last legal line, one past
    // the extent, and high address bits that must not alias a valid slot.
    for(int s=0;s<16;s++) for(int c=0;c<2;c++) begin
      query(c,(52'(s)<<31)+52'(c)*64,0,1,52'(s)*4096+52'(c)*64);
      query(c,(52'(s)<<31)+3968+52'(c)*64,1,1,52'(s)*4096+3968+52'(c)*64);
      query(c,(52'(s)<<31)+4096+52'(c)*64,0,0,0);
      query(c,(52'(s)<<31)+(52'd1<<35)+52'(c)*64,0,0,0);
      query(c,(52'(s)<<31)+1,0,0,0);
    end
    quiesced=1;
    // All 128 key bits participate in the management authority check.
    for(int bitnum=0;bitnum<128;bitnum++) begin
      stage(0,key^(128'd1<<bitnum),0,4096,3); command(3,0);
    end
    stage(0,key,0,4096,3); command(3,1); command(2,1);
    quiesced=0; query(0,0,0,0,0); query(1,64,1,0,0);
    quiesced=1;
    stage(0,key+1,0,4096,3); command(1,0); // duplicate live key
    stage(0,key+128'h1000,4096,4096,1); command(1,1);
    rd('h50,result); assert(result==2) else $fatal(1,"WINDOW_REUSE_GENERATION");
    stage(0,key,0,4096,3); command(2,0); // stale key must not revoke new grant
    quiesced=0;
    query(0,0,0,1,4096); query(1,64,1,0,0);
    // No non-quiesced mutation; rejected partial writes cannot reuse staging.
    wr('h10,1); rd('h08,result); assert(result[0]) else $fatal(1,"WINDOW_QUIESCE");
    quiesced=1;
    stage(0,key+128'h1000,0,4096,3); command(2,1);
    stage(0,key,0,4096,3); byteenable=8'h0f; wr('h28,4096); byteenable=8'hff;
    command(1,0);
    stage(0,key,0,4096,3); wr('h38,4); command(1,0);
    stage(0,key,1,4096,3); command(1,0);
    stage(0,key,0,4097,3); command(1,0);
    stage(0,key,0,0,3); command(1,0);
    stage(0,key,0,64'h80001000,3); command(1,0);
    stage(0,key,64'hfffffffffffff000,4096,3); command(1,0);
    stage(0,key,OBJECT_PAYLOAD_BYTES,4096,3); command(1,0);
    stage(0,key,OBJECT_PAYLOAD_BYTES-4096,4096,3); command(1,1);
    quiesced=0;
    query(0,3968,1,1,52'(OBJECT_PAYLOAD_BYTES)-128);
    query(1,4032,0,1,52'(OBJECT_PAYLOAD_BYTES)-64);
    // A held response is still owned: even a falsely asserted quiesced pin
    // cannot let management revoke beneath it.
    @(negedge clk); req_valid[0]=1; req_address[0]=0; req_write[0]=0;
    do @(posedge clk); while(!req_ready[0]);
    @(negedge clk); req_valid[0]=0;
    wait(rsp_valid[0]); @(negedge clk); quiesced=1;
    wr('h40,2); rd('h08,result);
    assert(result[0] && rsp_valid[0] && rsp_allow[0]) else $fatal(1,"WINDOW_EARLY_REVOKE");
    @(negedge clk); rst_n=0;
    repeat(3) @(negedge clk);
    assert(rsp_valid==0 && !req_ready) else $fatal(1,"WINDOW_RESET_RESPONSE");
    rst_n=1; quiesced=0;
    for(int s=0;s<16;s++) query(s%2,52'(s)<<31,0,0,0);
    quiesced=1;
    stage(0,key,0,4096,3); wr('h40,1);
    @(negedge clk); rst_n=0;
    repeat(3) @(negedge clk); rst_n=1; quiesced=0;
    query(0,0,0,0,0);
    rd('h48,result); assert(result==0) else $fatal(1,"WINDOW_PENDING_RESET sequence survived reset");
    // Inject unreachable-in-a-short-run counter values to check full 64-bit
    // increment and saturation. These are TB injections, not hardware CSRs.
    // The Verilator backend cannot force this unpacked element; VCS enforces
    // always_ff's single writer and requires force/release for the injection.
    @(negedge clk);
`ifdef VERILATOR
    dut.generation[0]=64'h00000000ffffffff;
    @(negedge clk);
`else
    force dut.generation[0]=64'h00000000ffffffff;
    @(negedge clk); release dut.generation[0];
`endif
    quiesced=1;
    stage(0,key,0,4096,3); command(1,1);
    rd('h50,result); assert(result==64'h0000000100000000)
      else $fatal(1,"WINDOW_GENERATION_CARRY");
    quiesced=0; query(0,0,0,1,0); query(1,64,1,1,64); quiesced=1;
    command(2,1);
    @(negedge clk);
`ifdef VERILATOR
    dut.generation[0]=64'hffffffffffffffff;
    @(negedge clk);
`else
    force dut.generation[0]=64'hffffffffffffffff;
    @(negedge clk); release dut.generation[0];
`endif
    stage(0,key+128'd1,0,4096,3); command(1,0);
    quiesced=0; query(0,0,0,0,0);
    $display("MAPPING_WINDOWS_PASS queries=%0d denials=%0d commands=%0d key_bit_flips=128 reset_cancels_held_response=1 pending_write_abort=2 reset_cancels_command=1 generation_64bit_carry_and_saturation=1",queries,denials,commands);
    $finish;
  end
  initial begin #200000; $fatal(1,"WINDOW_GLOBAL_TIMEOUT"); end
endmodule
