`timescale 1ns/1ps
module tb_capcxl_cheri_pipeline;
  logic clk=0, rst_n=0;
  always #5 clk=~clk;
  logic offer=0, req_valid, req_ready, reference_ready;
  logic [63:0] req_addr=0, cap_base=0;
  logic [64:0] cap_top=0;
  logic [31:0] req_bytes=0, cap_epoch=0, current_epoch=0;
  logic [2:0] req_access=0, cap_perms=0;
  logic cap_tag=0, cap_sealed=0;
  logic rsp_valid, rsp_ready=0, rsp_fault, reference_valid, reference_fault;
  logic [63:0] rsp_addr, reference_addr;
  logic [3:0] rsp_reason, reference_reason;
  assign req_valid=offer && req_ready && reference_ready;
  capcxl_cheri_check #(.PIPELINE_BOUNDS(1)) dut (.*);
  capcxl_cheri_check reference_checker (
    .clk,.rst_n,.req_valid,.req_ready(reference_ready),.req_addr,.req_bytes,.req_access,
    .cap_tag,.cap_sealed,.cap_base,.cap_top,.cap_perms,.cap_epoch,.current_epoch,
    .rsp_valid(reference_valid),.rsp_ready(1'b1),.rsp_addr(reference_addr),
    .rsp_fault(reference_fault),.rsp_reason(reference_reason));
  typedef struct packed {logic [63:0] addr; logic fault; logic [3:0] reason;} result_t;
  result_t expected[$], held;
  logic was_blocked=0;
  int accepted=0, compared=0, denied=0, blocked=0, reset_discarded=0;
  bit [5:0] reasons=0;
  always @(posedge clk) begin
    if (!rst_n) begin
      reset_discarded+=expected.size();
      expected.delete();
      was_blocked=0;
    end else begin
      if (req_valid) accepted++;
      if (reference_valid)
        expected.push_back('{reference_addr,reference_fault,reference_reason});
      if (was_blocked)
        assert(rsp_valid && {rsp_addr,rsp_fault,rsp_reason}===held)
          else $fatal(1,"CEU_PIPELINE_STABILITY");
      if (rsp_valid && rsp_ready) begin
        result_t wanted;
        assert(expected.size()>0) else $fatal(1,"CEU_PIPELINE_UNOWNED_RESPONSE");
        wanted=expected.pop_front();
        assert({rsp_addr,rsp_fault,rsp_reason}===wanted)
          else $fatal(1,"CEU_PIPELINE_ORACLE wanted=%h actual=%h",wanted,{rsp_addr,rsp_fault,rsp_reason});
        compared++; if(rsp_fault) denied++;
        reasons[rsp_reason]=1;
      end
      was_blocked=rsp_valid && !rsp_ready;
      held='{rsp_addr,rsp_fault,rsp_reason};
      if(was_blocked) blocked++;
    end
  end
  task automatic request_fields(input int index);
    cap_tag=1; cap_sealed=0; cap_epoch=7; current_epoch=7;
    cap_base=64'h1000; cap_top=65'h2000; cap_perms=3; req_access=1;
    req_addr=64'h1000+64'(index%1024); req_bytes=64;
    case(index%16)
      1:cap_tag=0;
      2:cap_sealed=1;
      3:current_epoch=8;
      4:req_access=0;
      5:req_access=4;
      6:req_addr=64'hfff;
      7:req_addr=64'h1fff;
      8:cap_top={1'b1,64'b1};
      9:req_bytes=0;
      10:cap_base=64'h2000;
      11,12:begin
        cap_base=0;cap_top={1'b1,64'b0};req_addr=64'hffffffffffffffff;
        req_bytes=(index%16==11)?1:2;
      end
      13:begin cap_base=64'hfffffff0;cap_top=65'h100000050;req_addr=cap_base;end
      14:begin req_addr=64'h1fc0;req_access=2;end
      default:;
    endcase
  endtask
  logic [31:0] random_q=32'h8a73c295;
  initial begin
    repeat(3) @(negedge clk);rst_n=1;
    for(int i=0;i<5000;i++) begin
      @(negedge clk);
      random_q={random_q[30:0],random_q[31]^random_q[21]^random_q[1]^random_q[0]};
      offer=1; rsp_ready=random_q[1] && random_q[4];
      request_fields(i);
      if(i==1234 || i==3456) begin
        // Flush two occupied stages, then change policy immediately on reset
        // release. Neither a stale response nor old authority may survive.
        rsp_ready=0;
        repeat(4) @(negedge clk);
        rst_n=0;offer=0;
        #1;assert(!rsp_valid) else $fatal(1,"CEU_PIPELINE_RESET");
        repeat(2) @(negedge clk);
        rst_n=1;
      end
    end
    @(negedge clk);offer=0;rsp_ready=1;
    repeat(6) @(negedge clk);
    assert(expected.size()==0 && !rsp_valid && compared>1000 && denied>500 &&
           blocked>1000 && reasons==6'b111111 && reset_discarded>=2)
      else $fatal(1,"CEU_PIPELINE_COVERAGE compared=%0d denied=%0d blocked=%0d reasons=%b reset=%0d",
                  compared,denied,blocked,reasons,reset_discarded);
    $display("CEU_PIPELINE_PASS compared=%0d denied=%0d blocked=%0d reset_discarded=%0d all_reasons=1",
             compared,denied,blocked,reset_discarded);
    $finish;
  end
  initial begin #100000; $fatal(1,"CEU_PIPELINE_TIMEOUT");end
endmodule
