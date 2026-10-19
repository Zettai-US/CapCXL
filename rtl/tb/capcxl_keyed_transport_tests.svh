// Testbench LSU driver and page-translation fixture around real host-extension,
// CKT1 transport, full-key CEU, AXI bridge, SAT/context CEU and mc_top RTL.
import capcxl_key_transport_pkg::*;
logic kt_freeze=1, kt_quiesced, kt_fault;
logic kt_cfg_valid=0, kt_cfg_ready, kt_cfg_done, kt_cfg_error;
logic [1:0] kt_cfg_command=0, kt_cfg_rights=0;
logic [63:0] kt_cfg_domain=64'hc101, kt_cfg_base=0, kt_cfg_extent=0, kt_domain, kt_epoch;
logic [127:0] kt_cfg_key=0;
logic [1:0] kt_cpu_valid=0, kt_cpu_ready, kt_cpu_write=0, kt_cpu_lam=0;
logic [1:0][15:0] kt_cpu_id=0, kt_rsp_id;
logic [1:0][63:0] kt_cpu_va=0;
logic [1:0][127:0] kt_cpu_key=0;
logic [1:0][511:0] kt_cpu_wdata=0, kt_cpu_rdata;
logic [1:0] kt_rsp_valid, kt_rsp_ready=0;
logic [1:0][2:0] kt_status;
logic [1:0] kt_xvalid, kt_xready, kt_xwrite, kt_xrsp_valid=0, kt_xrsp_ready, kt_xerror=0;
logic [1:0][63:0] kt_xva, kt_xid, kt_xrsp_id=0, kt_xpa=0;
logic kt_mem_valid, kt_mem_ready, kt_mem_write, kt_mem_rsp_valid, kt_mem_rsp_ready, kt_mem_error, kt_bridge_fault;
logic [63:0] kt_mem_address;
logic [511:0] kt_mem_wdata, kt_mem_rdata;
localparam logic [63:0] KT_VA=64'h0000_1234_0000_0000;
localparam logic [127:0] KT_A=128'h12345678_abcdef01_00112233_44556605;
localparam logic [127:0] KT_B=128'h22345678_abcdef01_00112233_44556605;
localparam logic [127:0] KT_W=128'h32345678_abcdef01_00112233_44556605;
localparam logic [127:0] KT_BAD=128'h42345678_abcdef01_00112233_44556605;
int kt_ops=0, kt_denied=0, kt_xlations=0;
logic kt_translation_error=0, kt_translation_high=0;
int kt_delay[2]='{0,0};
logic [1:0][63:0] kt_pending_va, kt_pending_id;
capcxl_keyed_transport #(.TIMEOUT_CYCLES(8192)) keyed (
 .clk(ipclk),.rst_n(ipresetn),.freeze(kt_freeze),.quiesced(kt_quiesced),.fault(kt_fault),
 .backend_fault(kt_bridge_fault),
 .cfg_valid(kt_cfg_valid),.cfg_ready(kt_cfg_ready),.cfg_done(kt_cfg_done),.cfg_error(kt_cfg_error),
 .cfg_command(kt_cfg_command),.cfg_domain(kt_cfg_domain),.cfg_base(kt_cfg_base),
 .cfg_extent(kt_cfg_extent),.cfg_key(kt_cfg_key),.cfg_rights(kt_cfg_rights),.domain(kt_domain),.epoch(kt_epoch),
 .cpu_valid(kt_cpu_valid),.cpu_ready(kt_cpu_ready),.cpu_id(kt_cpu_id),.cpu_va(kt_cpu_va),
 .cpu_key(kt_cpu_key),.cpu_write(kt_cpu_write),.cpu_lam_u57(kt_cpu_lam),.cpu_wdata(kt_cpu_wdata),
 .cpu_rsp_valid(kt_rsp_valid),.cpu_rsp_ready(kt_rsp_ready),.cpu_rsp_id(kt_rsp_id),
 .cpu_status(kt_status),.cpu_rdata(kt_cpu_rdata),
 .xlate_valid(kt_xvalid),.xlate_ready(kt_xready),.xlate_va(kt_xva),.xlate_id(kt_xid),.xlate_write(kt_xwrite),
 .xlate_rsp_valid(kt_xrsp_valid),.xlate_rsp_ready(kt_xrsp_ready),.xlate_rsp_id(kt_xrsp_id),
 .xlate_pa(kt_xpa),.xlate_error(kt_xerror),
 .mem_valid(kt_mem_valid),.mem_ready(kt_mem_ready),.mem_address(kt_mem_address),.mem_write(kt_mem_write),
 .mem_wdata(kt_mem_wdata),.mem_rsp_valid(kt_mem_rsp_valid),.mem_rsp_ready(kt_mem_rsp_ready),
 .mem_rdata(kt_mem_rdata),.mem_error(kt_mem_error));
