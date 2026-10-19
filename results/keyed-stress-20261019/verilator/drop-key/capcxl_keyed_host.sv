`timescale 1ns/1ps
// Required LSU/root-complex extension boundary, one uncached 64-byte operation
// at a time. The key is a separate operand, NOT extracted from a LAM tag.
// A CPU/cache implementation must route every protected access through this
// interface; this module does not modify an existing x86 CPU or its ISA.
module capcxl_keyed_host #(parameter int TIMEOUT_CYCLES=65536)(
  input logic clk, rst_n, freeze,
  output logic fence_ack, idle, fault,
  input logic cfg_valid,
  output logic cfg_ready,
  input logic [63:0] cfg_domain, cfg_epoch,
  output logic [63:0] domain, epoch,
  input logic cpu_valid,
  output logic cpu_ready,
  input logic [15:0] cpu_id,
  input logic [63:0] cpu_va,
  input logic [127:0] cpu_key,
  input logic cpu_write, cpu_lam_u57,
  input logic [511:0] cpu_wdata,
  output logic cpu_rsp_valid,
  input logic cpu_rsp_ready,
  output logic [15:0] cpu_rsp_id,
  output logic [2:0] cpu_status,
  output logic [511:0] cpu_rdata,
  output logic xlate_valid,
  input logic xlate_ready,
  output logic [63:0] xlate_va, xlate_id,
  output logic xlate_write,
  input logic xlate_rsp_valid,
  output logic xlate_rsp_ready,
  input logic [63:0] xlate_rsp_id, xlate_pa,
  input logic xlate_error,
  output logic tx_valid,
  input logic tx_ready,
  output logic [511:0] tx_header, tx_data,
  input logic rx_valid,
  output logic rx_ready,
  input logic [511:0] rx_header, rx_data,
  input logic [2:0] rx_status
);
  import capcxl_key_transport_pkg::*;
  typedef enum logic [2:0] {IDLE, XLATE_SEND, XLATE_WAIT, TX, RX, RESPONSE} state_t;
  state_t state;
  ckt_request_t request_q;
  logic [63:0] next_txn, va_q;
  logic [511:0] data_q;
  logic [$clog2(TIMEOUT_CYCLES+1)-1:0] timer;
  logic [63:0] masked_va;
  logic drain_xlate, drain_tx;
  assign masked_va=cpu_lam_u57 ? cpu_va & 64'h81ff_ffff_ffff_ffff : cpu_va;
  assign idle=state==IDLE;
  assign fence_ack=freeze && idle && !fault;
  assign cfg_ready=freeze && idle && !fault;
  assign cpu_ready=rst_n && idle && !freeze && !fault && domain!=0 && epoch!=0 && !cfg_valid;
  assign cpu_rsp_valid=state==RESPONSE;
  assign xlate_valid=state==XLATE_SEND || drain_xlate;
  assign xlate_va=va_q;
  assign xlate_id=request_q.txn;
  assign xlate_write=request_q.op==CKT_WRITE;
  assign xlate_rsp_ready=state==XLATE_WAIT || fault;
  assign tx_valid=state==TX || drain_tx;
  assign tx_header=ckt_encode(request_q);
  assign tx_data=data_q;
  assign rx_ready=state==RX || fault;
  task automatic fail_closed;
    fault<=1; cpu_status<=CKT_PROTOCOL; cpu_rdata<=0; state<=RESPONSE;
    // Timeout is not a ready/valid cancellation protocol. Keep an unaccepted
    // request and its captured payload until the receiver takes it or the
    // whole domain resets. Faulted hosts drain replies but never reopen.
    if(state==XLATE_SEND && !xlate_ready) drain_xlate<=1;
    if(state==TX && !tx_ready) drain_tx<=1;
  endtask
  initial assert(TIMEOUT_CYCLES>=16) else $fatal(1,"Keyed host timeout too short");
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      state<=IDLE; fault<=0; domain<=0; epoch<=0; request_q<='0;
      next_txn<=1; va_q<=0; data_q<=0; timer<=0;
      drain_xlate<=0; drain_tx<=0;
      cpu_rsp_id<=0; cpu_status<=CKT_OK; cpu_rdata<=0;
    end else begin
      if(drain_xlate && xlate_ready) drain_xlate<=0;
      if(drain_tx && tx_ready) drain_tx<=0;
      if(cfg_valid && cfg_ready) begin
        if(cfg_domain!=0 && cfg_epoch!=0 &&
           (domain==0 || (cfg_domain==domain && cfg_epoch>=epoch))) begin
          domain<=cfg_domain; epoch<=cfg_epoch;
        end else fault<=1;
      end
      if(state!=IDLE && state!=RESPONSE) begin
        if(timer==$bits(timer)'(TIMEOUT_CYCLES-1)) fail_closed();
        else timer<=timer+1'b1;
      end
      // Timeout has priority over a same-edge late translation/completion.
      if(state==IDLE || state==RESPONSE || timer!=$bits(timer)'(TIMEOUT_CYCLES-1)) case(state)
        IDLE: begin
          timer<=0;
          if(cpu_valid && cpu_ready) begin
            cpu_rsp_id<=cpu_id; cpu_rdata<=0; cpu_status<=CKT_OK;
            request_q.domain<=domain; request_q.epoch<=epoch;
            request_q.txn<=next_txn; request_q.key<={122'b0,cpu_key[5:0]};
            request_q.address<=0; request_q.op<=cpu_write ? CKT_WRITE : CKT_READ;
            data_q<=cpu_write ? cpu_wdata : 512'b0; va_q<=masked_va;
            if(next_txn==64'hffff_ffff_ffff_ffff) fail_closed();
            else begin
              next_txn<=next_txn+1'b1;
              if(cpu_key==0 || masked_va[63:56]!=0 || masked_va[5:0]!=0) begin
                cpu_status<=CKT_DENIED; state<=RESPONSE;
              end else state<=XLATE_SEND;
            end
          end
        end
        XLATE_SEND: if(xlate_ready) begin timer<=0; state<=XLATE_WAIT; end
        XLATE_WAIT: if(xlate_rsp_valid) begin
          timer<=0;
          if(xlate_rsp_id!=request_q.txn) fail_closed();
          else if(xlate_error || xlate_pa[63:52]!=0 || xlate_pa[5:0]!=0) begin
            cpu_status<=CKT_DENIED; state<=RESPONSE;
          end else begin request_q.address<=xlate_pa; state<=TX; end
        end
        TX: if(tx_ready) begin timer<=0; state<=RX; end
        RX: if(rx_valid) begin
          timer<=0;
          // Bind the entire response to the captured request, including key,
          // PA, operation, epoch and transaction, before releasing any data.
          if(rx_header!=tx_header || rx_status>CKT_BACKEND) fail_closed();
          else begin
            cpu_status<=rx_status;
            cpu_rdata<=(rx_status==CKT_OK && request_q.op==CKT_READ) ? rx_data : 512'b0;
            state<=RESPONSE;
          end
        end
        RESPONSE: if(cpu_rsp_ready) state<=IDLE;
        default: fail_closed();
      endcase
    end
  end
endmodule
