`timescale 1ns/1ps
// Independent CPU permission/data oracle + delayed translation/line RAM peers.
// Models are deliberately separate from the production authorization checker.
module tb_capcxl_keyed_stress;
  import capcxl_key_transport_pkg::*;
  logic clk, rst_n, freeze;
  logic backend_fault=0;
  logic quiesced, fault;
  logic cfg_valid;
  logic cfg_ready, cfg_done, cfg_error;
  logic [1:0] cfg_command;
  logic [63:0] cfg_domain, cfg_base, cfg_extent;
  logic [127:0] cfg_key;
  logic [1:0] cfg_rights;
  logic [63:0] domain, epoch;
  logic [1:0] cpu_valid;
  logic [1:0] cpu_ready;
  logic [1:0][15:0] cpu_id;
  logic [1:0][63:0] cpu_va;
  logic [1:0][127:0] cpu_key;
  logic [1:0] cpu_write, cpu_lam_u57;
  logic [1:0][511:0] cpu_wdata;
  logic [1:0] cpu_rsp_valid;
  logic [1:0] cpu_rsp_ready;
  logic [1:0][15:0] cpu_rsp_id;
  logic [1:0][2:0] cpu_status;
  logic [1:0][511:0] cpu_rdata;
  logic [1:0] xlate_valid;
  logic [1:0] xlate_ready;
  logic [1:0][63:0] xlate_va, xlate_id;
  logic [1:0] xlate_write;
  logic [1:0] xlate_rsp_valid;
  logic [1:0] xlate_rsp_ready;
  logic [1:0][63:0] xlate_rsp_id, xlate_pa;
  logic [1:0] xlate_error;
  logic mem_valid;
  logic mem_ready;
  logic [63:0] mem_address;
  logic mem_write;
  logic [511:0] mem_wdata;
  logic mem_rsp_valid;
  logic mem_rsp_ready;
  logic [511:0] mem_rdata;
  logic mem_error;
  initial clk=0;
  always #2 clk=~clk;
  capcxl_keyed_transport #(.GRANTS(16),.TIMEOUT_CYCLES(1024)) dut(.*);
  localparam logic [63:0] VA=64'h123400000000,PA=64'h4100000000;
  int unsigned seed=1,rng[3];
  int iterations=1024,ops[2]='{0,0},denials[2]='{0,0},backend_ops=0;
  int xdelay[2]='{0,0},mdelay=0;
  logic [1:0][63:0] pending_va,pending_xid;
  logic [511:0] ram[64],reference_data[64],pending_rdata;
  bit active[2]='{0,0},allow[2],want_write[2];
  logic [63:0] want_pa[2];
  logic [511:0] want_data[2];
  int touches[2];
  bit live_grant[16];
  int current_rw=0,revokes=0,mints=0,reset_cases=0;
  bit hold_xreq=0,hold_xrsp=0,hold_mem=0,hold_mrsp=0;
  bit inject_xid=0,peer_enable=1,monitor_enable=1;
  int domain_number=100;
  int max_admit[2]='{0,0},max_reply[2]='{0,0};
  function automatic int unsigned rnd(input int stream);
    rng[stream]^=rng[stream]<<13;rng[stream]^=rng[stream]>>17;rng[stream]^=rng[stream]<<5;
    return rng[stream];
  endfunction
  function automatic logic [127:0] key_for(input int n);
    return 128'h12345678_abcdef01_00112233_44556605+(128'(n)<<64);
  endfunction
  // Seeded peer READY changes only on falling edges. VALID and its payload
  // remain stable until handshake; no race with DUT sampling on rising edges.
  always @(negedge clk) begin
    if(rst_n && peer_enable)begin
      for(int h=0;h<2;h++)xlate_ready[h]=!hold_xreq && xdelay[h]==0 && !xlate_rsp_valid[h] && rnd(2)%4!=0;
      mem_ready=!hold_mem && mdelay==0 && !mem_rsp_valid && rnd(2)%4!=0;
    end else begin xlate_ready=0;mem_ready=0;end
  end
  always @(posedge clk)begin
    if(!rst_n)begin
      xlate_rsp_valid<=0;xdelay[0]=0;xdelay[1]=0;mem_rsp_valid<=0;mdelay=0;
      xlate_rsp_id<=0;xlate_pa<=0;xlate_error<=0;mem_rdata<=0;mem_error<=0;
    end else if(peer_enable)begin
      for(int h=0;h<2;h++)begin
        if(xlate_rsp_valid[h] && xlate_rsp_ready[h])xlate_rsp_valid[h]<=0;
        if(xdelay[h]>0 && !hold_xrsp)begin
          xdelay[h]--;
          if(xdelay[h]==0)begin
            xlate_rsp_valid[h]<=1;xlate_rsp_id[h]<=pending_xid[h]+64'(inject_xid && h==0);
            xlate_pa[h]<=PA+(pending_va[h]-VA);
            xlate_error[h]<=pending_va[h]>=VA+8192;
          end
        end
        if(xlate_valid[h] && xlate_ready[h])begin
          assert(xlate_va[h][63:56]==0 && xlate_va[h][5:0]==0)
            else $fatal(1,"STRESS_TRANSLATION_ORACLE");
          pending_va[h]<=xlate_va[h];pending_xid[h]<=xlate_id[h];xdelay[h]=1+int'(rnd(2)%31);
        end
      end
      if(mem_rsp_valid && mem_rsp_ready)mem_rsp_valid<=0;
      if(mdelay>0 && !hold_mrsp)begin
        mdelay--;
        if(mdelay==0)begin mem_rsp_valid<=1;mem_rdata<=pending_rdata;end
      end
      if(mem_valid && mem_ready)begin
        int slot,h;
        assert(mem_address>=PA && mem_address<PA+4096 && mem_address[5:0]==0)
          else $fatal(1,"STRESS_MEMORY_ADDRESS_ORACLE");
        slot=int'((mem_address-PA)/64);h=slot/32;
        if(monitor_enable)begin
          assert(active[h] && allow[h] && touches[h]==0 && mem_address==want_pa[h] &&
            mem_write==want_write[h] && (!mem_write || mem_wdata==want_data[h]))
            else $fatal(1,"STRESS_AUTHORITY_ORACLE: h=%0d addr=%h expected=%h allow=%b active=%b touches=%0d",h,mem_address,want_pa[h],allow[h],active[h],touches[h]);
          touches[h]++;
        end
        pending_rdata=mem_write ? 512'b0 : ram[slot];
        if(mem_write)ram[slot]=mem_wdata;
        backend_ops++;mdelay=1+int'(rnd(2)%47);
      end
    end
  end
  // Cycle-by-cycle stability for all stalled external interfaces.
  for(genvar h=0;h<2;h++)begin
    logic xs=0,ts=0,cs=0;
    logic [128:0] old_x;
    logic [1023:0] old_t;
    logic [530:0] old_c;
    always @(posedge clk)begin
      if(rst_n)begin
        if(xs)assert(xlate_valid[h] && {xlate_va[h],xlate_id[h],xlate_write[h]}==old_x)else $fatal(1,"STRESS_XLATE_STABILITY");
        if(ts)assert(dut.tx_valid[h] && {dut.tx_header[h],dut.tx_data[h]}==old_t)else $fatal(1,"STRESS_TX_STABILITY");
        if(cs)assert(cpu_rsp_valid[h] && {cpu_rsp_id[h],cpu_status[h],cpu_rdata[h]}==old_c)else $fatal(1,"STRESS_CPU_STABILITY");
      end
      xs<=rst_n && xlate_valid[h] && !xlate_ready[h];old_x<={xlate_va[h],xlate_id[h],xlate_write[h]};
      ts<=rst_n && dut.tx_valid[h] && !dut.tx_ready[h];old_t<={dut.tx_header[h],dut.tx_data[h]};
      cs<=rst_n && cpu_rsp_valid[h] && !cpu_rsp_ready[h];old_c<={cpu_rsp_id[h],cpu_status[h],cpu_rdata[h]};
    end
  end
  task automatic manage(input logic [1:0] command,input int key_id,input bit expected_error=0);
    @(negedge clk);cfg_valid=1;cfg_command=command;cfg_key=key_for(key_id);
    cfg_base=PA;cfg_extent=4096;cfg_rights=(key_id==1 ? 1 : (key_id==2 ? 2 : 3));
    do @(posedge clk);while(!cfg_ready);
    @(negedge clk);cfg_valid=0;
    assert(cfg_done && cfg_error==expected_error)else $fatal(1,"STRESS_MANAGEMENT_ORACLE");
    if(!expected_error)begin
      if(command==CKT_MINT)begin live_grant[key_id]=1;mints++;end
      if(command==CKT_REVOKE)begin live_grant[key_id]=0;revokes++;end
    end
  endtask
  task automatic reset_all;
    @(negedge clk);rst_n=0;freeze=1;cfg_valid=0;cfg_command=0;cfg_domain=64'(domain_number);
    domain_number++;cfg_base=0;cfg_extent=0;cfg_key=0;cfg_rights=0;
    cpu_valid=0;cpu_id=0;cpu_va=0;cpu_key=0;cpu_write=0;cpu_lam_u57=0;cpu_wdata=0;cpu_rsp_ready=0;
    hold_xreq=0;hold_xrsp=0;hold_mem=0;hold_mrsp=0;inject_xid=0;backend_fault=0;
    active[0]=0;active[1]=0;current_rw=0;peer_enable=1;
    for(int i=0;i<16;i++)live_grant[i]=0;
    for(int i=0;i<64;i++)begin ram[i]={16{32'hbabe0000+32'(i)}};reference_data[i]={16{32'hbabe0000+32'(i)}};end
    repeat(3)@(negedge clk);rst_n=1;
    manage(CKT_INIT,0);manage(CKT_MINT,0);manage(CKT_MINT,1);manage(CKT_MINT,2);
    @(negedge clk);freeze=0;
  endtask
  task automatic access(input int h,input int kind=-1);
    int slot,key_id,choice,tag,delay_before,hold_response,admit_cycles,reply_cycles;
    bit wr,valid_va,valid_xlate;
    logic [63:0] address,masked;
    logic [127:0] key;
    logic [511:0] data,expected_data;
    logic [2:0] status;
    logic [15:0] id;
    choice=kind<0 ? int'(rnd(h)%16) : kind;
    slot=h*32+int'(rnd(h)%32);wr=bit'(rnd(h));key_id=current_rw;
    case(choice)
      0:key_id=1;
      1:key_id=2;
      2:key_id=3;
      3:key_id=0;
    endcase
    key=key_for(key_id);tag=int'(rnd(h)%64);address=VA+64'(slot*64);
    case(choice)
      4:key=0;
      5:address=address+1;
      6:address=VA+4096;
      7:address=VA+8192;
      8:address=address|64'h8000000000000000;
    endcase
    for(int i=0;i<16;i++)data[i*32+:32]=rnd(h);
    id=16'(ops[h]+1);hold_response=int'(rnd(h)%20);delay_before=int'(rnd(h)%7);
    repeat(delay_before)@(negedge clk);
    @(negedge clk);cpu_valid[h]=1;cpu_id[h]=id;cpu_va[h]=address|(64'(tag)<<57);
    cpu_key[h]=key;cpu_write[h]=wr;cpu_wdata[h]=data;cpu_lam_u57[h]=1;cpu_rsp_ready[h]=0;
    admit_cycles=0;
    do begin
      @(posedge clk);admit_cycles++;
      assert(admit_cycles<2048)else $fatal(1,"STRESS_ADMISSION_STARVATION");
    end while(!cpu_ready[h]);
    if(admit_cycles>max_admit[h])max_admit[h]=admit_cycles;
    // Evaluate authority at CPU acceptance. A concurrent freeze may have
    // revoked a key between choosing operands and actually being admitted.
    masked=cpu_va[h]&64'h81ffffffffffffff;
    valid_va=masked[63:56]==0 && masked[5:0]==0 && key!=0;
    valid_xlate=masked>=VA && masked<VA+8192;
    allow[h]=valid_va && valid_xlate && masked<VA+4096 && live_grant[key_id] &&
      (key_id!=1 || !wr) && (key_id!=2 || wr);
    status=allow[h] ? CKT_OK : CKT_DENIED;
    expected_data=(allow[h] && !wr) ? reference_data[slot] : 512'b0;
    active[h]=1;want_pa[h]=PA+masked-VA;want_write[h]=wr;want_data[h]=data;touches[h]=0;
    @(negedge clk);cpu_valid[h]=0;cpu_va[h]='1;cpu_key[h]=~key;cpu_wdata[h]=~data;
    reply_cycles=0;
    do begin
      @(negedge clk);reply_cycles++;
      assert(reply_cycles<2048)else $fatal(1,"STRESS_COMPLETION_STARVATION");
    end while(!cpu_rsp_valid[h]);
    if(reply_cycles>max_reply[h])max_reply[h]=reply_cycles;
    repeat(hold_response)@(negedge clk);
    assert(cpu_rsp_id[h]==id && cpu_status[h]==status && cpu_rdata[h]==expected_data && touches[h]==int'(allow[h]) && !fault)
      else $fatal(1,"STRESS_CPU_ORACLE: host=%0d op=%0d kind=%0d status=%0d expected=%0d touched=%0d fault=%b",h,ops[h],choice,cpu_status[h],status,touches[h],fault);
    if(allow[h] && wr)reference_data[slot]=data;
    if(!allow[h])denials[h]++;
    cpu_rsp_ready[h]=1;@(negedge clk);cpu_rsp_ready[h]=0;active[h]=0;ops[h]++;
  endtask
  task automatic raw_issue;
    @(negedge clk);cpu_valid[0]=1;cpu_key[0]=key_for(0);cpu_va[0]=VA;cpu_id[0]=16'hffff;
    cpu_write[0]=1;cpu_wdata[0]='1;cpu_lam_u57[0]=1;
    do @(posedge clk);while(!cpu_ready[0]);
    @(negedge clk);cpu_valid[0]=0;
  endtask
  initial begin
    if($value$plusargs("SEED=%d",seed))begin end
    if($value$plusargs("ITERATIONS=%d",iterations))begin end
    assert(seed!=0 && iterations>=512)else $fatal(1,"STRESS_INVALID_ARGUMENTS");
    rng[0]=seed;rng[1]=seed^32'h9e3779b9;rng[2]=seed^32'h51ed270b;
    for(int i=0;i<3;i++)if(rng[i]==0)rng[i]=1;
    reset_all();
    fork
      begin for(int i=0;i<iterations;i++)access(0);end
      begin for(int i=0;i<iterations;i++)access(1);end
      begin
        for(int round=0;round<4;round++)begin
          repeat(400)@(negedge clk);
          freeze=1;
          // Present REVOKE before quiescence; existing requests must drain.
          manage(CKT_REVOKE,current_rw);
          assert(cpu_ready==0)else $fatal(1,"STRESS_FREEZE_ADMISSION");
          manage(CKT_MINT,current_rw,1); // tombstone cannot be reused
          current_rw=round+4;manage(CKT_MINT,current_rw);
          // Remove freeze immediately: host epoch synchronization must still
          // block acceptance until both hosts match the committed domain.
          freeze=0;
        end
      end
    join
    assert(ops[0]==iterations && ops[1]==iterations && revokes==4 && mints==7 && denials[0]>100 && denials[1]>100)
      else $fatal(1,"STRESS_COVERAGE");
    // Inject a bad translation ID on host 0 while host 1 is idle. A fault in
    // this shared domain must stop admission on BOTH ports, not just host 0.
    monitor_enable=0;inject_xid=1;
    @(negedge clk);cpu_valid[0]=1;cpu_key[0]=key_for(current_rw);cpu_va[0]=VA;cpu_lam_u57[0]=1;cpu_write[0]=0;
    do @(posedge clk);while(!cpu_ready[0]);
    @(negedge clk);cpu_valid[0]=0;
    do @(negedge clk);while(!cpu_rsp_valid[0]);
    repeat(12)begin
      @(negedge clk);
      assert(fault && cpu_status[0]==CKT_PROTOCOL && cpu_ready==0 && !quiesced && !cfg_ready)
        else $fatal(1,"STRESS_GLOBAL_FAULT_ORACLE");
    end
    // A latched adapter fault must close the domain immediately, without
    // admitting another operation which would only fail by timeout later.
    reset_all();@(negedge clk);backend_fault=1;
    repeat(12)begin
      @(negedge clk);
      assert(fault && cpu_ready==0 && !quiesced && !cfg_ready)
        else $fatal(1,"STRESS_BACKEND_FAULT_ORACLE");
    end
    // Reset all participants at every host state and at memory send/wait.
    // No claim of reset-only-the-host recovery; external peers reset too.
    for(int stage=0;stage<8;stage++)begin
      reset_all();
      case(stage)
        1:hold_xreq=1;
        2:hold_xrsp=1;
        3:begin force dut.dev_req_ready=0;end
        6:hold_mem=1;
        7:hold_mrsp=1;
      endcase
      if(stage!=0)begin
        raw_issue();
        case(stage)
          1:do @(negedge clk);while(!xlate_valid[0]);
          2:do @(negedge clk);while(dut.hosts[0].host.state!=2);
          3:do @(negedge clk);while(!dut.tx_valid[0]);
          4:do @(negedge clk);while(dut.hosts[0].host.state!=4);
          5:do @(negedge clk);while(!cpu_rsp_valid[0]);
          6:do @(negedge clk);while(!mem_valid);
          7:do @(negedge clk);while(dut.endpoint.state!=4);
        endcase
      end
      // Keep downstream stall through reset so an old request is not accepted
      // in the gap before reset_all() asserts reset on its first falling edge.
      reset_all();if(stage==3)release dut.dev_req_ready;
      monitor_enable=1;access(0,15);access(1,15);monitor_enable=0;reset_cases++;
    end
    assert(reset_cases==8 && !fault)else $fatal(1,"STRESS_RESET_ORACLE");
    $display("KEYED_STRESS_PASS: seed=%0d cpu_ops=%0d host0=%0d host1=%0d denied=%0d backend_ops=%0d revokes=%0d reset_cases=%0d global_fault=1 backend_fault=1 max_admit0=%0d max_admit1=%0d max_reply0=%0d max_reply1=%0d",seed,ops[0]+ops[1],ops[0],ops[1],denials[0]+denials[1],backend_ops,revokes,reset_cases,max_admit[0],max_admit[1],max_reply[0],max_reply[1]);
    $finish;
  end
  initial begin #100000000;$fatal(1,"STRESS_GLOBAL_TIMEOUT");end
endmodule
