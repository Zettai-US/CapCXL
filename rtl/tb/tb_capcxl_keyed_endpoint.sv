`timescale 1ns/1ps
module tb_capcxl_keyed_endpoint;
  import capcxl_key_transport_pkg::*;
  logic clk=0, rst_n=0, quiesced=1;
  always #2 clk=~clk;
  logic cfg_valid=0,cfg_ready,cfg_done,cfg_error;
  logic [1:0] cfg_command=0,cfg_rights=0;
  logic [63:0] cfg_domain=64'hc101,cfg_base=0,cfg_extent=0,domain,epoch;
  logic [127:0] cfg_key=0;
  logic idle,fault,req_valid=0,req_ready,req_channel=0,rsp_valid,rsp_ready=0,rsp_channel;
  logic [511:0] req_header=0,req_data=0,rsp_header,rsp_data;
  logic [2:0] rsp_status;
  logic mem_valid,mem_ready,mem_write,mem_rsp_valid=0,mem_rsp_ready,mem_error=0;
  logic [63:0] mem_address;
  logic [511:0] mem_wdata,mem_rdata=0;
  int ticks=0,delay=0,memory_ops=0,requests=0,rejected=0;
  bit suppress_memory=0;
  bit stall_memory=0;
  logic [511:0] pending_data;
  localparam logic [127:0] KEY=128'h12345678_abcdef01_00112233_44556605;
  localparam logic [63:0] BASE=64'h4100000000;
  logic [63:0] serial=1;
  capcxl_keyed_endpoint #(.GRANTS(4),.TIMEOUT_CYCLES(128)) dut(.*);
  assign mem_ready=!stall_memory && delay==0 && !mem_rsp_valid && ticks%5>=2;
  always @(posedge clk) begin
    ticks++;
    if(mem_rsp_valid && mem_rsp_ready) mem_rsp_valid<=0;
    if(delay>0) begin
      delay--;
      if(delay==0 && !suppress_memory) begin mem_rsp_valid<=1; mem_rdata<=pending_data; end
    end
    if(mem_valid && mem_ready) begin
      memory_ops++; delay=7;
      pending_data=mem_write ? 512'b0 : {8{mem_address}};
    end
  end
  task automatic manage(input logic [1:0] command,input logic [127:0] key,
                        input logic [63:0] base,extent,input logic [1:0] perms,input bit error_expected=0);
    @(negedge clk);cfg_valid=1;cfg_command=command;cfg_key=key;cfg_base=base;cfg_extent=extent;cfg_rights=perms;
    do @(posedge clk);while(!cfg_ready);
    @(negedge clk);cfg_valid=0;
    assert(cfg_done && cfg_error==error_expected) else $fatal(1,"KEYED_ENDPOINT_MANAGEMENT");
  endtask
  function automatic logic [511:0] packet(input logic [127:0] key,input logic [63:0] addr,
                                          input logic [7:0] op=CKT_READ);
    ckt_request_t r;
    r.domain=domain;r.epoch=epoch;r.txn=serial;serial++;
    r.key=key;r.address=addr;r.op=op;
    return ckt_encode(r);
  endfunction
  task automatic send(input logic [511:0] header,data,input logic [2:0] status,input bit touches=0,input bit channel=0);
    int before_ops=memory_ops;
    ckt_request_t r;
    r=ckt_decode(header);
    @(negedge clk); req_header=header;req_data=data;req_channel=channel;req_valid=1;rsp_ready=0;
    do @(posedge clk);while(!req_ready);
    @(negedge clk);req_valid=0;req_header='1;req_data='1;req_channel=!channel;
    for(int n=0;n<512;n++) begin
      @(negedge clk);
      if(rsp_valid) begin
        assert(rsp_status==status && rsp_header==header && rsp_channel==channel &&
          rsp_data==((status==CKT_OK && r.op==CKT_READ) ? {8{r.address}} : 512'b0) &&
          memory_ops==before_ops+int'(touches))
          else $fatal(1,"KEYED_ENDPOINT_ORACLE: request=%0d status=%0d expected=%0d mem=%0d",requests,rsp_status,status,memory_ops-before_ops);
        repeat(4) begin
          @(negedge clk);
          assert(rsp_valid && rsp_status==status && rsp_header==header && rsp_channel==channel)
            else $fatal(1,"KEYED_ENDPOINT_STABILITY");
        end
        rsp_ready=1;@(negedge clk);rsp_ready=0;
        requests++;if(status!=CKT_OK)rejected++;
        return;
      end
    end
    $fatal(1,"KEYED_ENDPOINT_TIMEOUT");
  endtask
  logic [511:0] h,saved;
  logic [127:0] forged;
  initial begin
    repeat(4) @(negedge clk);rst_n=1;
    manage(CKT_INIT,0,0,0,0);
    manage(CKT_MINT,KEY,BASE,256,3);
    h=packet(KEY,BASE);
    // Independently generated Python Request.encode() vector, byte-exact CKT1.
    assert(h==512'h0000000000000000000000000000c101000000410000000012345678abcdef010011223344556605000000000000000100000000000000010040000131544b43)
      else $fatal(1,"KEYED_CODEC_ORACLE");
    send(h,0,CKT_OK,1);send(h,0,CKT_PROTOCOL);
    // Replay state is per trusted source channel, not an authority predicate.
    send(h,0,CKT_OK,1,1);
    h=packet(KEY,BASE+192,CKT_WRITE);send(h,'1,CKT_OK,1);
    h=packet(KEY,BASE+256);send(h,0,CKT_DENIED);
    h=packet(KEY,BASE-64);send(h,0,CKT_DENIED);
    for(int field=0;field<12;field++) begin
      h=packet(KEY,BASE);
      case(field)
        0:h[31:0]=0;
        1:h[39:32]=2;
        2:h[47:40]=1;
        3:h[63:48]=32;
        4:h[127:64]=0;
        5:h[191:128]=0;
        6:h[319:192]=0;
        7:h[320]=1;
        8:h[372]=1;
        9:h[447:384]=64'hc102;
        10:h[511:448]=1;
        11:h[39:32]=8'hff;
      endcase
      send(h,0,CKT_PROTOCOL);
    end
    h=packet(KEY,BASE);send(h,'1,CKT_PROTOCOL);
    for(int i=0;i<128;i++) begin
      forged=KEY^(128'b1<<i);
      h=packet(forged,BASE);send(h,0,CKT_DENIED);
    end
    h=packet(KEY,BASE);saved=h;
    manage(CKT_MINT,KEY+1,BASE,256,1);
    h=packet(KEY+1,BASE,CKT_WRITE);send(h,'1,CKT_DENIED);
    h=packet(KEY+1,BASE);send(h,0,CKT_OK,1);
    manage(CKT_REVOKE,KEY,0,0,0);
    // Surviving key at old epoch must fail even though key, bounds and rights
    // are valid. This specifically detects the ignore-epoch mutation.
    // Same low 32 bits must not alias through the legacy decoded CEU epoch.
    h=packet(KEY+1,BASE);h[191:128]=epoch+64'h100000000;send(h,0,CKT_PROTOCOL);
    h=packet(KEY+1,BASE);h[191:128]=1;send(h,0,CKT_PROTOCOL);
    h=packet(KEY,BASE);send(h,0,CKT_DENIED);
    h=packet(KEY+1,BASE);send(h,0,CKT_OK,1);
    manage(CKT_MINT,KEY,BASE,256,3,1);
    manage(CKT_MINT,KEY+2,BASE,256,3);
    manage(CKT_MINT,KEY+3,BASE,256,3);
    manage(CKT_MINT,KEY+4,BASE,256,3,1);
    // A backend timeout closes admission. A late completion cannot authorize
    // a later request or permit a fence to mutate the failed domain.
    suppress_memory=1;h=packet(KEY+1,BASE);send(h,0,CKT_PROTOCOL,1);
    assert(fault && !req_ready && !cfg_ready) else $fatal(1,"KEYED_ENDPOINT_FAIL_CLOSED");
    @(negedge clk);mem_rsp_valid=1;mem_rdata='1;
    repeat(8) @(negedge clk);
    assert(fault && !req_ready && !rsp_valid) else $fatal(1,"KEYED_ENDPOINT_LATE_REPLY");
    // Timeout while offering a WRITE must preserve VALID/data until accepted.
    // Even after a protocol-error response, the old write can still commit.
    @(negedge clk);rst_n=0;mem_rsp_valid=0;stall_memory=1;
    repeat(3) @(negedge clk);rst_n=1;cfg_domain=64'hc103;
    manage(CKT_INIT,0,0,0,0);manage(CKT_MINT,KEY,BASE,256,3);
    h=packet(KEY,BASE,CKT_WRITE);send(h,'1,CKT_PROTOCOL);
    repeat(8) begin
      @(negedge clk);
      assert(mem_valid && mem_address==BASE && mem_write && mem_wdata=='1 && fault && !req_ready && !cfg_ready)
        else $fatal(1,"KEYED_ENDPOINT_TIMEOUT_HOLD");
    end
    stall_memory=0;
    do @(posedge clk);while(!mem_ready);
    @(negedge clk);
    assert(!mem_valid) else $fatal(1,"KEYED_ENDPOINT_TIMEOUT_DRAIN");
    mem_rsp_valid=1;mem_rdata='1;
    repeat(8) @(negedge clk);
    assert(!rsp_valid && fault && !req_ready && !cfg_ready) else $fatal(1,"KEYED_ENDPOINT_TIMEOUT_REOPEN");
    // Exhaustion cannot wrap a revocation epoch and revalidate old packets.
    @(negedge clk);rst_n=0;mem_rsp_valid=0;
    repeat(3) @(negedge clk);rst_n=1;cfg_domain=64'hc102;
    manage(CKT_INIT,0,0,0,0);manage(CKT_MINT,KEY,BASE,256,3);
    force dut.epoch=64'hffff_ffff_ffff_ffff;
    manage(CKT_REVOKE,KEY,0,0,0,1);release dut.epoch;
    assert(fault && !req_ready && !cfg_ready) else $fatal(1,"KEYED_ENDPOINT_EPOCH_WRAP");
    $display("KEYED_ENDPOINT_PASS: requests=%0d rejected=%0d memory_ops=%0d key_bit_flips=128 codec_vector=1 malformed_fields=12 replay_channels=2 stale_epoch=1 timeout_late_reply=1 stalled_write_timeout_hold=1 tombstones_capacity=1 epoch_exhaustion=1",requests,rejected,memory_ops);
    $finish;
  end
  initial begin #1000000;$fatal(1,"KEYED_ENDPOINT_GLOBAL_TIMEOUT");end
endmodule
