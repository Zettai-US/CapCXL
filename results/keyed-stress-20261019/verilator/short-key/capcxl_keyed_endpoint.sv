`timescale 1ns/1ps
// Full-key bearer directory and transport decoder. Only trusted management
// provisions keys; copies confer equal authority independent of source channel.
// Tombstones are never reused until a whole-domain reset/re-establishment.
module capcxl_keyed_endpoint #(
  parameter int GRANTS=16, HOSTS=2, TIMEOUT_CYCLES=65536,
  parameter int HW=$clog2(HOSTS)
)(
  input logic clk, rst_n, quiesced,
  input logic cfg_valid,
  output logic cfg_ready, cfg_done, cfg_error,
  input logic [1:0] cfg_command,
  input logic [63:0] cfg_domain, cfg_base, cfg_extent,
  input logic [127:0] cfg_key,
  input logic [1:0] cfg_rights,
  output logic [63:0] domain, epoch,
  output logic idle, fault,
  input logic req_valid,
  output logic req_ready,
  input logic [HW-1:0] req_channel,
  input logic [511:0] req_header, req_data,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [HW-1:0] rsp_channel,
  output logic [511:0] rsp_header, rsp_data,
  output logic [2:0] rsp_status,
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
  logic [GRANTS-1:0] used, live;
  logic [127:0] keys[GRANTS];
  logic [63:0] bases[GRANTS], extents[GRANTS];
  logic [1:0] rights[GRANTS];
  logic [63:0] last_txn[HOSTS];
  ckt_request_t incoming, request_q;
  logic [511:0] data_q;
  int match_index, free_index, cfg_index;
  logic seen_key, check_ready, check_rsp, check_fault;
  logic [3:0] check_reason;
  logic [63:0] checked_address;
  logic [$clog2(TIMEOUT_CYCLES+1)-1:0] timer;
  logic [64:0] cfg_top;
  logic drain_mem;
  assign incoming=ckt_decode(req_header);
  assign cfg_top={1'b0,cfg_base}+{1'b0,cfg_extent};
  always_comb begin
    match_index=-1; free_index=-1; cfg_index=-1; seen_key=0;
    for(int i=0;i<GRANTS;i++) begin
      if(live[i] && keys[i][5:0]==request_q.key[5:0]) match_index=i;
      if(!used[i] && free_index==-1) free_index=i;
      if(used[i] && keys[i]==cfg_key) begin seen_key=1; if(live[i]) cfg_index=i; end
    end
  end
  assign idle=state==IDLE;
  assign cfg_ready=rst_n && quiesced && idle && !fault;
  assign req_ready=rst_n && idle && !cfg_valid && !fault && domain!=0;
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
    .cap_tag(match_index>=0), .cap_sealed(1'b0),
    .cap_base(match_index>=0 ? bases[match_index] : 64'b0),
    .cap_top(match_index>=0 ? {1'b0,bases[match_index]}+{1'b0,extents[match_index]} : 65'b0),
    .cap_perms(match_index>=0 ? {1'b0,rights[match_index]} : 3'b0),
    .cap_epoch(request_q.epoch[31:0]), .current_epoch(epoch[31:0]),
    .rsp_valid(check_rsp), .rsp_ready(state==CHECK_WAIT || fault),
    .rsp_addr(checked_address), .rsp_fault(check_fault), .rsp_reason(check_reason));
  task automatic lock_fault;
    fault<=1; rsp_status<=CKT_PROTOCOL; rsp_data<=0; state<=RESPONSE;
    // Preserve a stalled memory request across timeout; the interface has no
    // cancel signal. A timed-out write can still commit. Never ACK a fence.
    if(state==MEMORY_SEND && !mem_ready) drain_mem<=1;
  endtask
  initial begin
    assert(GRANTS>=2 && HOSTS>=2 && TIMEOUT_CYCLES>=16) else $fatal(1,"Invalid keyed endpoint geometry");
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      state<=IDLE; used<=0; live<=0; domain<=0; epoch<=0; fault<=0;
      cfg_done<=0; cfg_error<=0; request_q<='0; data_q<=0; timer<=0;
      drain_mem<=0;
      rsp_channel<=0; rsp_header<=0; rsp_data<=0; rsp_status<=CKT_OK;
      for(int i=0;i<HOSTS;i++) last_txn[i]<=0;
      for(int i=0;i<GRANTS;i++) begin keys[i]<=0; bases[i]<=0; extents[i]<=0; rights[i]<=0; end
    end else begin
      if(drain_mem && mem_ready) drain_mem<=0;
      cfg_done<=0;
      if(cfg_valid && cfg_ready) begin
        cfg_done<=1; cfg_error<=1;
        case(cfg_command)
          CKT_INIT: if(domain==0 && cfg_domain!=0) begin domain<=cfg_domain; epoch<=1; cfg_error<=0; end
          CKT_MINT: if(domain!=0 && cfg_key!=0 && !seen_key && free_index>=0 &&
              cfg_rights!=0 && cfg_extent!=0 && cfg_base[5:0]==0 && cfg_extent[5:0]==0 &&
              cfg_base[63:52]==0 && cfg_top<=65'h10000000000000) begin
            used[free_index]<=1; live[free_index]<=1; keys[free_index]<=cfg_key;
            bases[free_index]<=cfg_base; extents[free_index]<=cfg_extent;
            rights[free_index]<=cfg_rights; cfg_error<=0;
          end
          CKT_REVOKE: if(domain!=0 && cfg_index>=0) begin
            if(epoch==64'hffff_ffff_ffff_ffff) fault<=1;
            else begin live[cfg_index]<=0; epoch<=epoch+1'b1; cfg_error<=0; end
          end
          default: cfg_error<=1;
        endcase
      end
      if(state!=IDLE && state!=RESPONSE) begin
        if(timer==$bits(timer)'(TIMEOUT_CYCLES-1)) lock_fault();
        else timer<=timer+1'b1;
      end
      if(state==IDLE || state==RESPONSE || timer!=$bits(timer)'(TIMEOUT_CYCLES-1)) case(state)
        IDLE: begin
          timer<=0;
          if(req_valid && req_ready) begin
            request_q<=incoming; data_q<=req_data; rsp_header<=req_header;
            rsp_channel<=req_channel; rsp_data<=0; rsp_status<=CKT_PROTOCOL;
            state<=RESPONSE;
            if(ckt_well_formed(req_header) && int'(req_channel)<HOSTS &&
                incoming.domain==domain && incoming.epoch==epoch &&
                incoming.txn>last_txn[req_channel] &&
                (incoming.op==CKT_WRITE || req_data==0)) begin
              last_txn[req_channel]<=incoming.txn;
              state<=CHECK_SEND;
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
endmodule
