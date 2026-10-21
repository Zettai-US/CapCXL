`timescale 1ns/1ps
// One trusted ingress context, uncached 64-byte requests. Policy is supplied
// by the shared protected directory, never by request payload or host software.
module capcxl_context_ceu #(
  parameter int TIMEOUT_CYCLES=65536
)(
  input logic clk, rst_n, admit, domain_fault,
  input logic [63:0] domain, epoch,
  output logic idle, fault,
  input logic req_valid,
  output logic req_ready,
  input logic [511:0] req_header, req_data,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [511:0] rsp_header, rsp_data,
  output logic [2:0] rsp_status,
  output logic [127:0] lookup_key,
  input logic policy_valid,
  input logic [63:0] policy_base, policy_extent,
  input logic [1:0] policy_rights,
  output logic mem_valid,
  input logic mem_ready,
  output logic [63:0] mem_address,
  output logic mem_write,
  output logic [511:0] mem_wdata,
  input logic mem_rsp_valid,
  output logic mem_rsp_ready,
  input logic [511:0] mem_rdata,
  input logic mem_error
);
  import capcxl_key_transport_pkg::*;
  typedef enum logic [2:0] {IDLE, CHECK_SEND, CHECK_WAIT, MEMORY_SEND, MEMORY_WAIT, RESPONSE} state_t;
  state_t state;
  ckt_request_t incoming, request_q;
  logic [511:0] data_q;
  logic [63:0] last_txn, checked_address;
  logic check_ready, check_rsp, check_fault, drain_mem;
  logic [3:0] check_reason;
  logic [$clog2(TIMEOUT_CYCLES+1)-1:0] timer;
  assign incoming=ckt_decode(req_header);
  assign lookup_key=request_q.key;
  assign idle=state==IDLE;
  assign req_ready=rst_n && idle && admit && !fault && !domain_fault && domain!=0;
  assign rsp_valid=state==RESPONSE;
  assign mem_valid=state==MEMORY_SEND || drain_mem;
  assign mem_address=request_q.address;
  assign mem_write=request_q.op==CKT_WRITE;
  assign mem_wdata=data_q;
  assign mem_rsp_ready=state==MEMORY_WAIT || fault;
  capcxl_cheri_check u_checker (
    .clk, .rst_n, .req_valid(state==CHECK_SEND), .req_ready(check_ready),
    .req_addr(request_q.address), .req_bytes(32'd64),
    .req_access(request_q.op==CKT_READ ? 3'b001 : 3'b010),
    .cap_tag(policy_valid), .cap_sealed(1'b0),
    .cap_base(policy_base), .cap_top({1'b0,policy_base}+{1'b0,policy_extent}),
    .cap_perms({1'b0,policy_rights}),
    .cap_epoch(request_q.epoch[31:0]), .current_epoch(epoch[31:0]),
    .rsp_valid(check_rsp), .rsp_ready(state==CHECK_WAIT || fault),
    .rsp_addr(checked_address), .rsp_fault(check_fault), .rsp_reason(check_reason));
  task automatic lock_fault;
    fault<=1; rsp_status<=CKT_PROTOCOL; rsp_data<=0; state<=RESPONSE;
    if(state==MEMORY_SEND && !mem_ready) drain_mem<=1;
  endtask
  initial assert(TIMEOUT_CYCLES>=16) else $fatal(1,"Invalid context CEU timeout");
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      state<=IDLE; fault<=0; request_q<='0; data_q<=0; last_txn<=0;
      timer<=0; drain_mem<=0; rsp_header<=0; rsp_data<=0; rsp_status<=CKT_OK;
    end else begin
      if(drain_mem && mem_ready) drain_mem<=0;
      // Backend replies are ordered and registered: no unsolicited completion
      // may be saved and consumed as the reply to a subsequent request.
      if(mem_rsp_valid && state!=MEMORY_WAIT && !fault) begin
        fault<=1;
        if(state!=IDLE && state!=RESPONSE) lock_fault();
      end else if(state!=IDLE && state!=RESPONSE && (domain_fault ||
          timer==$bits(timer)'(TIMEOUT_CYCLES-1))) lock_fault();
      else begin
        if(state!=IDLE && state!=RESPONSE) timer<=timer+1'b1;
        case(state)
          IDLE: begin
            timer<=0;
            if(req_valid && req_ready) begin
              request_q<=incoming; data_q<=req_data; rsp_header<=req_header;
              rsp_data<=0; rsp_status<=CKT_PROTOCOL; state<=RESPONSE;
              if(ckt_well_formed(req_header) && incoming.domain==domain &&
                  incoming.epoch==epoch && incoming.txn>last_txn &&
                  (incoming.op==CKT_WRITE || req_data==0)) begin
                last_txn<=incoming.txn; state<=CHECK_SEND;
              end
            end
          end
          CHECK_SEND: if(check_ready) state<=CHECK_WAIT;
          CHECK_WAIT: if(check_rsp) begin
            timer<=0;
            if(check_fault) begin rsp_status<=CKT_DENIED; state<=RESPONSE; end
            else if(checked_address!=request_q.address) lock_fault();
            else state<=MEMORY_SEND;
          end
          MEMORY_SEND: if(mem_ready) begin timer<=0; state<=MEMORY_WAIT; end
          MEMORY_WAIT: if(mem_rsp_valid) begin
            rsp_status<=mem_error ? CKT_BACKEND : CKT_OK;
            rsp_data<=(!mem_error && request_q.op==CKT_READ) ? mem_rdata : 512'b0;
            state<=RESPONSE;
          end
          RESPONSE: if(rsp_ready) state<=IDLE;
          default: lock_fault();
        endcase
      end
    end
  end
endmodule
