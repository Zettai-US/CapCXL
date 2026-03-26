//=====================================================================
// CAFU AVMM to CapCXL MMIO Bridge
//=====================================================================
// Bridges the Intel CXL R-tile CAFU Avalon-MM slave interface to the
// CapCXL CEU and SAT MMIO register interfaces.
//
// Address Map (22-bit AVMM address space):
//   0x0000 - 0x00FF : CEU registers
//   0x0100 - 0x01FF : Shadow registers (16 entries x 16 bytes)
//   0x1000 - 0x1FFF : SAT entries (256 entries x 32 bytes)
//   0x2000 - 0x20FF : SPDM status (read-only)
//=====================================================================

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_avmm_bridge #(
  parameter AVMM_ADDR_WIDTH = 22,
  parameter AVMM_DATA_WIDTH = 64
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // AVMM Slave (from CXL IP)
  input  logic [AVMM_ADDR_WIDTH-1:0]   avmm_address,
  input  logic                          avmm_read,
  input  logic                          avmm_write,
  input  logic [AVMM_DATA_WIDTH-1:0]   avmm_writedata,
  input  logic [7:0]                    avmm_byteenable,
  output logic [AVMM_DATA_WIDTH-1:0]   avmm_readdata,
  output logic                          avmm_readdatavalid,
  output logic                          avmm_waitrequest,

  // CEU MMIO Interface
  output logic [3:0]                    ceu_mmio_shadow_idx,
  output logic [6:0]                    ceu_mmio_token,
  output logic [63:0]                   ceu_mmio_bound,
  output logic [2:0]                    ceu_mmio_rwx,
  output logic [2:0]                    ceu_mmio_cmd,
  output logic                          ceu_mmio_valid,
  input  logic                          ceu_mmio_ready,

  // CEU Status (read back)
  input  logic                          ceu_fault_detected,
  input  logic [63:0]                   ceu_fault_addr,
  input  logic [1:0]                    ceu_fault_reason,

  // CEU Key Interface
  output logic [6:0]                    ceu_secret_key,
  output logic                          ceu_key_valid,

  // SAT MMIO Interface
  output logic [7:0]                    sat_mgmt_idx,
  output logic [63:0]                   sat_mgmt_entry_host_id,
  output logic [63:0]                   sat_mgmt_entry_region_base,
  output logic [63:0]                   sat_mgmt_entry_region_size,
  output logic [2:0]                    sat_mgmt_entry_perms,
  output logic                          sat_mgmt_entry_valid,
  output capcxl_pkg::sat_cmd_t           sat_mgmt_cmd,
  output logic                          sat_mgmt_valid,
  input  logic                          sat_mgmt_ready,

  // SPDM Status (read-only)
  input  logic [2:0]                    spdm_state,
  input  logic                          spdm_session_valid
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // Internal registers for read data
  //-------------------------------------------------------------------
  logic [63:0] ceu_status_reg;
  logic [63:0] ceu_token_out_reg;
  logic [63:0] ceu_addr_out_reg;
  logic [63:0] ceu_key_reg;

  // Shadow register readback storage
  logic [63:0] shadow_base_rb;
  logic [63:0] shadow_bound_rb;
  logic [6:0]  shadow_token_rb;
  logic [2:0]  shadow_rwx_rb;

  // SAT readback storage (256 entries, but only cache last read)
  logic [63:0] sat_rb_field0;
  logic [63:0] sat_rb_field1;
  logic [63:0] sat_rb_field2;

  //-------------------------------------------------------------------
  // Address decode
  //-------------------------------------------------------------------
  wire is_ceu_reg    = (avmm_address < 22'h0100);
  wire is_shadow_reg = (avmm_address >= 22'h0100) && (avmm_address < 22'h0200);
  wire is_sat_reg    = (avmm_address >= 22'h1000) && (avmm_address < 22'h2000);
  wire is_spdm_reg   = (avmm_address >= 22'h2000) && (avmm_address < 22'h2100);

  // CEU register offsets
  wire [7:0] ceu_offset = avmm_address[7:0];

  //-------------------------------------------------------------------
  // Write path
  //-------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ceu_mmio_valid   <= 1'b0;
      ceu_mmio_cmd     <= 3'b0;
      ceu_mmio_token   <= 7'b0;
      ceu_mmio_bound   <= 64'b0;
      ceu_mmio_rwx     <= 3'b0;
      ceu_mmio_shadow_idx <= 4'b0;
      ceu_key_valid    <= 1'b0;
      ceu_secret_key   <= 7'b0;
      ceu_key_reg      <= 64'b0;
      sat_mgmt_valid   <= 1'b0;
      sat_mgmt_cmd     <= SAT_CMD_NOP;
    end else begin
      // Default: deassert valid after handshake
      if (ceu_mmio_valid && ceu_mmio_ready)
        ceu_mmio_valid <= 1'b0;
      if (sat_mgmt_valid && sat_mgmt_ready)
        sat_mgmt_valid <= 1'b0;
      if (ceu_key_valid)
        ceu_key_valid <= 1'b0;

      if (avmm_write) begin
        if (is_ceu_reg) begin
          case (ceu_offset)
            8'h00: begin // CEU_CMD
              ceu_mmio_cmd   <= avmm_writedata[2:0];
              ceu_mmio_valid <= 1'b1;
              // Special handling for SET_KEY command
              if (avmm_writedata[2:0] == CEU_CMD_SET_KEY) begin
                ceu_secret_key <= ceu_key_reg[6:0];
                ceu_key_valid  <= 1'b1;
              end
            end
            8'h10: begin // CEU_TOKEN_IN
              ceu_mmio_token <= avmm_writedata[6:0];
              ceu_key_reg    <= avmm_writedata; // Cache for SET_KEY
            end
            8'h20: begin // CEU_ADDR_IN
              ceu_mmio_shadow_idx <= avmm_writedata[7:4];
              // Lower bits can carry base address info
            end
            8'h28: begin // CEU_ADDR_OUT (used as bound input for SET_SHADOW)
              ceu_mmio_bound <= avmm_writedata;
            end
            8'h30: begin // CEU_KEY (direct key write)
              ceu_secret_key <= avmm_writedata[6:0];
              ceu_key_valid  <= 1'b1;
              ceu_key_reg    <= avmm_writedata;
            end
            default: ;
          endcase
        end

        if (is_sat_reg) begin
          // SAT entry: each entry is 32 bytes (3 x 64-bit fields)
          // offset within SAT region
          sat_mgmt_idx <= avmm_address[12:5]; // entry index = offset / 32

          case (avmm_address[4:3]) // field within entry (0, 8, 16)
            2'b00: begin // Field 0: host_id, group_id, perms, valid
              sat_mgmt_entry_host_id <= avmm_writedata[63:48];
              sat_mgmt_entry_perms   <= avmm_writedata[31:29];
              sat_mgmt_entry_valid   <= avmm_writedata[28];
              sat_mgmt_cmd           <= SAT_CMD_ADD_ENTRY;
              sat_mgmt_valid         <= 1'b1;
            end
            2'b01: begin // Field 1: region_base
              sat_mgmt_entry_region_base <= avmm_writedata;
            end
            2'b10: begin // Field 2: region_size
              sat_mgmt_entry_region_size <= avmm_writedata;
            end
            default: ;
          endcase
        end
      end
    end
  end

  //-------------------------------------------------------------------
  // Read path
  //-------------------------------------------------------------------
  reg read_pending;
  reg [AVMM_DATA_WIDTH-1:0] read_data;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      read_pending         <= 1'b0;
      avmm_readdatavalid   <= 1'b0;
      avmm_readdata        <= 64'b0;
      read_data            <= 64'b0;
    end else begin
      avmm_readdatavalid <= 1'b0; // pulse

      if (avmm_read && !read_pending) begin
        read_pending <= 1'b1;

        if (is_ceu_reg) begin
          case (ceu_offset)
            8'h00: read_data <= {61'b0, ceu_mmio_cmd};
            8'h08: read_data <= {60'b0, ceu_fault_reason, ceu_fault_detected, 1'b0};
            8'h10: read_data <= {57'b0, ceu_mmio_token};
            8'h18: read_data <= ceu_token_out_reg;
            8'h20: read_data <= {60'b0, ceu_mmio_shadow_idx};
            8'h28: read_data <= ceu_fault_addr;
            8'h30: read_data <= ceu_key_reg;
            default: read_data <= 64'hDEAD_C0DE_DEAD_C0DE;
          endcase
        end else if (is_shadow_reg) begin
          read_data <= 64'b0; // Shadow readback needs CEU query
        end else if (is_sat_reg) begin
          read_data <= 64'b0; // SAT readback needs query
        end else if (is_spdm_reg) begin
          case (avmm_address[7:0])
            8'h00: read_data <= {58'b0, spdm_session_valid, 2'b0, spdm_state};
            default: read_data <= 64'b0;
          endcase
        end else begin
          read_data <= 64'hCAFC_CA10_0000_0001; // Device ID signature
        end
      end

      if (read_pending) begin
        avmm_readdata      <= read_data;
        avmm_readdatavalid <= 1'b1;
        read_pending       <= 1'b0;
      end
    end
  end

  //-------------------------------------------------------------------
  // Waitrequest: never stall (single-cycle access)
  //-------------------------------------------------------------------
  assign avmm_waitrequest = 1'b0;

endmodule
