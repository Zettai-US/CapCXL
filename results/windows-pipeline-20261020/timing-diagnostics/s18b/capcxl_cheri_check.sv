`timescale 1ns/1ps

// Decoded capability checks only. cap_tag and all capability fields must
// originate in trusted tag storage/decoding, never ordinary request bits.
module capcxl_cheri_check (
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
endmodule
