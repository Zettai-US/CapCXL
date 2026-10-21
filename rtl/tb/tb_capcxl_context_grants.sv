`timescale 1ns/1ps
module tb_capcxl_context_grants;
  import capcxl_key_transport_pkg::*;
  logic clk=0, rst_n=0, freeze=0, backend_fault=0;
  always #2 clk=~clk;
  logic [1:0] fence_ack=0;
  logic [1:0][63:0] ack_domain=0, ack_epoch=0, ack_fence=0;
  logic [63:0] fence_sequence,domain,epoch;
  logic quiesced,fault;
  logic [1:0][63:0] context_id;
  logic cfg_valid=0,cfg_ready,cfg_done,cfg_error,cfg_init=0,cfg_owner=0;
  logic [63:0] cfg_domain=64'hc601,cfg_base=0,cfg_extent=0;
  // Deliberately share low 32 bits: IDs must be compared in full.
  localparam logic [63:0] P0=64'h11111111_00001234, P1=64'h22222222_00001234;
  logic [1:0][63:0] cfg_context_id={P1,P0};
  logic [127:0] cfg_key=0;
  logic [1:0] cfg_rights=0;
  logic [1:0] ctl_valid=0,ctl_ready,ctl_rsp_valid,ctl_rsp_ready=0;
  logic [1:0][1:0] ctl_command=0,ctl_rights=0;
  logic [1:0][127:0] ctl_key=0;
  logic [1:0][63:0] ctl_target=0,ctl_domain=0,ctl_epoch=0,ctl_txn=0,ctl_rsp_txn,ctl_rsp_epoch;
  logic [1:0][2:0] ctl_status;
  logic [1:0] req_valid=0,req_ready,rsp_valid,rsp_ready=0;
  logic [1:0][511:0] req_header=0,req_data=0,rsp_header,rsp_data;
  logic [1:0][2:0] rsp_status;
  logic [1:0] mem_valid,mem_ready,mem_write,mem_rsp_valid=0,mem_rsp_ready,mem_error=0;
  logic [1:0][63:0] mem_address;
  logic [1:0][511:0] mem_wdata,mem_rdata=0;
  logic [511:0] ram[16],pending[2];
  bit [1:0] stall=0,suppress=0;
  int ticks=0,delay[2]='{0,0},ops[2]='{0,0},requests[2]='{0,0},denied[2]='{0,0};
  int controls=0;
  logic [63:0] tx[2]='{1,1},cx[2]='{1,1};
  localparam logic [127:0] KEY=128'h12345678_abcdef01_00112233_44556605;
  localparam logic [63:0] BASE=64'h4100000000;
  capcxl_context_grants #(.OBJECTS(4),.TIMEOUT_CYCLES(256)) dut(.*);
  for(genvar p=0;p<2;p++) begin : g_memory_ready
    assign mem_ready[p]=!stall[p] && delay[p]==0 && !mem_rsp_valid[p] && ticks%5>=2;
  end
  always @(posedge clk) begin
    ticks++;
    for(int p=0;p<2;p++) begin
      if(mem_rsp_valid[p] && mem_rsp_ready[p]) mem_rsp_valid[p]<=0;
      if(delay[p]>0) begin
        delay[p]--;
        if(delay[p]==0 && !suppress[p]) begin mem_rsp_valid[p]<=1;mem_rdata[p]<=pending[p];end
      end
      if(mem_valid[p] && mem_ready[p]) begin
        assert(mem_address[p]>=BASE && mem_address[p]<BASE+1024 && mem_address[p][5:0]==0)
          else $fatal(1,"GRANT_MEMORY_BOUNDS");
        ops[p]++; delay[p]=7+p;
        pending[p]=mem_write[p] ? 512'b0 : ram[int'((mem_address[p]-BASE)>>6)];
        if(mem_write[p]) ram[int'((mem_address[p]-BASE)>>6)]=mem_wdata[p];
      end
    end
  end
  task automatic enter_fence;
    @(negedge clk);freeze=1;fence_ack=0;
    repeat(2) @(negedge clk);
    ack_domain={domain,domain};ack_epoch={epoch,epoch};ack_fence={fence_sequence,fence_sequence};
    fence_ack=3;
    @(negedge clk);
  endtask
  task automatic resume_domain;
    @(negedge clk);freeze=0;fence_ack=0;
    repeat(2) @(negedge clk);
  endtask
  task automatic configure(input bit init,owner,input logic [127:0] key,
      input logic [63:0] base,extent,input logic [1:0] rights,input bit bad=0);
    enter_fence();
    cfg_init=init;cfg_owner=owner;cfg_key=key;cfg_base=base;cfg_extent=extent;cfg_rights=rights;cfg_valid=1;
    do @(posedge clk);while(!cfg_ready);
    @(negedge clk);cfg_valid=0;
    assert(cfg_done && cfg_error==bad) else $fatal(1,"GRANT_CONFIG_ORACLE");
    resume_domain();
  endtask
  function automatic logic [511:0] packet(input int p,input logic [127:0] key,
      input logic [63:0] addr,input bit wr=0);
    ckt_request_t r;
    r.domain=domain;r.epoch=epoch;r.txn=tx[p];tx[p]++;
    r.key=key;r.address=addr;r.op=wr ? CKT_WRITE : CKT_READ;
    return ckt_encode(r);
  endfunction
  task automatic send(input int p,input logic [511:0] header,data,
      input logic [2:0] status,input bit touches=0,input logic [511:0] expected_data=0);
    int before_ops;
    before_ops=ops[p];
    @(negedge clk);req_header[p]=header;req_data[p]=data;req_valid[p]=1;rsp_ready[p]=0;
    do @(posedge clk);while(!req_ready[p]);
    @(negedge clk);req_valid[p]=0;req_header[p]='1;req_data[p]='1;
    for(int n=0;n<700;n++) begin
      @(negedge clk);
      if(rsp_valid[p]) begin
        assert(rsp_status[p]==status && rsp_header[p]==header && rsp_data[p]==expected_data &&
            ops[p]==before_ops+int'(touches))
          else $fatal(1,"GRANT_ACCESS_ORACLE: p=%0d request=%0d status=%0d expected=%0d ops=%0d expected_ops=%0d data=%h expected_data=%h",
            p,requests[p],rsp_status[p],status,ops[p]-before_ops,touches,rsp_data[p],expected_data);
        repeat(4) begin
          @(negedge clk);
          assert(rsp_valid[p] && rsp_status[p]==status && rsp_header[p]==header && rsp_data[p]==expected_data)
            else $fatal(1,"GRANT_RESPONSE_HOLD");
        end
        rsp_ready[p]=1;@(negedge clk);rsp_ready[p]=0;
        requests[p]++;if(status!=CKT_OK)denied[p]++;
        return;
      end
    end
    $fatal(1,"GRANT_ACCESS_TIMEOUT");
  endtask
  task automatic stage_control(input int p,input logic [1:0] command,input logic [127:0] key,
      input logic [63:0] target,input logic [1:0] rights);
    @(negedge clk);
    ctl_command[p]=command;ctl_key[p]=key;ctl_target[p]=target;ctl_rights[p]=rights;
    ctl_domain[p]=domain;ctl_epoch[p]=epoch;ctl_txn[p]=cx[p];cx[p]++;
    ctl_valid[p]=1;
  endtask
  task automatic finish_control(input int p,input logic [2:0] status);
    logic [63:0] saved_txn,reply_epoch;
    saved_txn=ctl_txn[p];
    do @(posedge clk);while(!ctl_ready[p]);
    @(negedge clk);ctl_valid[p]=0;reply_epoch=ctl_rsp_epoch[p];
    assert(ctl_rsp_valid[p] && ctl_status[p]==status && ctl_rsp_txn[p]==saved_txn)
      else $fatal(1,"GRANT_CONTROL_ORACLE: p=%0d cmd=%0d status=%0d expected=%0d",p,ctl_command[p],ctl_status[p],status);
    repeat(3) begin
      @(negedge clk);
      assert(ctl_rsp_valid[p] && ctl_status[p]==status && ctl_rsp_txn[p]==saved_txn && ctl_rsp_epoch[p]==reply_epoch)
        else $fatal(1,"GRANT_CONTROL_HOLD");
    end
    ctl_rsp_ready[p]=1;@(negedge clk);ctl_rsp_ready[p]=0;controls++;
  endtask
  task automatic control(input int p,input logic [1:0] command,input logic [127:0] key,
      input logic [63:0] target,input logic [1:0] rights,input logic [2:0] status=CKT_OK);
    stage_control(p,command,key,target,rights);finish_control(p,status);
  endtask
  logic [511:0] h,old_epoch_packet;
  logic [63:0] old_fence;
  int prior_ops;
  int unsigned random_state=32'h12a75c01;
  function automatic int unsigned random_word;
    random_state^=random_state<<13;random_state^=random_state>>17;random_state^=random_state<<5;
    return random_state;
  endfunction
  initial begin
    if($value$plusargs("SEED=%h",random_state)) begin end
    for(int i=0;i<16;i++)ram[i]=0;
    repeat(4) @(negedge clk);rst_n=1;
    cfg_context_id={P0,P0};configure(1,0,0,0,0,0,1);cfg_context_id={P1,P0};
    configure(1,0,0,0,0,0);
    configure(1,0,0,0,0,0,1); // IDs cannot be rebound while domain is live.
    assert(context_id=={P1,P0}) else $fatal(1,"GRANT_ID_BINDING");
    configure(0,0,KEY,BASE,512,3);
    configure(0,0,KEY+10,BASE+1,512,3,1);
    configure(0,0,KEY+10,BASE,0,3,1);
    configure(0,0,KEY+10,64'hffffffffffffffc0,512,3,1);
    configure(0,0,KEY+10,BASE,512,0,1);
    assert($bits(dut.records[0])==512 && dut.serial==1) else $fatal(1,"GRANT_FIXED_RECORD");
    send(0,packet(0,KEY,BASE,1),512'habc,CKT_OK,1);
    // Possession of the same full key alone is insufficient on ingress 1.
    send(1,packet(1,KEY,BASE),0,CKT_DENIED);
    control(1,0,KEY,P1,3,CKT_DENIED); // Cannot self-grant or impersonate owner.
    control(0,0,KEY,P1^64'h100000000,1,CKT_DENIED); // Full-ID check.
    control(0,0,KEY,P1,1);
    control(0,0,KEY,P1,0,CKT_DENIED);
    assert(dut.serial==1 && dut.records[0].key==KEY) else $fatal(1,"GRANT_RECORD_DUPLICATION");
    send(1,packet(1,KEY,BASE),0,CKT_OK,1,512'habc);
    send(1,packet(1,KEY,BASE,1),'1,CKT_DENIED);
    send(1,packet(1,KEY,BASE),0,CKT_OK,1,512'habc);
    h=packet(1,KEY,BASE);h[511:448]=P0;send(1,h,0,CKT_PROTOCOL); // Payload ID spoof.
    for(int i=0;i<128;i++)send(1,packet(1,KEY^(128'b1<<i),BASE),0,CKT_DENIED);
    send(1,packet(1,KEY,BASE+512),0,CKT_DENIED);
    send(1,packet(1,KEY,BASE-64),0,CKT_DENIED);
    h=packet(1,KEY,BASE);h[320]=1;send(1,h,0,CKT_PROTOCOL);
    h=packet(1,KEY,BASE);h[191:128]=epoch+64'h100000000;send(1,h,0,CKT_PROTOCOL);
    h=packet(1,KEY,BASE);send(1,h,0,CKT_OK,1,512'habc);send(1,h,0,CKT_PROTOCOL);
    stage_control(0,0,KEY,P1,1);ctl_domain[0]^=1;finish_control(0,CKT_PROTOCOL);
    stage_control(0,0,KEY,P1,1);ctl_epoch[0]+=64'h100000000;finish_control(0,CKT_PROTOCOL);
    stage_control(0,0,KEY,P1,1);ctl_txn[0]=0;finish_control(0,CKT_PROTOCOL);
    stage_control(0,0,KEY,P1,1);finish_control(0,CKT_OK);
    @(negedge clk);ctl_valid[0]=1;finish_control(0,CKT_PROTOCOL); // Control replay.
    control(0,0,KEY,P1,3);
    send(1,packet(1,KEY,BASE,1),512'hdef,CKT_OK,1);
    send(0,packet(0,KEY,BASE),0,CKT_OK,1,512'hdef);
    // Two independent CEUs, same canonical backing, independent backpressure.
    fork
      send(0,packet(0,KEY,BASE),0,CKT_OK,1,512'hdef);
      send(1,packet(1,KEY,BASE),0,CKT_OK,1,512'hdef);
    join
    old_epoch_packet=packet(1,KEY,BASE);
    old_fence=fence_sequence;
    @(negedge clk);freeze=1;fence_ack=0;
    repeat(2) @(negedge clk);
    ack_domain={domain,domain};ack_epoch={epoch,epoch};ack_fence={fence_sequence,fence_sequence};fence_ack=1;
    stage_control(0,1,KEY,P1,0);
    repeat(5)begin @(negedge clk);assert(!ctl_ready[0] && !quiesced && !ctl_rsp_valid[0]) else $fatal(1,"GRANT_EARLY_FENCE");end
    // Pending withdrawal must still allow ingress 1's final dirty writeback.
    send(1,packet(1,KEY,BASE+64,1),512'h2468,CKT_OK,1);
    @(negedge clk);fence_ack=3;ack_fence[1]=old_fence;
    repeat(5)begin @(negedge clk);assert(!ctl_ready[0] && !quiesced && !ctl_rsp_valid[0]) else $fatal(1,"GRANT_STALE_ACK");end
    ack_fence[1]=fence_sequence;ack_epoch[1]=epoch+64'h100000000;
    repeat(5)begin @(negedge clk);assert(!ctl_ready[0] && !ctl_rsp_valid[0]) else $fatal(1,"GRANT_STALE_ACK_EPOCH");end
    ack_epoch[1]=epoch;finish_control(0,CKT_OK);
    assert(epoch==2 && !req_ready[0] && !req_ready[1]) else $fatal(1,"GRANT_POST_COMMIT_FREEZE");
    resume_domain();
    stage_control(0,0,KEY,P1,3);ctl_epoch[0]=1;finish_control(0,CKT_PROTOCOL);
    send(1,old_epoch_packet,0,CKT_PROTOCOL);
    send(1,packet(1,KEY,BASE),0,CKT_DENIED);
    send(0,packet(0,KEY,BASE+64),0,CKT_OK,1,512'h2468);
    control(0,0,KEY,P1,1);
    send(1,packet(1,KEY,BASE+64),0,CKT_OK,1,512'h2468);
    // Rights cannot exceed those of the allocation owner, including self-grants.
    configure(0,1,KEY+1,BASE+512,256,1);
    control(0,0,KEY+1,P0,1,CKT_DENIED);
    control(1,0,KEY+1,P0,3,CKT_DENIED);
    control(1,0,KEY+1,P1,3,CKT_DENIED);
    control(1,0,KEY+1,P0,1);
    send(0,packet(0,KEY+1,BASE+512),0,CKT_OK,1,0);
    fork
      control(0,0,KEY,P1,1);
      control(1,0,KEY+1,P0,1);
    join
    mem_error[1]=1;
    send(1,packet(1,KEY,BASE),0,CKT_BACKEND,1,0);
    mem_error[1]=0;
    // Independent interval/permission oracle: random boundaries and rights.
    for(int i=0;i<600;i++)begin
      automatic int p;
      automatic bit wr;
      automatic int line;
      automatic logic [63:0] addr;
      automatic logic [2:0] expected;
      p=int'(random_word()&1);wr=1'(random_word());line=int'(random_word()%12)-2;
      addr=BASE+64'(line*64);
      expected=(line>=0 && line<8 && (p==0 || !wr)) ? CKT_OK : CKT_DENIED;
      send(p,packet(p,KEY,addr,wr),wr ? 512'(i+1) : 512'b0,expected,expected==CKT_OK,
        (expected==CKT_OK && !wr) ? ram[line] : 512'b0);
    end
    // Retirement waits for held responses from either CEU, even with ACKs high.
    @(negedge clk);req_header[1]=packet(1,KEY,BASE);req_valid[1]=1;
    do @(posedge clk);while(!req_ready[1]);
    @(negedge clk);req_valid[1]=0;
    do @(negedge clk);while(!rsp_valid[1]);
    enter_fence();stage_control(0,2,KEY,0,0);
    repeat(8)begin @(negedge clk);assert(!quiesced && !ctl_ready[0]) else $fatal(1,"GRANT_INFLIGHT_FENCE");end
    rsp_ready[1]=1;@(negedge clk);rsp_ready[1]=0;finish_control(0,CKT_OK);resume_domain();
    send(0,packet(0,KEY,BASE),0,CKT_DENIED);send(1,packet(1,KEY,BASE),0,CKT_DENIED);
    configure(0,0,KEY,BASE,512,3,1); // Retired keys cannot return in this domain.
    configure(0,0,KEY+2,BASE,512,3);
    configure(0,0,KEY+3,BASE,512,3);
    configure(0,0,KEY+4,BASE,512,3,1); // Includes tombstone capacity, no hidden reuse.
    // A timeout on either lane locks BOTH CEUs and the manager; stalled write
    // VALID/data remain owned until the old request is eventually accepted.
    stall[0]=1;prior_ops=ops[0];
    send(0,packet(0,KEY+2,BASE,1),512'hfedc,CKT_PROTOCOL);
    repeat(8)begin
      @(negedge clk);
      assert(fault && req_ready==0 && !cfg_ready && !quiesced && mem_valid[0] &&
          mem_address[0]==BASE && mem_write[0] && mem_wdata[0]==512'hfedc)
        else $fatal(1,"GRANT_TIMEOUT_HOLD");
    end
    stall[0]=0;
    repeat(30) @(negedge clk);
    assert(ops[0]==prior_ops+1 && fault && req_ready==0 && rsp_valid==0)
      else $fatal(1,"GRANT_TIMEOUT_LATE");
    // Entire-domain reset clears descriptors; provisioning is required again.
    @(negedge clk);rst_n=0;repeat(3) @(negedge clk);rst_n=1;
    assert(domain==0 && req_ready==0 && dut.serial==0) else $fatal(1,"GRANT_RESET");
    cfg_domain++;configure(1,0,0,0,0,0);configure(0,0,KEY+5,BASE,512,3);
    h=packet(0,KEY+5,BASE);h[447:384]=cfg_domain-1;send(0,h,0,CKT_PROTOCOL);
    // A repeated fence needs a fresh sequence even when the epoch is unchanged.
    enter_fence();old_fence=fence_sequence;resume_domain();enter_fence();
    ack_fence={old_fence,old_fence};
    repeat(4)begin @(negedge clk);assert(!quiesced && !cfg_ready) else $fatal(1,"GRANT_REPEATED_FENCE");end
    ack_fence={fence_sequence,fence_sequence};
    control(0,1,KEY+5,P0,0,CKT_DENIED); // Owner keeps its rights until DESTROY.
    control(1,2,KEY+5,0,0,CKT_DENIED);
    resume_domain();
    // Epoch exhaustion cannot wrap and resurrect stale permissions.
    enter_fence();force dut.epoch=64'hffffffffffffffff;
    ack_epoch={64'hffffffffffffffff,64'hffffffffffffffff};
    control(0,2,KEY+5,0,0,CKT_DENIED);release dut.epoch;
    assert(fault && req_ready==0 && !cfg_ready) else $fatal(1,"GRANT_EPOCH_WRAP");
    @(negedge clk);rst_n=0;freeze=0;fence_ack=0;repeat(3) @(negedge clk);rst_n=1;
    cfg_domain++;configure(1,0,0,0,0,0);
    force dut.serial=128'hffffffffffffffffffffffffffffffff;
    configure(0,0,KEY+6,BASE,512,3,1);release dut.serial;
    assert(fault && req_ready==0) else $fatal(1,"GRANT_SERIAL_WRAP");
    @(negedge clk);rst_n=0;repeat(3) @(negedge clk);rst_n=1;
    cfg_domain++;configure(1,0,0,0,0,0);
    force dut.fence_sequence=64'hffffffffffffffff;
    @(negedge clk);freeze=1;repeat(3) @(negedge clk);release dut.fence_sequence;
    assert(fault && req_ready==0 && !quiesced) else $fatal(1,"GRANT_FENCE_WRAP");
    @(negedge clk);rst_n=0;freeze=0;repeat(3) @(negedge clk);rst_n=1;
    cfg_domain++;configure(1,0,0,0,0,0);configure(0,1,KEY+7,BASE,512,3);
    suppress[1]=1;send(1,packet(1,KEY+7,BASE),0,CKT_PROTOCOL,1);
    assert(fault && req_ready==0 && !quiesced) else $fatal(1,"GRANT_RESPONSE_TIMEOUT");
    @(negedge clk);mem_rsp_valid[1]=1;mem_rdata[1]='1;
    repeat(10) @(negedge clk);
    assert(rsp_valid==0 && fault) else $fatal(1,"GRANT_LATE_RESPONSE");
    @(negedge clk);rst_n=0;repeat(3) @(negedge clk);rst_n=1;
    cfg_domain++;configure(1,0,0,0,0,0);backend_fault=1;
    @(negedge clk);
    assert(req_ready==0 && !cfg_ready && !quiesced) else $fatal(1,"GRANT_BACKEND_FAULT");
    backend_fault=0;repeat(3) @(negedge clk);
    assert(fault && req_ready==0 && !cfg_ready) else $fatal(1,"GRANT_BACKEND_FAULT_STICKY");
    @(negedge clk);rst_n=0;repeat(3) @(negedge clk);rst_n=1;
    cfg_domain++;configure(1,0,0,0,0,0);
    @(negedge clk);mem_rsp_valid[0]=1;mem_rdata[0]='1;
    repeat(5) @(negedge clk);
    assert(fault && req_ready==0 && rsp_valid==0) else $fatal(1,"GRANT_UNSOLICITED_REPLY");
    $display("CONTEXT_GRANTS_PASS: requests=%0d rejected=%0d controls=%0d memory_ops=%0d ceus=2 record_bytes=64 key_bit_flips=128 random_cases=600 explicit_share=1 readonly=1 withdraw=1 retire=1 fence_challenge=1 held_response=1 timeout_hold=1",
      requests[0]+requests[1],denied[0]+denied[1],controls,ops[0]+ops[1]);
    $finish;
  end
  initial begin #10000000;$fatal(1,"GRANT_GLOBAL_TIMEOUT");end
endmodule
