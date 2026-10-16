`timescale 1ns/1ps
module tb_capcxl_object_ceu;
  import capcxl_object_pkg::*;
  localparam logic [63:0] PAYLOAD = 262144;
  logic clk=0, rst_n=0;
  always #2 clk=~clk;
  logic req_valid=0, req_ready, req_write=0, rsp_valid, rsp_ready=0, rsp_allow;
  logic [51:0] req_dpa=0;
  logic [15:0] req_host=1;
  logic cfg_valid=0, cfg_ready, cfg_quiesced=1;
  logic [2:0] cfg_command=0;
  logic [24:0] cfg_object=0;
  logic [127:0] cfg_record=0, cfg_readback;
  logic cfg_done, cfg_error, idle, armed, fault;
  logic [63:0] lookups, hits, misses, fills, denied, invalidations;
  logic mem_valid, mem_ready, mem_write, mem_rsp_valid=0, mem_rsp_ready, mem_error=0;
  logic [51:0] mem_address;
  logic [511:0] mem_wdata, mem_rdata=0;
  logic [63:0] mem_wstrb;
  logic [511:0] memory[64];
  object_record_t reference_record[256], template_record;
  int cycles=0, pending=0, memory_reads=0, memory_writes=0, requests=0;
  bit drop_reply=0, error_reply=0, corrupt_reply=0, stall_forever=0;
  logic [511:0] pending_data;
  capcxl_object_ceu #(.PAYLOAD_BYTES(PAYLOAD), .CACHE_LINES(2), .SLICE(1),
                     .TIMEOUT_CYCLES(64)) dut(.*);
  assign mem_ready = rst_n && pending==0 && !mem_rsp_valid && !stall_forever && cycles%7>=3;
  always @(posedge clk) begin
    cycles <= cycles+1;
    if (!rst_n) begin pending<=0; mem_rsp_valid<=0; mem_error<=0; end
    else begin
      if (mem_rsp_valid && mem_rsp_ready) mem_rsp_valid<=0;
      if (pending>0) begin
        pending<=pending-1;
        if (pending==1 && !drop_reply) begin
          mem_rsp_valid<=1; mem_rdata<=pending_data ^ (corrupt_reply ? 512'b1 : 512'b0);
          mem_error<=error_reply;
        end
      end
      if (mem_valid && mem_ready) begin
        int ix;
        assert(mem_address>=PAYLOAD && mem_address<PAYLOAD+PAYLOAD/32 && mem_address[6:0]==64)
          else $fatal(1,"Internal access outside metadata stripe: %h",mem_address);
        ix=int'((mem_address-PAYLOAD)>>7);
        if (mem_write) begin
          for(int b=0;b<64;b++) if(mem_wstrb[b]) memory[ix][8*b+:8]=mem_wdata[8*b+:8];
          memory_writes++;
        end else memory_reads++;
        pending_data<=memory[ix]; pending<=2+cycles%5;
      end
    end
  end
  task automatic reset;
    @(negedge clk); rst_n=0; req_valid=0; cfg_valid=0; rsp_ready=0;
    drop_reply=0; error_reply=0; corrupt_reply=0; stall_forever=0;
    repeat(4) @(negedge clk); rst_n=1; repeat(4) @(negedge clk);
  endtask
  task automatic command(input logic [2:0] cmd, input int obj, input logic [127:0] record_data,
                         input bit expect_error=0);
    @(negedge clk); cfg_command=cmd; cfg_object=25'(obj); cfg_record=record_data; cfg_valid=1;
    do @(posedge clk); while(!cfg_ready);
    @(negedge clk); cfg_valid=0;
    for(int n=0;n<10000;n++) begin
      @(negedge clk);
      if(cfg_done) begin
        assert(cfg_error==expect_error) else $fatal(1,"Bad command status cmd=%0d",cmd);
        return;
      end
    end
    $fatal(1,"Command timeout");
  endtask
  task automatic query(input logic [51:0] addr, input bit wr, input int host, input bit allowed);
    logic held;
    @(negedge clk); req_dpa=addr; req_write=wr; req_host=16'(host); req_valid=1;
    do @(posedge clk); while(!req_ready);
    @(negedge clk); req_valid=0;
    for(int n=0;n<1000;n++) begin
      @(negedge clk);
      if(rsp_valid) begin
        held=rsp_allow;
        repeat(7) begin
          @(negedge clk);
          assert(rsp_valid && rsp_allow==held && !req_ready && !cfg_ready)
            else $fatal(1,"Response changed under backpressure");
        end
        assert(rsp_allow==allowed) else $fatal(1,"Permission mismatch addr=%h write=%0d host=%0d",addr,wr,host);
        rsp_ready=1; @(negedge clk); rsp_ready=0; requests++; return;
      end
    end
    $fatal(1,"Query timeout");
  endtask
  task automatic start_fault_query;
    @(negedge clk); req_dpa=0; req_write=0; req_host=1; req_valid=1;
    do @(posedge clk); while(!req_ready);
    @(negedge clk); req_valid=0;
    for(int n=0;n<200;n++) begin
      @(negedge clk);
      if(fault) return;
    end
    $fatal(1,"Failed to latch metadata fault");
  endtask
  logic [31:0] rng=32'h714d3ae9;
  function automatic int rand32;
    rng=rng^(rng<<13); rng=rng^(rng>>17); rng=rng^(rng<<5); return int'(rng);
  endfunction
  initial begin
    int before_read, obj, offset, host;
    bit wr, expected;
    object_record_t record_data;
    for(int i=0;i<64;i++) memory[i]=0;
    template_record='0; template_record.valid=1; template_record.read_allowed=1;
    template_record.write_allowed=1; template_record.host_id=1;
    template_record.upper=1024; template_record.generation=1;
    reset();
    query(0,0,1,0); // reset denies even if old DDR metadata survived
    command(OBJ_INIT,0,template_record);
    assert(armed && !fault && memory_writes==64 && memory_reads==64) else $fatal(1,"Incomplete init/readback");
    for(int i=0;i<256;i++) begin reference_record[i]=template_record; reference_record[i].object_id=25'(i); end
    before_read=memory_reads;
    query(0,0,1,1); query(64,1,1,1); query(1024,0,1,1);
    assert(memory_reads==before_read+1 && hits==2 && misses==1 && fills==1)
      else $fatal(1,"Four-record line coalescing/cache accounting");
    query(8192,0,1,1); query(0,0,1,1); // same direct-mapped index, distinct full tag
    assert(memory_reads==before_read+3) else $fatal(1,"Cache conflict/tag mismatch");
    query(PAYLOAD,0,1,0); query(PAYLOAD,1,1,0); query(52'h800000000,0,1,0);
    query(1,0,1,0); query(0,0,2,0);
    record_data=template_record; record_data.valid=0;
    command(OBJ_UPDATE,0,record_data); reference_record[0]=record_data;
    query(0,0,1,0); query(0,1,1,0); query(1024,1,1,1);
    record_data=template_record;
    command(OBJ_CHECK,0,record_data);
    assert(cfg_readback==0) else $fatal(1,"Management probe bypassed revocation");
    command(OBJ_CHECK,1,record_data);
    assert(cfg_readback==1) else $fatal(1,"Management probe lost allowed neighbour");
    record_data=template_record; record_data.read_allowed=0; record_data.lower=64; record_data.upper=128;
    command(OBJ_UPDATE,0,record_data);
    query(0,1,1,0); query(64,0,1,0); query(64,1,1,1); query(128,1,1,0);
    cfg_quiesced=0; command(OBJ_UPDATE,0,template_record,1); cfg_quiesced=1;
    query(0,0,1,0); // rejected live update cannot widen permission
    command(OBJ_INIT,0,template_record);
    for(int i=0;i<256;i++) begin reference_record[i]=template_record; reference_record[i].object_id=25'(i); end
    for(int k=0;k<2000;k++) begin
      obj=rand32()&255; offset=(rand32()&15)*64; wr=1'(rand32()); host=1+(rand32()&1);
      if(k%13==0) begin
        record_data=template_record; record_data.valid=1'(rand32());
        record_data.read_allowed=1'(rand32()); record_data.write_allowed=1'(rand32());
        record_data.host_id=16'(1+(rand32()&1)); record_data.lower=64;
        record_data.upper=960; record_data.generation=32'(k+2);
        command(OBJ_UPDATE,obj,record_data); record_data.object_id=25'(obj); reference_record[obj]=record_data;
      end
      record_data=reference_record[obj];
      expected=record_data.valid && record_data.host_id==host &&
        (wr ? record_data.write_allowed : record_data.read_allowed) &&
        offset>=record_data.lower && offset+64<=record_data.upper;
      query(52'(obj*1024+offset),wr,host,expected);
    end
    command(OBJ_READ,255,0);
    reference_record[255].check_bits=object_crc31(reference_record[255][96:0]);
    assert(cfg_readback==128'(reference_record[255])) else $fatal(1,"Readback did not preserve adjacent records");
    $display("OBJECT_CEU_FUNCTIONAL_PASS requests=%0d hits=%0d misses=%0d fills=%0d invalidations=%0d",requests,hits,misses,fills,invalidations);
    // Metadata wrong identity, reserved bits and invalid bounds fail closed.
    command(OBJ_INIT,0,template_record);
    memory[0][24:0]=25'd1; query(0,0,1,0);
    command(OBJ_INVALIDATE,0,0); memory[0][24:0]=0; memory[0][127]=~memory[0][127]; query(0,0,1,0);
    command(OBJ_INVALIDATE,0,0); memory[0][127]=~memory[0][127]; memory[0][64:54]=2047; query(0,0,1,0);
    // Every individual bit of one complete record must be detected, including
    // flips that could otherwise widen rights, bounds or trusted-host binding.
    command(OBJ_INIT,0,template_record);
    for(int bit_index=0;bit_index<128;bit_index++) begin
      command(OBJ_INVALIDATE,0,0);
      memory[0][bit_index]=~memory[0][bit_index]; query(0,0,1,0);
      memory[0][bit_index]=~memory[0][bit_index];
    end
    for(int mode=0;mode<3;mode++) begin
      reset(); command(OBJ_INIT,0,template_record);
      drop_reply=mode==0; error_reply=mode==1; stall_forever=mode==2;
      start_fault_query();
      assert(!armed && !req_ready && !cfg_ready) else $fatal(1,"Fault did not close admission");
      drop_reply=0; stall_forever=0; mem_rsp_valid=1; mem_error=0; mem_rdata='1;
      repeat(100) begin @(negedge clk); assert(fault && !req_ready && !rsp_allow) else $fatal(1,"Late response reused"); end
      mem_rsp_valid=0;
    end
    reset(); corrupt_reply=1;
    command(OBJ_INIT,0,template_record,1);
    assert(fault && !armed) else $fatal(1,"Corrupt readback accepted");
    $display("OBJECT_CEU_FAULT_PASS DDR_error request_timeout response_timeout late_reply malformed_tag bounds readback_corruption CRC_all_128_single_bit_flips");
    $display("tb_capcxl_object_ceu: PASS"); $finish;
  end
  initial begin #10000000; $fatal(1,"Global timeout"); end
endmodule
