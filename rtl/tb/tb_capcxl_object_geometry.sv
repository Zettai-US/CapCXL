`timescale 1ns/1ps
// Full 32 GiB geometry with sparse external storage. Management writes cover
// all object-index address bits and the final non-power-of-two table entries.
// The cache/control stress test uses a smaller table for exhaustive init.
module tb_capcxl_object_geometry;
  import capcxl_object_pkg::*;
  logic clk=0, rst_n=0;
  always #2 clk=~clk;
  logic cfg_valid=0;
  logic [1:0] cfg_ready, cfg_done, cfg_error, armed, fault;
  logic [2:0] cfg_command=OBJ_UPDATE;
  logic [24:0] cfg_object=0;
  logic [127:0] cfg_record=0;
  logic [1:0][127:0] cfg_readback;
  logic [1:0] mem_valid, mem_ready, mem_write, mem_rsp_valid=0, mem_rsp_ready;
  logic [1:0][51:0] mem_address;
  logic [1:0][511:0] mem_wdata, mem_rdata=0;
  logic [1:0][63:0] mem_wstrb;
  logic [511:0] storage[2][longint unsigned];
  int writes=0, reads=0, ticks=0;
  for(genvar c=0;c<2;c++) begin : g
    capcxl_object_ceu #(.SLICE(c), .CACHE_LINES(2)) dut (
      .clk, .rst_n, .req_valid(1'b0), .req_ready(), .req_dpa(52'b0),
      .req_write(1'b0), .req_host(16'd1), .rsp_valid(), .rsp_ready(1'b1), .rsp_allow(),
      .cfg_valid, .cfg_ready(cfg_ready[c]), .cfg_quiesced(1'b1),
      .cfg_command, .cfg_object, .cfg_record, .cfg_done(cfg_done[c]),
      .cfg_error(cfg_error[c]), .cfg_readback(cfg_readback[c]), .idle(), .armed(armed[c]), .fault(fault[c]),
      .lookups(), .hits(), .misses(), .fills(), .denied(), .invalidations(),
      .mem_valid(mem_valid[c]), .mem_ready(mem_ready[c]), .mem_write(mem_write[c]),
      .mem_address(mem_address[c]), .mem_wdata(mem_wdata[c]), .mem_wstrb(mem_wstrb[c]),
      .mem_rsp_valid(mem_rsp_valid[c]), .mem_rsp_ready(mem_rsp_ready[c]),
      .mem_rdata(mem_rdata[c]), .mem_error(1'b0)
    );
    assign mem_ready[c]=rst_n && !mem_rsp_valid[c] && (ticks+c)%7>2;
  end
  always @(posedge clk) begin
    ticks<=ticks+1;
    for(int c=0;c<2;c++) begin
      if(mem_rsp_valid[c] && mem_rsp_ready[c]) mem_rsp_valid[c]<=0;
      if(mem_valid[c] && mem_ready[c]) begin
        longint unsigned expected_address;
        expected_address=64'd33317453824+(64'(cfg_object)/4)*128+64'(c)*64;
        assert(mem_address[c]==expected_address && {12'b0,mem_address[c]}+64'd64<=64'd34358624256)
          else $fatal(1,"Full-geometry address/replica overflow object=%0d got=%h expected=%h",cfg_object,mem_address[c],expected_address);
        if(!storage[c].exists(expected_address)) storage[c][expected_address]=0;
        if(mem_write[c]) begin
          for(int b=0;b<64;b++) if(mem_wstrb[c][b]) storage[c][expected_address][b*8+:8]=mem_wdata[c][b*8+:8];
          writes++;
        end else reads++;
        mem_rdata[c]<=storage[c][expected_address]; mem_rsp_valid[c]<=1;
      end
    end
  end
  task automatic update_object(input int object_id);
    logic [1:0] done=0;
    object_record_t got;
    @(negedge clk); cfg_object=25'(object_id); cfg_valid=1;
    @(posedge clk); assert(&cfg_ready) else $fatal(1,"Command not ready");
    @(negedge clk); cfg_valid=0;
    for(int n=0;n<1000;n++) begin
      @(negedge clk); done|=cfg_done;
      if(&done) begin
        assert(cfg_error==0 && fault==0 && armed==0 && cfg_readback[0]==cfg_readback[1])
          else $fatal(1,"High-geometry command failed");
        got=object_record_t'(cfg_readback[0]);
        assert(got.object_id==object_id && got[96:25]==cfg_record[96:25] &&
               got.check_bits==object_crc31(got[96:0])) else $fatal(1,"High metadata record lost fields");
        return;
      end
    end
    $fatal(1,"Geometry command timeout");
  endtask
  initial begin
    object_record_t descriptor;
    descriptor=0; descriptor.valid=1; descriptor.host_id=1;
    descriptor.read_allowed=1; descriptor.write_allowed=1;
    descriptor.upper=1024; descriptor.generation=32'h9a710006;
    cfg_record=descriptor;
    repeat(4) @(negedge clk); rst_n=1; repeat(4) @(negedge clk);
    for(int b=0;b<25;b++) update_object(1<<b);
    for(int k=0;k<4;k++) update_object(k);
    for(int k=32536572;k<32536576;k++) update_object(k);
    assert(writes==66 && reads==66) else $fatal(1,"Incomplete geometry sweep");
    $display("OBJECT_GEOMETRY_PASS raw_bytes=34359738368 payload_bytes=33317453824 metadata_bytes=1041170432 objects=32536576 records=33 replicas=2");
    $display("tb_capcxl_object_geometry: PASS"); $finish;
  end
  initial begin #1000000; $fatal(1,"Global timeout"); end
endmodule
