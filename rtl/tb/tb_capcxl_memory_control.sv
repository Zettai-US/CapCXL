`timescale 1ns/1ps
module tb_capcxl_memory_control;
`ifndef CAPCXL_TEST_CAPACITY_BITS
`define CAPCXL_TEST_CAPACITY_BITS 32
`endif
  localparam logic [63:0] CAPACITY = 64'd1 << `CAPCXL_TEST_CAPACITY_BITS;
  logic clk=0, rst_n=0;
  always #5 clk=~clk;
  logic [21:0] addr=0;
  logic rd=0,wr=0;
  logic [63:0] wd=0, data;
  logic [7:0] be=0;
  logic waitreq, valid, ready=0, idle=1, pause_mem, enable_mem;
  logic [63:0] base, size;
  logic [255:0] cap;
  logic [95:0] sideband;
  logic ceu_rd,ceu_wr,sat_wr;
  int sat_writes=0;
  capcxl_cafu_avmm_router #(.NATIVE_MEMORY(1), .MEMORY_BYTES(CAPACITY)) dut (
    .clk,.rst_n,.memory_ready(ready),.memory_idle(idle),
    .memory_status(10'b0),.cafu_trace(64'b0),
    .memory_pause(pause_mem),.memory_hdm_enable(enable_mem),
    .memory_base(base),.memory_size(size),.memory_cap(cap),
    .cafu2ip_csr0_cfg_if(sideband),.ip2cafu_csr0_cfg_if(7'b0),
    .ip_address(addr),.ip_read(rd),.ip_write(wr),.ip_writedata(wd),.ip_byteenable(be),
    .ip_waitrequest(waitreq),.ip_readdata(data),.ip_readdatavalid(valid),
    .ceu_address(),.ceu_read(ceu_rd),.ceu_write(ceu_wr),.ceu_writedata(),.ceu_byteenable(),
    .ceu_readdata(64'hbad),.ceu_readdatavalid(1'b0),.ceu_waitrequest(1'b0),
    .sat_address(),.sat_read(),.sat_write(sat_wr),.sat_writedata(),
    .sat_readdata(64'b0),.sat_readdatavalid(1'b0),.sat_waitrequest(1'b0)
  );
  always @(posedge clk) if(sat_wr) sat_writes++;
  task automatic write64(input logic [21:0] a,input logic [63:0] d,input logic [7:0] mask=8'hff);
    @(negedge clk); addr=a; wd=d; be=mask; wr=1;
    @(negedge clk); wr=0;
  endtask
  task automatic read64(input logic [21:0] a,input logic [63:0] expected);
    @(negedge clk); addr=a;rd=1;
    #1;
    assert(valid && !waitreq && data===expected)
      else $fatal(1,"Memory CSR %h got %h expected %h valid=%b",a,data,expected,valid);
    @(negedge clk);rd=0;
  endtask
  initial begin
    repeat(3) @(negedge clk); rst_n=1;
    read64(22'hf00,64'h03811e98_00010023);
    read64(22'hf08,64'h00000002_00160000);
    read64(22'hf18,{32'h1,CAPACITY[63:32]});
    assert(!ceu_rd && !ceu_wr && pause_mem && !enable_mem && cap==0)
      else $fatal(1,"Reset must deny authority; DVSEC must not select CEU");
    read64(22'h1c3008,CAPACITY);
    ready=1;
    read64(22'hf18,{32'h3,CAPACITY[63:32]});
    write64(22'h151f10,64'h4100000000);
    write64(22'h151f18,64'h10000000);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1600);
    // Reject absent/oversized capacity, unsupported interleave and DPA skip.
    write64(22'h151f20,0);
    write64(22'h151f18,0);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1a00);
    write64(22'h151f18,CAPACITY*2);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1a00);
    write64(22'h151f18,64'h10000000);
    write64(22'h151f20,64'h1201);
    read64(22'h151f20,64'h1a01);
    write64(22'h151f20,64'h10000000_00000000,8'hf0);
    write64(22'h151f20,64'h1200,8'h0f);
    read64(22'h151f20,64'h10000000_00001a00);
    write64(22'h151f20,0,8'hf0);
    write64(22'h151f10,64'h000fffff_f0000000);
    write64(22'h151f18,64'h20000000);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1a00);
    write64(22'h151f10,64'h4100000000);
    write64(22'h151f18,64'h10000000);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1600);
    write64(22'h151f00,64'h00000002_00000000);
    write64(22'hf08,64'h00000006_00000000,8'hf0);
    assert(enable_mem && base==64'h4100000000 && size==64'h10000000)
      else $fatal(1,"HDM state not connected to real translation outputs");
    write64(22'h151f10,64'h4200000000);
    assert(base==64'h4100000000) else $fatal(1,"Committed base changed");
    write64(22'h151f20,0);
    assert(!enable_mem) else $fatal(1,"Decommit left decoder enabled");
    read64(22'h151f20,64'h1000);
    write64(22'h151f10,64'h4100000001);
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1a00);
    write64(22'h151f10,64'h4100000000);
    read64(22'h151f20,64'h1a00); // Correcting base cannot commit implicitly.
    write64(22'h151f20,64'h1200);
    read64(22'h151f20,64'h1600);
    write64(22'h1c3020,64'h1234);
    write64(22'h1c1000,0);
    assert(sat_writes==1 && cap[63:0]==64'h1234) else $fatal(1,"Paused update lost");
    idle=0;
    write64(22'h1c3020,64'h5678); write64(22'h1c1000,0);
    assert(sat_writes==1 && cap[63:0]==64'h1234) else $fatal(1,"Live grant update was accepted");
    read64(22'h1c3000,64'h1d);
    idle=1; write64(22'h1c3000,64'h4); // Clear error and resume.
    write64(22'h1c3020,64'h5678); write64(22'h1c1000,0);
    assert(sat_writes==1 && cap[63:0]==64'h1234) else $fatal(1,"Unpaused update was accepted");
    write64(22'hf20,64'h00000000_00000041);
    write64(22'hf10,64'h00000001_00000000,8'hf0);
    write64(22'hf08,0,8'hf0); write64(22'hf20,0);
    read64(22'hf08,64'h00000006_00160000);
    read64(22'hf20,64'h00000000_00000041);
    read64(22'hf10,64'h00000001_80000000);
    write64(22'h1c3000,5); // pause and clear the intentional policy error
    write64(22'h151f20,0);
    write64(22'h151f20,64'h1300);
    read64(22'h151f20,64'h1700);
    write64(22'h151f20,0);
    read64(22'h151f20,64'h1700); // LockOnCommit cannot be cleared by software.
    ready=0; #1; assert(!enable_mem) else $fatal(1,"Unready media enabled");
    // Consecutive policy writes: pending forwarding must preserve byte masks
    // and the read-before-new-write ordering of this combinational CSR port.
    @(negedge clk);addr=22'h1c3028;wr=1;be=8'hff;wd=64'h1122334455667788;
    @(posedge clk);#1;assert(cap[127:64]==0) else $fatal(1,"POLICY_COMMIT_STAGE");
    @(negedge clk);rd=1;be=8'h0f;wd=64'haabbccddcafef00d;
    #1;assert(data==64'h1122334455667788) else $fatal(1,"POLICY_PENDING_READ");
    @(posedge clk);#1;assert(cap[127:64]==64'h1122334455667788)
      else $fatal(1,"POLICY_FIRST_COMMIT");
    @(negedge clk);wr=0;
    #1;assert(data==64'h11223344cafef00d) else $fatal(1,"POLICY_BYTE_FORWARD");
    @(posedge clk);#1;assert(cap[127:64]==64'h11223344cafef00d)
      else $fatal(1,"POLICY_BYTE_COMMIT");
    // A just-busy backend must reject an update even if it was idle on the
    // preceding clock. Never qualify writes with a stale registered idle.
    @(negedge clk);rd=0;wr=1;idle=0;be=8'hff;wd='1;
    @(negedge clk);wr=0;
    repeat(2) @(negedge clk);
    assert(cap[127:64]==64'h11223344cafef00d) else $fatal(1,"POLICY_STALE_IDLE");
    // A policy write immediately followed by resume commits before pause
    // clears; the admitted request can only observe the complete new policy.
    idle=1;addr=22'h1c3028;wr=1;wd=64'hdeadbeef;
    @(negedge clk);addr=22'h1c3000;wd=0;
    @(posedge clk);#1;assert(!pause_mem && cap[127:64]==64'hdeadbeef)
      else $fatal(1,"POLICY_RESUME_ORDER");
    @(negedge clk);wr=0;
    write64(22'h1c3000,1);
    @(negedge clk);addr=22'h1c3028;wr=1;wd='1;
    @(negedge clk);wr=0;rst_n=0;
    #1;assert(cap==0 && pause_mem) else $fatal(1,"POLICY_RESET_PENDING");
    repeat(2) @(negedge clk);rst_n=1;
    repeat(3) @(negedge clk);
    assert(cap==0) else $fatal(1,"POLICY_RESET_RESURRECTION");
    $display("MEMORY_CONTROL_PASS: native DVSEC, real HDM outputs, commit validation/locks, drained metadata updates, fail-closed reset; policy_pending_read byte_masks stale_idle resume_order pending_reset");
    $finish;
  end
  initial begin #10000; $fatal(1,"Memory CSR timeout"); end
endmodule
