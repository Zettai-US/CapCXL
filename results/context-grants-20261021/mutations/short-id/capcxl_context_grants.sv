`timescale 1ns/1ps
// Two ingress-bound identities and two CEUs share ONE fixed-record directory.
// Ports, configuration and fence ACKs are TRUSTED HARDWARE interfaces. This
// module does not authenticate an OS-supplied PID or implement a native CXL link.
module capcxl_context_grants #(
  parameter int OBJECTS=16, TIMEOUT_CYCLES=65536
)(
  input logic clk, rst_n, freeze, backend_fault,
  input logic [1:0] fence_ack,
  input logic [1:0][63:0] ack_domain, ack_epoch,
  input logic [1:0][63:0] ack_fence,
  output logic [63:0] fence_sequence,
  output logic quiesced, fault,
  output logic [63:0] domain, epoch,
  output logic [1:0][63:0] context_id,
  // Privileged provisioner only; keys/regions are selected by a trusted manager.
  input logic cfg_valid,
  output logic cfg_ready, cfg_done, cfg_error,
  input logic cfg_init, cfg_owner,
  input logic [63:0] cfg_domain, cfg_base, cfg_extent,
  input logic [1:0][63:0] cfg_context_id,
  input logic [127:0] cfg_key,
  input logic [1:0] cfg_rights,
  // GRANT=0 adds R/W, WITHDRAW=1 removes the recipient, DESTROY=2 retires key.
  // Source is the physical port. No caller-controlled source-ID field exists.
  input logic [1:0] ctl_valid,
  output logic [1:0] ctl_ready,
  input logic [1:0][1:0] ctl_command, ctl_rights,
  input logic [1:0][127:0] ctl_key,
  input logic [1:0][63:0] ctl_target, ctl_domain, ctl_epoch, ctl_txn,
  output logic [1:0] ctl_rsp_valid,
  input logic [1:0] ctl_rsp_ready,
  output logic [1:0][2:0] ctl_status,
  output logic [1:0][63:0] ctl_rsp_txn, ctl_rsp_epoch,
  input logic [1:0] req_valid,
  output logic [1:0] req_ready,
  input logic [1:0][511:0] req_header, req_data,
  output logic [1:0] rsp_valid,
  input logic [1:0] rsp_ready,
  output logic [1:0][511:0] rsp_header, rsp_data,
  output logic [1:0][2:0] rsp_status,
  // Two ordered backend lanes must reach the SAME canonical coherent memory.
  output logic [1:0] mem_valid,
  input logic [1:0] mem_ready,
  output logic [1:0][63:0] mem_address,
  output logic [1:0] mem_write,
  output logic [1:0][511:0] mem_wdata,
  input logic [1:0] mem_rsp_valid,
  output logic [1:0] mem_rsp_ready,
  input logic [1:0][511:0] mem_rdata,
  input logic [1:0] mem_error
);
  import capcxl_key_transport_pkg::*;
  // Little-endian serialized offsets: key 0, base 16, extent 24, serial 32,
  // read mask 48, write mask 50, flags 52 (used/live), owner context ID 56.
  // Only mask bits 0 and 1 are implemented. Other bits remain zero.
  typedef struct packed {
    logic [63:0] owner;
    logic [31:0] flags;
    logic [15:0] write_mask, read_mask;
    logic [127:0] serial;
    logic [63:0] extent, base;
    logic [127:0] key;
  } record_t;
  record_t records[OBJECTS];
  logic [127:0] serial;
  logic manager_fault, turn, selected, was_frozen;
  logic [1:0] ack_latched;
  logic [1:0] ceu_idle, ceu_fault, admit, ack_current, policy_valid;
  logic [1:0][127:0] lookup_key;
  logic [1:0][63:0] policy_base, policy_extent, last_ctl_txn;
  logic [1:0][1:0] policy_rights;
  logic all_idle, seen_key;
  logic [64:0] cfg_top;
  int free_index, ctl_index, target_index;
  assign fault=manager_fault || (|ceu_fault) || backend_fault;
  assign all_idle=(&ceu_idle) && !(|ctl_rsp_valid);
  assign cfg_top={1'b0,cfg_base}+{1'b0,cfg_extent};
  for(genvar p=0;p<2;p++) begin : g_context
    assign ack_current[p]=was_frozen && fence_ack[p] && ack_domain[p]==domain &&
      ack_epoch[p]==epoch && ack_fence[p]==fence_sequence;
    // During freeze, old traffic/dirty writebacks may drain until this ingress
    // ACKs. The peer's ACK must never block that drain or stand in for ours.
    assign admit[p]=(freeze || (!(|ctl_valid) && !cfg_valid)) &&
      !(freeze && (ack_current[p] || ack_latched[p]));
    capcxl_context_ceu #(.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) ceu (
      .clk, .rst_n, .admit(admit[p]), .domain_fault(fault), .domain, .epoch,
      .idle(ceu_idle[p]), .fault(ceu_fault[p]),
      .req_valid(req_valid[p]), .req_ready(req_ready[p]),
      .req_header(req_header[p]), .req_data(req_data[p]),
      .rsp_valid(rsp_valid[p]), .rsp_ready(rsp_ready[p]),
      .rsp_header(rsp_header[p]), .rsp_data(rsp_data[p]), .rsp_status(rsp_status[p]),
      .lookup_key(lookup_key[p]), .policy_valid(policy_valid[p]),
      .policy_base(policy_base[p]), .policy_extent(policy_extent[p]), .policy_rights(policy_rights[p]),
      .mem_valid(mem_valid[p]), .mem_ready(mem_ready[p]), .mem_address(mem_address[p]),
      .mem_write(mem_write[p]), .mem_wdata(mem_wdata[p]),
      .mem_rsp_valid(mem_rsp_valid[p]), .mem_rsp_ready(mem_rsp_ready[p]),
      .mem_rdata(mem_rdata[p]), .mem_error(mem_error[p]));
  end
  assign quiesced=rst_n && freeze && (&ack_current) && all_idle && !fault;
  assign cfg_ready=quiesced && !(|ctl_valid);
  always_comb begin
    selected=ctl_valid[turn] ? turn : !turn;
    free_index=-1; ctl_index=-1; target_index=-1; seen_key=0;
    policy_valid=0; policy_base=0; policy_extent=0; policy_rights=0;
    for(int i=0;i<OBJECTS;i++) begin
      if(!records[i].flags[0] && free_index<0) free_index=i;
      if(records[i].flags[0] && records[i].key==cfg_key) seen_key=1;
      if(records[i].flags[1] && records[i].key==ctl_key[selected]) ctl_index=i;
      for(int p=0;p<2;p++) begin
        if(records[i].flags[1] && records[i].key==lookup_key[p]) begin
          policy_valid[p]=1; policy_base[p]=records[i].base; policy_extent[p]=records[i].extent;
          policy_rights[p]={records[i].write_mask[p],records[i].read_mask[p]};
        end
      end
    end
    for(int p=0;p<2;p++) if(context_id[p][31:0]==ctl_target[selected][31:0]) target_index=p;
    ctl_ready=0;
    if(rst_n && domain!=0 && all_idle && !fault && !cfg_valid && (|ctl_valid)) begin
      if(ctl_command[selected]==0 ? !freeze : quiesced) ctl_ready[selected]=1;
    end
  end
  initial begin
    assert(OBJECTS>=2 && $bits(record_t)==512) else $fatal(1,"Invalid context directory geometry");
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      domain<=0; epoch<=0; context_id<=0; serial<=0; manager_fault<=0; turn<=0;
      was_frozen<=0; fence_sequence<=0; ack_latched<=0;
      cfg_done<=0; cfg_error<=0; ctl_rsp_valid<=0; ctl_status<=0;
      ctl_rsp_txn<=0; ctl_rsp_epoch<=0; last_ctl_txn<=0;
      for(int i=0;i<OBJECTS;i++) records[i]<='0;
    end else begin
      if(backend_fault) manager_fault<=1;
      was_frozen<=freeze;
      if(!freeze) ack_latched<=0;
      else begin
        ack_latched<=ack_latched | ack_current;
        if(!was_frozen) begin
          if(fence_sequence=='1) manager_fault<=1;
          else fence_sequence<=fence_sequence+1'b1;
        end
      end
      cfg_done<=0;
      for(int p=0;p<2;p++) if(ctl_rsp_valid[p] && ctl_rsp_ready[p]) ctl_rsp_valid[p]<=0;
      if(cfg_valid && cfg_ready) begin
        cfg_done<=1; cfg_error<=1;
        if(cfg_init) begin
          if(domain==0 && cfg_domain!=0 && cfg_context_id[0]!=0 && cfg_context_id[1]!=0 &&
              cfg_context_id[0]!=cfg_context_id[1]) begin
            domain<=cfg_domain; epoch<=1; context_id<=cfg_context_id; cfg_error<=0;
          end
        end else if(domain!=0 && cfg_key!=0 && !seen_key && free_index>=0 && cfg_rights!=0 &&
            cfg_extent!=0 && cfg_base[5:0]==0 && cfg_extent[5:0]==0 &&
            cfg_base[63:52]==0 && cfg_top<=65'h10000000000000) begin
          if(serial=='1) manager_fault<=1;
          else begin
            records[free_index].key<=cfg_key; records[free_index].base<=cfg_base;
            records[free_index].extent<=cfg_extent; records[free_index].serial<=serial+1'b1;
            records[free_index].owner<=context_id[cfg_owner]; records[free_index].flags<=3;
            records[free_index].read_mask<=cfg_rights[0] ? (16'b1<<cfg_owner) : 16'b0;
            records[free_index].write_mask<=cfg_rights[1] ? (16'b1<<cfg_owner) : 16'b0;
            serial<=serial+1'b1; cfg_error<=0;
          end
        end
      end
      if(ctl_valid[selected] && ctl_ready[selected]) begin
        ctl_rsp_valid[selected]<=1; ctl_rsp_txn[selected]<=ctl_txn[selected];
        ctl_rsp_epoch[selected]<=epoch; ctl_status[selected]<=CKT_PROTOCOL; turn<=!selected;
        if(ctl_domain[selected]==domain && ctl_epoch[selected]==epoch &&
            ctl_txn[selected]>last_ctl_txn[selected] && ctl_key[selected]!=0) begin
          last_ctl_txn[selected]<=ctl_txn[selected]; ctl_status[selected]<=CKT_DENIED;
          if(ctl_index>=0 && records[ctl_index].owner==context_id[selected]) begin
            case(ctl_command[selected])
              0: if(target_index>=0 && ctl_rights[selected]!=0 &&
                  (!ctl_rights[selected][0] || records[ctl_index].read_mask[int'(selected)]) &&
                  (!ctl_rights[selected][1] || records[ctl_index].write_mask[int'(selected)])) begin
                // Additive grant; reduction must use the fenced WITHDRAW path.
                records[ctl_index].read_mask[target_index]<=records[ctl_index].read_mask[target_index] | ctl_rights[selected][0];
                records[ctl_index].write_mask[target_index]<=records[ctl_index].write_mask[target_index] | ctl_rights[selected][1];
                ctl_status[selected]<=CKT_OK;
              end
              1,2: if(ctl_rights[selected]==0 && (ctl_command[selected]==2 ?
                    ctl_target[selected]==0 : (target_index>=0 && target_index!=int'(selected)))) begin
                if(epoch=='1) manager_fault<=1;
                else begin
                  if(ctl_command[selected]==2) records[ctl_index].flags[1]<=0;
                  else begin
                    records[ctl_index].read_mask[target_index]<=0;
                    records[ctl_index].write_mask[target_index]<=0;
                  end
                  epoch<=epoch+1'b1; ctl_rsp_epoch[selected]<=epoch+1'b1;
                  ctl_status[selected]<=CKT_OK;
                end
              end
              default: ctl_status[selected]<=CKT_PROTOCOL;
            endcase
          end
        end
      end
    end
  end
endmodule
