`timescale 1ns/1ps
module tb_capcxl_auth_batch;
`ifndef AUTH_DEPTH
`define AUTH_DEPTH 4
`endif
  logic clk=0,rst_n=0,pause=0,idle;
  always #2 clk=~clk;
  logic req_valid=0,req_ready;
  logic [63:0] req_addr=0;
  logic [31:0] req_bytes=64,req_ctx=0;
  logic [15:0] req_host=1,req_id=0;
  logic [2:0] req_rights=1;
  logic [575:0] req_payload=0;
  logic query_valid,query_ready,decision_valid,decision_ready,decision_allow;
  logic [63:0] query_addr;
  logic [31:0] query_bytes,query_ctx;
  logic [15:0] query_host;
  logic [2:0] query_rights;
  logic out_valid,out_ready,out_allow;
  logic [63:0] out_addr;
  logic [31:0] out_bytes;
  logic [15:0] out_id;
  logic [575:0] out_payload;
  capcxl_auth_batch #(.DEPTH(`AUTH_DEPTH)) dut(.*);

  // Real pipelined SAT followed by the real decoded-capability checker.
  // This test harness supplies trusted contexts; it is not a board integration.
  typedef enum logic [2:0] {A_IDLE,A_SAT,A_CEU,A_RESULT} astate_t;
  astate_t ast;
  logic sat_ready,sat_valid,sat_deny,ceu_ready,ceu_valid,ceu_fault;
  logic [63:0] sat_addr;
  logic [2:0] sat_rights;
  logic [31:0] saved_bytes,saved_ctx;
  logic saved_hdm;
  logic query_stall=0,output_stall=0;
  logic [15:0] cfg_address=0;
  logic cfg_write=0;
  logic [63:0] cfg_writedata=0;
  bit enabled=1;
  integer cycles=0,accepted=0,completed=0,queries=0,denied=0;
  assign query_ready=ast==A_IDLE && sat_ready && !query_stall;
  assign decision_valid=ast==A_RESULT;
  assign out_ready=!output_stall && (cycles%7!=0) && (cycles%7!=1);
  capcxl_access_control #(.PIPELINE_COMPARE(1),.PIPELINE_CFG_READ(1)) sat(
    .clk,.rst_n,.mem_req_valid(query_valid && ast==A_IDLE && !query_stall),
    .mem_req_ready(sat_ready),.mem_req_addr(query_addr),
    .mem_req_end({1'b0,query_addr}+{33'b0,query_bytes}),
    .mem_req_host_id(query_host),.mem_req_type(query_rights),.mem_req_data(64'b0),
    .mem_out_valid(sat_valid),.mem_out_ready(ast==A_SAT&&ceu_ready),
    .mem_out_addr(sat_addr),.mem_out_type(sat_rights),.mem_out_data(),
    .access_violation(sat_deny),.violation_host_id(),.violation_addr(),
    .cfg_address,.cfg_read(1'b0),.cfg_write,.cfg_writedata,
    .cfg_readdata(),.cfg_readdatavalid(),.cfg_waitrequest(),.violation_irq());
  capcxl_cheri_check ceu(
    .clk,.rst_n,.req_valid(ast==A_SAT&&sat_valid),.req_ready(ceu_ready),
    .req_addr(sat_addr),.req_bytes(saved_bytes),.req_access(sat_rights),
    .cap_tag(saved_ctx!=3),.cap_sealed(saved_ctx==4),.cap_base(64'h4000),
    .cap_top(saved_ctx==2?65'h4060:65'h10000),
    .cap_perms(saved_ctx==5?3'b001:3'b011),
    .cap_epoch(saved_ctx==1?32'd0:32'd1),.current_epoch(32'd1),
    .rsp_valid(ceu_valid),.rsp_ready(ast==A_CEU),.rsp_addr(),
    .rsp_fault(ceu_fault),.rsp_reason());
  always @(posedge clk) begin
    cycles<=cycles+1;
    if(!rst_n)begin ast<=A_IDLE;decision_allow<=0;end
    else case(ast)
      A_IDLE: if(query_valid&&query_ready)begin
        saved_bytes<=query_bytes;saved_ctx<=query_ctx;
        saved_hdm<=query_bytes!=0 && query_addr>=64'h4000 &&
          ({1'b0,query_addr}+{33'b0,query_bytes})<=65'h10000;
        ast<=A_SAT;
      end
      A_SAT: if(sat_deny)begin decision_allow<=0;ast<=A_RESULT;end
        else if(sat_valid&&ceu_ready)ast<=A_CEU;
      A_CEU: if(ceu_valid)begin decision_allow<=!ceu_fault&&saved_hdm;ast<=A_RESULT;end
      A_RESULT: if(decision_ready)ast<=A_IDLE;
      default: ast<=A_IDLE;
    endcase
  end
  typedef struct packed {
    bit allow;logic [15:0] id;logic [63:0] addr;
    logic [31:0] bytes;logic [575:0] payload;
  } expected_t;
  expected_t pending[$],e,got;
  function automatic bit oracle(input logic[63:0] a,input logic[31:0] n,c,
                                input logic[15:0] h,input logic[2:0] r);
    logic [64:0] last;
    bit satok;
    last={1'b0,a}+{33'b0,n};
    satok=enabled && ((a>=64'h4000 && last<=65'h8000) ||
      (a>=64'h8000 && last<=65'h8040) || (a>=64'h8040 && last<=65'h8080));
    return satok && n!=0 && h==1 && r!=0 && (r&3)==r &&
      c!=1 && c!=3 && c!=4 && (c!=5 || (r&1)==r) &&
      a>=64'h4000 && last<=(c==2?65'h4060:65'h10000);
  endfunction
  logic old_out_stall=0,old_query_stall=0;
  logic [688:0] old_output;
  logic [146:0] old_query;
  always @(posedge clk) begin
    if(!rst_n)begin pending.delete();old_out_stall=0;old_query_stall=0;end
    else begin
      if(old_out_stall && (!out_valid ||
          {out_allow,out_id,out_addr,out_bytes,out_payload}!==old_output))$fatal(1,"OUTPUT_CHANGED_UNDER_STALL");
      if(old_query_stall && (!query_valid ||
          {query_addr,query_bytes,query_host,query_ctx,query_rights}!==old_query))$fatal(1,"QUERY_CHANGED_UNDER_STALL");
      old_out_stall=out_valid&&!out_ready;
      old_output={out_allow,out_id,out_addr,out_bytes,out_payload};
      old_query_stall=query_valid&&!query_ready;
      old_query={query_addr,query_bytes,query_host,query_ctx,query_rights};
      if(req_valid&&req_ready)begin
        e.allow=oracle(req_addr,req_bytes,req_ctx,req_host,req_rights);
        e.id=req_id;e.bytes=req_bytes;e.addr=e.allow?req_addr:0;
        e.payload=e.allow?req_payload:'0;pending.push_back(e);accepted++;
      end
      if(query_valid&&query_ready)queries++;
      if(out_valid&&out_ready)begin
        if(pending.size()==0)$fatal(1,"DUPLICATE_OUTPUT");
        e=pending.pop_front();
        got={out_allow,out_id,out_addr,out_bytes,out_payload};
        if(got!==e)$fatal(1,"WRONG_DECISION_OR_OWNER id=%0d expected=%0d got=%0d",out_id,e.allow,out_allow);
        completed++;if(!out_allow)denied++;
      end
      if(pause && req_ready)$fatal(1,"ACCEPT_DURING_PAUSE");
      if(idle && pending.size()!=(req_valid&&req_ready?1:0))$fatal(1,"IDLE_WITH_PENDING_REQUESTS");
    end
  end
  task automatic send(input logic[63:0] a,input logic[31:0] n=64,c=0,
                      input logic[15:0] h=1,input logic[2:0] r=1);
    @(negedge clk);req_valid=1;req_addr=a;req_bytes=n;req_ctx=c;req_host=h;req_rights=r;
    req_id=req_id+1;req_payload={64'h1,496'b0,req_id}; // partial-write mask retained
    do @(posedge clk);while(!req_ready);
    @(negedge clk);req_valid=0;
  endtask
  task automatic drain;
    @(negedge clk);while(!idle)@(negedge clk);
    if(pending.size()!=0)$fatal(1,"LOST_REQUEST");
  endtask
  task automatic cfg(input logic[15:0] a,input logic[63:0] d);
    if(!idle||!pause)$fatal(1,"UNSAFE_POLICY_UPDATE");
    @(negedge clk);cfg_address=a;cfg_writedata=d;cfg_write=1;
    @(negedge clk);cfg_write=0;repeat(7)@(negedge clk);
  endtask
  task automatic grant(input integer entry,input logic[63:0] base,bytes);
    cfg(16'h1008+16'(entry*32),base);cfg(16'h1010+16'(entry*32),bytes);
    cfg(16'h1000+16'(entry*32),{16'd1,16'd0,3'b011,1'b1,28'b0});
  endtask
  integer q0,c0;
  task automatic metric(input string name);
    $display("AUTH_BATCH_METRIC name=%s depth=%0d queries=%0d cycles=%0d",name,`AUTH_DEPTH,queries-q0,cycles-c0);
  endtask
  initial begin
    repeat(4)@(negedge clk);rst_n=1;pause=1;repeat(6)@(negedge clk);
    grant(0,64'h4000,64'h4000);grant(1,64'h8000,64'h40);grant(2,64'h8040,64'h40);pause=0;
    q0=queries;c0=cycles;
    // Dense traffic, without inter-request idle cycles.
    @(negedge clk);req_valid=1;
    for(int i=0;i<64;i++)begin
      req_addr=64'h4000+64'(i*64);req_ctx=0;req_host=1;req_rights=1;req_bytes=64;
      req_id++;req_payload={64'hffff,496'b0,req_id};
      do @(posedge clk);while(!req_ready);
      @(negedge clk);
    end
    req_valid=0;drain();metric("adjacent");
    if(queries-q0!=64/`AUTH_DEPTH)$fatal(1,"DENSE_BATCH_COUNT");
    q0=queries;c0=cycles;
    send(64'h8000);send(64'h8040);drain();metric("grant_boundary_fallback");
    if(queries-q0!=(`AUTH_DEPTH==1?2:3))$fatal(1,"FALLBACK_COUNT");
    // Context, host and rights changes; CEU full-footprint and negative cases.
    send(64'h4000,64,2);send(64'h4040,64,2);send(64'h4080,64,0);
    send(64'h40c0,64,0,2);send(64'h4100,64,0,1,2);send(64'h4140,64,5,1,2);
    for(int i=1;i<=5;i++)send(64'h4000,64,32'(i));
    send(64'hfffffffffffffff0,64);send(64'h4000,0);send(64'h4000,64,0,1,0);
    send(64'h4000,64,0,1,4);drain();
    q0=queries;c0=cycles;
    for(int i=0;i<16;i++)send(64'h4000+64'(i*128));drain();metric("nonadjacent");
    if(queries-q0!=16)$fatal(1,"NONADJACENT_BATCH");
    // A partial-line write still checks the full 64-byte backend footprint.
    send(64'h4000,64,2,1,2);send(64'h4040,64,2,1,2);drain();
    // Deterministic mixed traffic, compared with the independent per-request oracle.
    for(int i=0;i<512;i++)begin
      send(64'h4000+64'((i*17)%260)*64,32'(i%11==0?0:64),
           32'(i%7),16'(i%13==0?2:1),3'(i%5));
    end
    drain();
    // Bounded collector, query backpressure and stalled replay ownership.
    query_stall=1;send(64'h4000);repeat(12)@(negedge clk);
    if(!query_valid||idle)$fatal(1,"COLLECTOR_TIMEOUT");
    output_stall=1;query_stall=0;while(!out_valid)@(negedge clk);
    pause=1;repeat(12)@(negedge clk);
    if(idle)$fatal(1,"PAUSE_LOST_OWNER");
    output_stall=0;drain();
    cfg(16'h1000,0);cfg(16'h1020,0);cfg(16'h1040,0);enabled=0;pause=0;
    send(64'h4000);send(64'h4040);drain();
    // Reset discards pending authorization, including a blocked old decision.
    output_stall=1;send(64'h4000);while(!out_valid)@(negedge clk);
    rst_n=0;repeat(4)@(negedge clk);rst_n=1;output_stall=0;
    repeat(12)@(negedge clk);if(out_valid||!idle)$fatal(1,"STALE_AFTER_RESET");
    send(64'h4000);drain();
    $display("AUTH_BATCH_PASS depth=%0d accepted=%0d completed=%0d reset_discard=1 denied=%0d queries=%0d",`AUTH_DEPTH,accepted,completed,denied,queries);
    if(accepted!=completed+1)$fatal(1,"ACCOUNTING");
    $finish;
  end
  initial begin #1000000;$fatal(1,"GLOBAL_TIMEOUT");end
endmodule