`include "keyed_mc_bridge.svh"
for(genvar h=0;h<2;h++) begin
  assign kt_xready[h]=ipresetn && kt_delay[h]==0 && !kt_xrsp_valid[h] && (mem_cycles%7>=2);
end
always @(posedge ipclk) begin
  if(!ipresetn) begin kt_xrsp_valid<=0; kt_delay[0]=0; kt_delay[1]=0; end
  else for(int h=0;h<2;h++) begin
    if(kt_xrsp_valid[h] && kt_xrsp_ready[h]) kt_xrsp_valid[h]<=0;
    if(kt_delay[h]>0) begin
      kt_delay[h]--;
      if(kt_delay[h]==0) begin
        kt_xrsp_id[h]<=kt_pending_id[h];
        kt_xpa[h]<=64'(TEST_HPA)+(kt_pending_va[h]-KT_VA)+(kt_translation_high ? 64'h10000000000000 : 64'b0);
        kt_xerror[h]<=kt_translation_error; kt_xrsp_valid[h]<=1;
      end
    end
    if(kt_xvalid[h] && kt_xready[h]) begin
      assert(kt_xva[h][63:56]==0) else $fatal(1,"KEYED_TRANSLATION_ORACLE: LAM tag reached translation");
      kt_pending_va[h]<=kt_xva[h]; kt_pending_id[h]<=kt_xid[h]; kt_delay[h]=3+h; kt_xlations++;
    end
  end
end
// Stall stability covers both header and data, not just request-valid.
for(genvar h=0;h<2;h++) begin
  logic stalled=0;
  logic [1023:0] previous;
  always @(posedge ipclk) begin
    if(ipresetn && stalled) assert(keyed.tx_valid[h] && {keyed.tx_header[h],keyed.tx_data[h]}===previous)
      else $fatal(1,"KEYED_PACKET_STABILITY");
    stalled<=ipresetn && keyed.tx_valid[h] && !keyed.tx_ready[h];
    previous<={keyed.tx_header[h],keyed.tx_data[h]};
  end
end

task automatic kt_manage(input logic [1:0] command, input logic [127:0] key,
                         input logic [63:0] base, extent, input logic [1:0] rights,
                         input bit expect_error=0);
  @(negedge ipclk); kt_cfg_command=command; kt_cfg_key=key; kt_cfg_base=base;
  kt_cfg_extent=extent; kt_cfg_rights=rights; kt_cfg_valid=1;
  for(int n=0;n<10000;n++) begin
    @(posedge ipclk);
    if(kt_cfg_ready) begin
      @(negedge ipclk); kt_cfg_valid=0;
      assert(kt_cfg_done && kt_cfg_error==expect_error)
        else $fatal(1,"KEYED_MANAGEMENT_ORACLE: cmd=%0d error=%b expected=%b",command,kt_cfg_error,expect_error);
      repeat(4) @(negedge ipclk);
      return;
    end
  end
  $fatal(1,"KEYED_TIMEOUT: management");
endtask

task automatic kt_access(input int host, input bit wr, input logic [127:0] key,
                         input logic [63:0] offset_bytes, input int tag,
                         input logic [511:0] data, input logic [2:0] status=CKT_OK);
  int old_reads=backend_reads, old_writes=backend_writes;
  bit accepted=0;
  logic [15:0] id;
  id=16'(kt_ops+host*1000+1);
  @(negedge ipclk);
  kt_cpu_valid[host]=1; kt_cpu_write[host]=wr; kt_cpu_key[host]=key; kt_cpu_id[host]=id;
  kt_cpu_va[host]=(KT_VA+64'(offset_bytes))|(64'(tag)<<57); kt_cpu_lam[host]=1;
  kt_cpu_wdata[host]=data; kt_rsp_ready[host]=0;
  for(int n=0;n<20000;n++) begin
    @(posedge ipclk);
    if(!accepted && kt_cpu_ready[host]) begin
      accepted=1;
      @(negedge ipclk); kt_cpu_valid[host]=0;
      // Changing the source operands immediately after admission must not
      // change the key/address/data captured for this transaction.
      kt_cpu_key[host]=KT_BAD; kt_cpu_va[host]='1; kt_cpu_wdata[host]=~data;
    end else if(kt_rsp_valid[host]) begin
      assert(accepted && kt_rsp_id[host]==id && kt_status[host]==status &&
        kt_cpu_rdata[host]==((status==CKT_OK && !wr) ? data : 512'b0))
        else $fatal(1,"KEYED_CPU_ORACLE: host=%0d wr=%b offset=%h status=%0d expected=%0d data=%h key=%h device_key=%h match=%0d",host,wr,offset_bytes,kt_status[host],status,kt_cpu_rdata[host],key,keyed.endpoint.request_q.key,keyed.endpoint.match_index);
      repeat(5) begin
        @(negedge ipclk);
        assert(kt_rsp_valid[host] && kt_rsp_id[host]==id && kt_status[host]==status &&
          kt_cpu_rdata[host]==((status==CKT_OK && !wr) ? data : 512'b0))
          else $fatal(1,"KEYED_CPU_RESPONSE_STABILITY");
      end
      kt_rsp_ready[host]=1;
      @(negedge ipclk); kt_rsp_ready[host]=0;
      if(status!=CKT_OK) begin
        assert(backend_reads==old_reads && backend_writes==old_writes)
          else $fatal(1,"KEYED_DENIED_REACHED_DDR");
        kt_denied++;
      end
      kt_ops++;
      assert(!kt_fault && !kt_bridge_fault) else $fatal(1,"KEYED_UNEXPECTED_FAULT");
      return;
    end
  end
  $fatal(1,"KEYED_TIMEOUT: CPU host=%0d",host);
endtask

`ifdef CAPCXL_KEYED_WIDE
task automatic kt_wide_capacity;
  localparam logic [63:0] CAPACITY=64'h800000000;
  localparam logic [127:0] KEY=128'h76543210_fedcba98_01234567_89abcd05;
  logic [63:0] offsets[62];
  logic [511:0] patterns[62];
  logic [255:0] descriptor,limited;
  int count=0;
  kt_freeze=1;
  do @(negedge ipclk);while(!kt_quiesced);
  kt_manage(CKT_MINT,KEY,64'(TEST_HPA),CAPACITY+128,3);
  pause_memory();
  configure_memory(22'h151f20,0);configure_memory(22'h151f18,CAPACITY);
  configure_memory(22'h151f20,64'h1200);
  configure_sat(SAT_TEST_ENTRY+8,64'(TEST_HPA));configure_sat(SAT_TEST_ENTRY+16,CAPACITY+128);
  descriptor=memory_cap;descriptor[128:64]=65'(TEST_HPA)+65'(CAPACITY)+128;
  program_cap(descriptor);
  offsets[count++]=0;offsets[count++]=64;
  for(int bit_index=7;bit_index<35;bit_index++)for(int c=0;c<2;c++)
    offsets[count++]=(64'b1<<bit_index)+64'(c*64);
  offsets[count++]=CAPACITY-128;offsets[count++]=CAPACITY-64;
  offsets[count++]=64'h53fac7200;offsets[count++]=64'h53fac7240;
  assert(count==62 && memory_size==CAPACITY)else $fatal(1,"KEYED_WIDE_GEOMETRY");
  kt_freeze=0;
  // Write ALL distinct addresses before reading: address-bit truncation must
  // not pass by immediately reading the same erroneously aliased location.
  for(int i=0;i<count;i++)begin
    for(int w=0;w<8;w++)patterns[i][w*64+:64]=offsets[i] ^ (64'(i+1)<<40) ^ 64'(w);
    kt_access(i%2,1,KEY,offsets[i],i%64,patterns[i]);
  end
  for(int i=count-1;i>=0;i--)kt_access(1-i%2,0,KEY,offsets[i],63-i%64,patterns[i]);
  // Full-key checker, SAT and decoded CEU permit these addresses; HDM alone
  // must reject outside the aperture and return zero data to the CPU.
  for(int c=0;c<2;c++)begin
    kt_access(c,0,KEY,CAPACITY+64'(c*64),c,0,CKT_BACKEND);
    kt_access(c,1,KEY,CAPACITY+64'(c*64),c,'1,CKT_BACKEND);
  end
  // Independent backend SAT/CEU denial propagation on both stripes; restore
  // policy and verify surviving data after every rejected write.
  for(int c=0;c<2;c++)begin
    kt_freeze=1;do @(negedge ipclk);while(!kt_quiesced);
    configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd1<<29)|(64'd1<<28));
    kt_freeze=0;kt_access(c,1,KEY,64'(c*64),7,'1,CKT_BACKEND);
    kt_access(c,0,KEY,64'(c*64),8,patterns[c]);
    kt_freeze=1;do @(negedge ipclk);while(!kt_quiesced);
    configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
    limited=descriptor;limited[195:193]=1;program_cap(limited);
    kt_freeze=0;kt_access(c,1,KEY,64'(c*64),9,'1,CKT_BACKEND);
    kt_access(c,0,KEY,64'(c*64),10,patterns[c]);
    kt_freeze=1;do @(negedge ipclk);while(!kt_quiesced);program_cap(descriptor);kt_freeze=0;
  end
  $display("KEYED_WIDE_PASS: sparse_lines=62 logical_bytes=34359738368 stripes=2 backend_denials=8 full_capacity_bandwidth=0");
endtask
`endif

task automatic keyed_transport_matrix;
  logic [511:0] data, last_data[2];
  int before_reads, before_writes;
  keyed_active=1;
  kt_manage(CKT_INIT,0,0,0,0);
  kt_manage(CKT_MINT,KT_A,64'(TEST_HPA),1024,3);
  kt_manage(CKT_MINT,KT_B,64'(TEST_HPA),1024,1);
  kt_manage(CKT_MINT,KT_W,64'(TEST_HPA),1024,2);
  kt_manage(CKT_MINT,KT_A,64'(TEST_HPA),1024,3,1);
  kt_manage(CKT_MINT,KT_BAD,64'h000f_ffff_ffff_ffc0,128,3,1);
  kt_freeze=0;
  for(int tag=0;tag<64;tag++) begin
    data={16{32'hcafe0000+32'(tag)}}; last_data[tag%2]=data;
    kt_access(0,1,KT_A,128+(tag%2)*64,tag,data);
    // A copied full key transfers authority to the other host port. A
    // different pointer tag still has the same physical coherence address.
    kt_access(1,0,KT_A,128+(tag%2)*64,63-tag,data);
    kt_access(1,0,KT_B,128+(tag%2)*64,tag,data);
  end
  kt_access(0,0,KT_BAD,128,5,0,CKT_DENIED);
  kt_access(0,1,KT_B,128,5,'1,CKT_DENIED);
  kt_access(0,0,KT_W,128,5,0,CKT_DENIED);
  kt_access(1,0,KT_A,1024,1,0,CKT_DENIED);
  kt_access(0,1,KT_A,1024,1,'1,CKT_DENIED);
  kt_access(0,0,0,128,0,0,CKT_DENIED);
  kt_access(0,0,KT_A,129,2,0,CKT_DENIED);
  kt_translation_error=1; @(negedge ipclk);
  kt_access(0,0,KT_A,128,3,0,CKT_DENIED);
  @(negedge ipclk); kt_translation_error=0;
  kt_translation_high=1; @(negedge ipclk);
  kt_access(1,0,KT_A,128,4,0,CKT_DENIED);
  @(negedge ipclk); kt_translation_high=0;
  kt_access(0,1,KT_W,128,5,{16{32'h01234567}}); last_data[0]={16{32'h01234567}};
  kt_access(1,0,KT_A,128,6,last_data[0]);
  // Simultaneous independent hosts exercise packet arbitration under real
  // backend stalls. No assertion relies on order between these disjoint lines.
  fork
    begin
      for(int i=0;i<32;i++) begin
        kt_access(0,1,KT_A,256+(i%4)*128,i,{16{32'ha0000000+32'(i)}});
        kt_access(0,0,KT_A,256+(i%4)*128,i,{16{32'ha0000000+32'(i)}});
      end
    end
    begin
      for(int i=0;i<32;i++) begin
        kt_access(1,1,KT_A,320+(i%4)*128,63-i,{16{32'hb0000000+32'(i)}});
        kt_access(1,0,KT_A,320+(i%4)*128,63-i,{16{32'hb0000000+32'(i)}});
      end
    end
  join
  // Hold a CPU completion across revocation. Management must not report
  // quiescence or mutate the epoch while even one host still owns a response.
  @(negedge ipclk); kt_cpu_valid[0]=1; kt_cpu_write[0]=0; kt_cpu_key[0]=KT_A;
  kt_cpu_va[0]=KT_VA+128; kt_cpu_id[0]=16'hfe01; kt_rsp_ready[0]=0;
  do @(posedge ipclk); while(!kt_cpu_ready[0]);
  @(negedge ipclk); kt_cpu_valid[0]=0; kt_freeze=1;
  kt_cfg_valid=1; kt_cfg_command=CKT_REVOKE; kt_cfg_key=KT_A;
  do @(negedge ipclk); while(!kt_rsp_valid[0]);
  assert(kt_cpu_rdata[0]==last_data[0] && kt_status[0]==CKT_OK) else $fatal(1,"KEYED_EARLY_FENCE: pre-freeze request lost authority");
  repeat(30) begin
    @(negedge ipclk);
    assert(!kt_quiesced && !kt_cfg_ready && !kt_cfg_done && kt_epoch==1 && kt_cpu_ready==0)
      else $fatal(1,"KEYED_EARLY_FENCE: outstanding CPU response");
  end
  kt_rsp_ready[0]=1;
  @(negedge ipclk); kt_rsp_ready[0]=0;
  do @(posedge ipclk); while(!kt_cfg_ready);
  @(negedge ipclk); kt_cfg_valid=0;
  assert(kt_cfg_done && !kt_cfg_error && kt_epoch==2) else $fatal(1,"KEYED_REVOKE_COMMIT");
  repeat(5) @(negedge ipclk);
  assert(kt_quiesced && keyed.host_epoch[0]==2 && keyed.host_epoch[1]==2) else $fatal(1,"KEYED_EPOCH_SYNC");
  kt_manage(CKT_MINT,KT_A,64'(TEST_HPA),1024,3,1);
  kt_freeze=0;
  kt_access(0,0,KT_A,128,0,0,CKT_DENIED);
  kt_access(1,1,KT_A,128,63,'1,CKT_DENIED);
  kt_access(0,0,KT_B,128,63,last_data[0]);
  kt_access(1,0,KT_B,192,0,last_data[1]);
  assert(kt_ops==335 && kt_denied==11 && !kt_fault && !kt_bridge_fault)
    else $fatal(1,"KEYED_COVERAGE: ops=%0d denied=%0d",kt_ops,kt_denied);
`ifdef CAPCXL_KEYED_WIDE
  kt_wide_capacity();
  assert(kt_ops==471 && kt_denied==19 && !kt_fault && !kt_bridge_fault)else $fatal(1,"KEYED_WIDE_COVERAGE");
`endif
  $display("KEYED_BACKEND_PASS: cpu_ops=%0d extra_held_response=1 denied=%0d translations=%0d hosts=2 stripes=2 lam_tags=64 full_key_bits=128 epoch=%0d actual_host_endpoint_axi_sat_mc_rtl=1 cpu_mmu_ram_models=1 native_x86_cxl_transport=0",kt_ops,kt_denied,kt_xlations,kt_epoch);
endtask
