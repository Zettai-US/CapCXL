`timescale 1ns/1ps

// Trusted decoded-capability frontend. Context management must drain this
// core before committing a revocation/mapping update (context_quiescent).
module capcxl_cheri_ceu #(
  parameter int unsigned TIMEOUT_CYCLES = 1024
) (
  input logic clk, rst_n,
  input logic req_valid,
  output logic req_ready,
  input logic [63:0] req_npa,
  input logic [31:0] req_bytes,
  input logic [2:0] req_access,
  input logic cap_tag, cap_sealed,
  input logic [63:0] cap_base,
  input logic [64:0] cap_top,
  input logic [2:0] cap_perms,
  input logic [31:0] cap_epoch, current_epoch,
  input logic [63:0] cfg_root, cfg_pt_base, cfg_data_base,
  input logic [64:0] cfg_pt_top, cfg_data_top,
  output logic context_quiescent,
  output logic mem_req_valid,
  input logic mem_req_ready,
  output logic [63:0] mem_req_addr,
  output logic [31:0] mem_req_id,
  input logic mem_rsp_valid,
  output logic mem_rsp_ready,
  input logic [31:0] mem_rsp_id,
  input logic [63:0] mem_rsp_data,
  input logic mem_rsp_error,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [63:0] rsp_fama,
  output logic rsp_fault,
  output logic [4:0] rsp_reason
);
  typedef enum logic [1:0] {IDLE, CHECK, WALK, SEND} state_t;
  state_t state;
  logic check_req_ready, check_valid, check_ready, check_fault;
  logic [63:0] checked_addr;
  logic [3:0] check_reason;
  logic walk_req_ready, walk_valid, walk_fault;
  logic [63:0] walk_addr;
  logic [3:0] walk_reason;
  logic [31:0] bytes, accepted_epoch;
  logic [2:0] access_type;
  logic [63:0] root, pt_base, data_base;
  logic [64:0] pt_top, data_top;

  assign req_ready = state == IDLE && check_req_ready;
  assign context_quiescent = state == IDLE;
  assign check_ready = state == CHECK && (check_fault || walk_req_ready);
  assign rsp_valid = state == SEND;

  capcxl_cheri_check u_checker (
    .clk, .rst_n, .req_valid(req_valid && state == IDLE),
    .req_ready(check_req_ready), .req_addr(req_npa), .req_bytes, .req_access,
    .cap_tag, .cap_sealed, .cap_base, .cap_top, .cap_perms, .cap_epoch, .current_epoch,
    .rsp_valid(check_valid), .rsp_ready(check_ready), .rsp_addr(checked_addr),
    .rsp_fault(check_fault), .rsp_reason(check_reason)
  );
  capcxl_fam_page_walker #(.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) walker (
    .clk, .rst_n, .req_valid(state == CHECK && check_valid && !check_fault),
    .req_ready(walk_req_ready), .req_npa(checked_addr), .req_bytes(bytes),
    .req_access(access_type), .cfg_root(root), .cfg_pt_base(pt_base), .cfg_pt_top(pt_top),
    .cfg_data_base(data_base), .cfg_data_top(data_top),
    .mem_req_valid, .mem_req_ready, .mem_req_addr, .mem_req_id,
    .mem_rsp_valid, .mem_rsp_ready, .mem_rsp_id, .mem_rsp_data, .mem_rsp_error,
    .rsp_valid(walk_valid), .rsp_ready(state == WALK), .rsp_fama(walk_addr),
    .rsp_fault(walk_fault), .rsp_reason(walk_reason)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      bytes <= 0; accepted_epoch <= 0; access_type <= 0;
      root <= 0; pt_base <= 0; pt_top <= 0; data_base <= 0; data_top <= 0;
      rsp_fama <= 0; rsp_fault <= 0; rsp_reason <= 0;
    end else begin
      case (state)
        IDLE: if (req_valid && req_ready) begin
          bytes <= req_bytes; access_type <= req_access; accepted_epoch <= current_epoch;
          root <= cfg_root; pt_base <= cfg_pt_base; pt_top <= cfg_pt_top;
          data_base <= cfg_data_base; data_top <= cfg_data_top;
          state <= CHECK;
        end
        CHECK: if (check_valid && check_ready) begin
          if (check_fault) begin
            rsp_fama <= 0; rsp_fault <= 1; rsp_reason <= {1'b1, check_reason};
            state <= SEND;
          end else state <= WALK;
        end
        WALK: if (walk_valid) begin
          if (accepted_epoch != current_epoch) begin
            rsp_fama <= 0; rsp_fault <= 1; rsp_reason <= 5'd19;
          end else begin
            rsp_fama <= walk_fault ? 64'b0 : walk_addr;
            rsp_fault <= walk_fault; rsp_reason <= {1'b0, walk_reason};
          end
          state <= SEND;
        end
        SEND: if (rsp_ready) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
endmodule
