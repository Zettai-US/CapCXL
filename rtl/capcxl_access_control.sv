//=====================================================================
// SAT Access Control Module
//=====================================================================
// Implements the Source Address Table (SAT) for inter-host access control
// 256-entry table with host_id, group_id, region base/size, and RWX permissions

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_access_control #(
  parameter AXI_ADDR_WIDTH = 64
) (
  input  logic                          clk,
  input  logic                          rst_n,

  // Query Interface (from SAT interceptor)
  input  logic [AXI_ADDR_WIDTH-1:0]     query_addr,
  input  logic [capcxl_pkg::HOST_ID_WIDTH-1:0] query_host_id,
  input  logic                          query_valid,
  output logic                          access_allowed,

  // Management Interface (MMIO)
  input  logic [capcxl_pkg::SAT_ADDR_WIDTH-1:0] mgmt_sat_idx,
  input  capcxl_pkg::sat_entry_t               mgmt_entry,
  input  capcxl_pkg::sat_cmd_t                 mgmt_cmd,
  input  logic                          mgmt_valid,
  output logic                          mgmt_ready,

  // Status
  output logic [capcxl_pkg::SAT_ENTRIES-1:0] sat_valid_bitmap
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // SAT (Source Address Table) Storage
  //-------------------------------------------------------------------

  sat_entry_t sat_table [SAT_ENTRIES];

  //-------------------------------------------------------------------
  // Access Control Logic
  //-------------------------------------------------------------------

  logic matching_entry_found;
  logic matched_entry_valid;
  logic [2:0] matched_entry_rwx;
  logic address_in_range;
  logic host_match;

  // Simple sequential search (in real design, would use CAM or hashing)
  always_comb begin
    matching_entry_found = 1'b0;
    matched_entry_valid = 1'b0;
    matched_entry_rwx = 3'b0;
    address_in_range = 1'b0;
    host_match = 1'b0;

    for (int i = 0; i < SAT_ENTRIES; i++) begin
      if (sat_table[i].valid && sat_table[i].host_id == query_host_id) begin
        // Check if query address falls within this entry's region
        if (query_addr >= sat_table[i].region_base &&
            query_addr < (sat_table[i].region_base + sat_table[i].region_size)) begin
          matching_entry_found = 1'b1;
          matched_entry_valid = sat_table[i].valid;
          matched_entry_rwx = {sat_table[i].perm_exec, sat_table[i].perm_write, sat_table[i].perm_read};
          address_in_range = 1'b1;
          host_match = 1'b1;
          break;  // Take first matching entry
        end
      end
    end
  end

  // For simplicity: read permission allows access (full implementation would check specific operation)
  assign access_allowed = matching_entry_found && matched_entry_valid && matched_entry_rwx[2];  // Read bit

  //-------------------------------------------------------------------
  // SAT Management (Add/Delete/Clear entries via MMIO)
  //-------------------------------------------------------------------

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < SAT_ENTRIES; i++) begin
        sat_table[i].valid <= 1'b0;
      end
      mgmt_ready <= 1'b1;
    end else if (mgmt_valid && mgmt_ready) begin
      case (mgmt_cmd)
        SAT_CMD_ADD_ENTRY: begin
          sat_table[mgmt_sat_idx] <= mgmt_entry;
          sat_table[mgmt_sat_idx].valid <= 1'b1;
        end

        SAT_CMD_DEL_ENTRY: begin
          sat_table[mgmt_sat_idx].valid <= 1'b0;
        end

        SAT_CMD_CLEAR_ALL: begin
          for (int i = 0; i < SAT_ENTRIES; i++) begin
            sat_table[i].valid <= 1'b0;
          end
        end

        default: begin
          // NOP
        end
      endcase
    end
  end

  //-------------------------------------------------------------------
  // Valid Entry Bitmap (for status monitoring)
  //-------------------------------------------------------------------

  always_comb begin
    for (int i = 0; i < SAT_ENTRIES; i++) begin
      sat_valid_bitmap[i] = sat_table[i].valid;
    end
  end

endmodule

