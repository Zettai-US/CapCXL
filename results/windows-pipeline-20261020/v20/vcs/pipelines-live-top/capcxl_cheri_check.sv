`timescale 1ns/1ps

// Decoded capability checks only. cap_tag and all capability fields must
// originate in trusted tag storage/decoding, never ordinary request bits.
module capcxl_cheri_check #(
  parameter bit PIPELINE_BOUNDS = 1'b0
) (
  input logic clk,
  input logic rst_n,
  input logic req_valid,
  output logic req_ready,
  input logic [63:0] req_addr,
  input logic [31:0] req_bytes,
  input logic [2:0] req_access,
  input logic cap_tag,
  input logic cap_sealed,
  input logic [63:0] cap_base,
  input logic [64:0] cap_top,
  input logic [2:0] cap_perms,
  input logic [31:0] cap_epoch,
  input logic [31:0] current_epoch,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [63:0] rsp_addr,
  output logic rsp_fault,
  output logic [3:0] rsp_reason
);
  localparam logic [3:0] OK = 4'd0, TAG = 4'd1, SEALED = 4'd2,
      REVOKED = 4'd3, PERMISSION = 4'd4, BOUNDS = 4'd5;
  localparam logic [64:0] ADDRESS_LIMIT = {1'b1, 64'b0};
  logic [64:0] access_end;
  logic [3:0] reason;

  always_comb begin
    access_end = {1'b0, req_addr} + {33'b0, req_bytes};
    reason = OK;
    if (!cap_tag) reason = TAG;
    else if (cap_sealed) reason = SEALED;
    else if (cap_epoch != current_epoch) reason = REVOKED;
    else if (req_access == 0 || (req_access & cap_perms) != req_access)
      reason = PERMISSION;
    else if (req_bytes == 0 || cap_top > ADDRESS_LIMIT ||
             {1'b0, cap_base} >= cap_top || req_addr < cap_base ||
             access_end > cap_top || access_end > ADDRESS_LIMIT)
      reason = BOUNDS;
  end

  if (PIPELINE_BOUNDS) begin : g_split_bounds
    // Snapshot policy with the accepted request. Separate the end-address
    // addition from its upper-bound comparison at the board's 450 MHz clock.
    logic valid_q;
    (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
    logic [64:0] end_q, top_q;
    logic [63:0] addr_q;
    logic [3:0] early_reason_q;
    logic [3:0] early_reason, final_reason;
    wire output_ready = !rsp_valid || rsp_ready;
    assign req_ready = !valid_q || output_ready;
    always_comb begin
      early_reason = OK;
      if (!cap_tag) early_reason = TAG;
      else if (cap_sealed) early_reason = SEALED;
      else if (cap_epoch != current_epoch) early_reason = REVOKED;
      else if (req_access == 0 || (req_access & cap_perms) != req_access)
        early_reason = PERMISSION;
      else if (req_bytes == 0 || cap_top > ADDRESS_LIMIT ||
               {1'b0, cap_base} >= cap_top || req_addr < cap_base)
        early_reason = BOUNDS;
      final_reason = early_reason_q;
      if (early_reason_q == OK && (end_q > cap_top || end_q > ADDRESS_LIMIT))
        final_reason = BOUNDS;
    end
    always_ff @(posedge clk) begin
      if (req_ready && req_valid) begin
        end_q <= {1'b0, req_addr} + {33'b0, req_bytes};
        top_q <= cap_top;
        addr_q <= req_addr;
        early_reason_q <= early_reason;
      end
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        valid_q <= 0;
        rsp_valid <= 0;
        rsp_addr <= 0;
        rsp_fault <= 0;
        rsp_reason <= OK;
      end else begin
        if (req_ready) valid_q <= req_valid;
        if (output_ready) begin
          rsp_valid <= valid_q;
          if (valid_q) begin
            rsp_addr <= final_reason == OK ? addr_q : 64'b0;
            rsp_fault <= final_reason != OK;
            rsp_reason <= final_reason;
          end
        end
      end
    end
  end else begin : g_direct_bounds
  assign req_ready = !rsp_valid || rsp_ready;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rsp_valid <= 1'b0;
      rsp_addr <= '0;
      rsp_fault <= 1'b0;
      rsp_reason <= OK;
    end else if (req_ready) begin
      rsp_valid <= req_valid;
      if (req_valid) begin
        // Do not leak a usable forwarding address on a rejected transaction.
        rsp_addr <= reason == OK ? req_addr : 64'b0;
        rsp_fault <= reason != OK;
        rsp_reason <= reason;
      end
    end
  end
  end
endmodule
