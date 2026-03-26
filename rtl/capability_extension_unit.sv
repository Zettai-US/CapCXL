//=====================================================================
// Capability Extension Unit (CEU)
//=====================================================================
// Core security module for Port 0 (Type 2 Accelerator)
// Performs XOR-based token verification, shadow register management,
// and CHERI-style bounds checking

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capability_extension_unit #(
  parameter AXI_ADDR_WIDTH = 64,
  parameter AXI_DATA_WIDTH = 512,
  parameter AXI_ID_WIDTH   = 12
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // Secret key from SPDM (write-protected, can only be set by SPDM engine)
  input  logic [capcxl_pkg::TOKEN_WIDTH-1:0] secret_key,
  input  logic                          key_valid,

  // Incoming AXI-MM transaction
  input  logic [AXI_ADDR_WIDTH-1:0]     axi_addr,
  input  logic [AXI_DATA_WIDTH-1:0]     axi_write_data,
  input  logic                          axi_valid,
  input  logic                          axi_is_write,
  output logic                          axi_ready,

  // Outgoing verified transaction
  output logic [AXI_ADDR_WIDTH-1:0]     out_addr,
  output logic [AXI_DATA_WIDTH-1:0]     out_write_data,
  output logic                          out_valid,
  output logic                          out_is_write,
  input  logic                          out_ready,

  // Fault signals
  output logic                          fault_detected,
  output logic [AXI_ADDR_WIDTH-1:0]     fault_addr,
  output logic [1:0]                    fault_reason,  // 0=token fail, 1=bounds fail, 2=key invalid

  // MMIO Doorbell Interface (for token management)
  input  logic [3:0]                    mmio_shadow_idx,
  input  logic [capcxl_pkg::TOKEN_WIDTH-1:0] mmio_token,
  input  logic [AXI_ADDR_WIDTH-1:0]     mmio_bound,
  input  logic [2:0]                    mmio_rwx,
  input  logic [capcxl_pkg::CEU_CMD_NOP:0] mmio_cmd,
  input  logic                          mmio_valid,
  output logic                          mmio_ready
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // Shadow Register File (16 entries)
  //-------------------------------------------------------------------
  shadow_entry_t shadow_regs [SHADOW_ENTRIES];
  logic shadow_valid [SHADOW_ENTRIES];

  //-------------------------------------------------------------------
  // Token Verification Logic
  //-------------------------------------------------------------------

  logic [TOKEN_WIDTH-1:0] extracted_token;
  logic [TOKEN_WIDTH-1:0] xor_result;
  logic token_valid;

  assign extracted_token = extract_token(axi_addr);
  assign xor_result = extracted_token ^ secret_key;
  assign token_valid = (xor_result == 0) && key_valid;

  //-------------------------------------------------------------------
  // Transaction Processing
  //-------------------------------------------------------------------

  logic [AXI_ADDR_WIDTH-1:0] verified_addr;
  logic pass_all_checks;
  logic bounds_check_pass;

  // Verify address bounds using first valid shadow entry (simplified: assumes entry 0 for now)
  // In full implementation, would select entry based on transaction ID or per-host mapping
  assign bounds_check_pass = in_bounds(axi_addr, shadow_regs[0].base, shadow_regs[0].bound);

  // Prepare verified address: zero out token bits, set C-bit
  assign verified_addr = {axi_addr[AXI_ADDR_WIDTH-1:TOKEN_LSB+1], 1'b1, 6'b0};

  // All checks must pass
  assign pass_all_checks = token_valid && bounds_check_pass;

  //-------------------------------------------------------------------
  // Main Processing FSM
  //-------------------------------------------------------------------

  enum logic [1:0] {
    STATE_IDLE,
    STATE_CHECK_TOKEN,
    STATE_FORWARD
  } state, next_state;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= STATE_IDLE;
      fault_detected <= 1'b0;
      fault_addr <= 0;
      fault_reason <= 0;
    end else begin
      state <= next_state;

      // Latch fault information
      if (axi_valid && !pass_all_checks) begin
        fault_detected <= 1'b1;
        fault_addr <= axi_addr;
        if (!key_valid)
          fault_reason <= 2'b10;  // Key invalid
        else if (!token_valid)
          fault_reason <= 2'b00;  // Token verification failed
        else
          fault_reason <= 2'b01;  // Bounds check failed
      end else if (mmio_cmd == CEU_CMD_NOP) begin
        fault_detected <= 1'b0;   // Clear fault on next operation
      end
    end
  end

  always_comb begin
    next_state = state;
    axi_ready = 1'b0;
    out_valid = 1'b0;
    out_addr = verified_addr;
    out_write_data = axi_write_data;
    out_is_write = axi_is_write;

    case (state)
      STATE_IDLE: begin
        axi_ready = 1'b1;
        if (axi_valid) begin
          if (pass_all_checks) begin
            next_state = STATE_FORWARD;
          end else begin
            next_state = STATE_IDLE;  // Fault, stay in IDLE
          end
        end
      end

      STATE_FORWARD: begin
        out_valid = 1'b1;
        if (out_ready) begin
          next_state = STATE_IDLE;
          axi_ready = 1'b1;
        end
      end
    endcase
  end

  //-------------------------------------------------------------------
  // MMIO Shadow Register Management
  //-------------------------------------------------------------------

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < SHADOW_ENTRIES; i++) begin
        shadow_valid[i] <= 1'b0;
        shadow_regs[i].valid <= 1'b0;
      end
      mmio_ready <= 1'b1;
    end else if (mmio_valid && mmio_ready) begin
      case (mmio_cmd)
        CEU_CMD_SET_TOKEN: begin
          // Set token in shadow register
          shadow_regs[mmio_shadow_idx].capability.token <= mmio_token;
          shadow_regs[mmio_shadow_idx].capability.valid <= 1'b1;
          shadow_regs[mmio_shadow_idx].perm_read <= mmio_rwx[2];
          shadow_regs[mmio_shadow_idx].perm_write <= mmio_rwx[1];
          shadow_regs[mmio_shadow_idx].perm_exec <= mmio_rwx[0];
          shadow_valid[mmio_shadow_idx] <= 1'b1;
        end

        CEU_CMD_REVOKE_TOKEN: begin
          // Revoke token (clear entry)
          shadow_regs[mmio_shadow_idx].capability.valid <= 1'b0;
          shadow_valid[mmio_shadow_idx] <= 1'b0;
        end

        CEU_CMD_CLEAR_SHADOW: begin
          // Clear entire shadow entry
          shadow_regs[mmio_shadow_idx].valid <= 1'b0;
          shadow_valid[mmio_shadow_idx] <= 1'b0;
        end

        default: begin
          // NOP or unknown command
        end
      endcase
    end
  end

  //-------------------------------------------------------------------
  // Assertions (for verification)
  //-------------------------------------------------------------------

  // Property: Token should only verify if key is valid
  assert property (@(posedge clk) disable iff (!rst_n)
    (axi_valid && token_valid) |-> key_valid)
    else $error("Token verified without valid key!");

  // Property: Fault address should match transaction address
  assert property (@(posedge clk) disable iff (!rst_n)
    fault_detected |-> (fault_addr == axi_addr))
    else $error("Fault address mismatch!");

endmodule

