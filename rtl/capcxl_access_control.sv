//------------------------------------------------------------------------------
// CapCXL Access Control Module (Device-side, for Type 3)
//------------------------------------------------------------------------------
// Implements the device-side access control for CXL Type 3 memory expander.
// Responsibilities:
//   1. SAT (Source Address Table) for per-host access verification
//   2. Global user group management (POSIX shm-style across hosts)
//   3. DCD region permission checks
//   4. Index-based access validation on incoming CXL.mem requests
//
// CXL protocol guarantees that the hardware can identify which host is
// making a request. The SAT table determines if that host has permission
// to access the requested DCD region.
//
// Object-level isolation within a host is handled by the CEU on the host
// side. This module handles inter-host isolation.
//------------------------------------------------------------------------------

module capcxl_access_control
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL.mem request interface (from CXL IP) ---
  input  logic                          mem_req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   mem_req_addr,
  input  logic [15:0]                   mem_req_host_id,  // Source host ID from CXL
  input  logic [2:0]                    mem_req_type,     // R/W/X
  input  logic [63:0]                   mem_req_data,
  output logic                          mem_req_ready,

  // --- Validated request to memory controller ---
  output logic                          mem_out_valid,
  output logic [PHYS_ADDR_WIDTH-1:0]   mem_out_addr,
  output logic [2:0]                    mem_out_type,
  output logic [63:0]                   mem_out_data,
  input  logic                          mem_out_ready,

  // --- Access violation output ---
  output logic                          access_violation,
  output logic [15:0]                   violation_host_id,
  output logic [PHYS_ADDR_WIDTH-1:0]   violation_addr,

  // --- MMIO configuration interface (Avalon-MM slave) ---
  input  logic [15:0]                   cfg_address,
  input  logic                          cfg_read,
  input  logic                          cfg_write,
  input  logic [63:0]                   cfg_writedata,
  output logic [63:0]                   cfg_readdata,
  output logic                          cfg_readdatavalid,
  output logic                          cfg_waitrequest,

  // --- Interrupt ---
  output logic                          violation_irq
);

  //--------------------------------------------------------------------------
  // SAT Table (Source Address Table)
  //--------------------------------------------------------------------------
  sat_entry_t sat_table [SAT_TABLE_DEPTH];

  //--------------------------------------------------------------------------
  // Global User Group Table
  // Maps (host_id, group_id) -> access permissions for shared regions
  //--------------------------------------------------------------------------
  logic [SAT_TABLE_DEPTH-1:0] group_membership [256]; // 256 groups, bitmap of hosts

  //--------------------------------------------------------------------------
  // Access check pipeline
  //--------------------------------------------------------------------------
  // Stage 1: Search SAT table for matching entry
  logic                          s1_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   s1_addr;
  logic [15:0]                   s1_host_id;
  logic [2:0]                    s1_type;
  logic [63:0]                   s1_data;
  logic                          s1_sat_hit;
  logic                          s1_perm_ok;

  assign mem_req_ready = !s1_valid || mem_out_ready;

  // SAT lookup: find entry matching host and address range
  logic sat_hit;
  logic perm_ok;

  always_comb begin
    sat_hit = 1'b0;
    perm_ok = 1'b0;

    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      if (sat_table[i].valid &&
          (sat_table[i].host_id == mem_req_host_id ||
           sat_table[i].host_id == 16'hFFFF) && // Wildcard host
          mem_req_addr >= sat_table[i].dcd_region_base &&
          mem_req_addr < (sat_table[i].dcd_region_base + sat_table[i].dcd_region_size)) begin
        sat_hit = 1'b1;
        perm_ok = |(mem_req_type & sat_table[i].permissions);
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_valid   <= 1'b0;
      s1_addr    <= '0;
      s1_host_id <= '0;
      s1_type    <= '0;
      s1_data    <= '0;
      s1_sat_hit <= 1'b0;
      s1_perm_ok <= 1'b0;
    end else if (mem_req_ready) begin
      s1_valid   <= mem_req_valid;
      s1_addr    <= mem_req_addr;
      s1_host_id <= mem_req_host_id;
      s1_type    <= mem_req_type;
      s1_data    <= mem_req_data;
      s1_sat_hit <= sat_hit;
      s1_perm_ok <= perm_ok;
    end
  end

  // Output: pass through if SAT hit and permissions OK
  assign mem_out_valid = s1_valid && s1_sat_hit && s1_perm_ok;
  assign mem_out_addr  = s1_addr;
  assign mem_out_type  = s1_type;
  assign mem_out_data  = s1_data;

  // Violation detection
  assign access_violation = s1_valid && (!s1_sat_hit || !s1_perm_ok);
  assign violation_host_id = s1_host_id;
  assign violation_addr    = s1_addr;
  assign violation_irq     = access_violation;

  //--------------------------------------------------------------------------
  // MMIO Configuration Interface
  //--------------------------------------------------------------------------
  // Allows management software to program the SAT table and group membership
  //--------------------------------------------------------------------------
  assign cfg_waitrequest = 1'b0;

  // Config reads
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cfg_readdata      <= '0;
      cfg_readdatavalid <= 1'b0;
    end else begin
      cfg_readdatavalid <= cfg_read;
      if (cfg_read) begin
        if (int'(cfg_address) >= MMIO_SAT_BASE &&
            int'(cfg_address) < (MMIO_SAT_BASE + SAT_TABLE_DEPTH * 32)) begin
          automatic int idx = (int'(cfg_address) - MMIO_SAT_BASE) / 32;
          automatic int field = ((int'(cfg_address) - MMIO_SAT_BASE) % 32) / 8;
          case (field)
            0: cfg_readdata <= {sat_table[idx].host_id, sat_table[idx].group_id,
                               sat_table[idx].permissions, sat_table[idx].valid, 28'b0};
            1: cfg_readdata <= sat_table[idx].dcd_region_base;
            2: cfg_readdata <= sat_table[idx].dcd_region_size;
            default: cfg_readdata <= '0;
          endcase
        end else begin
          cfg_readdata <= '0;
        end
      end
    end
  end

  // Config writes
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < SAT_TABLE_DEPTH; i++)
        sat_table[i] <= '0;
      for (int i = 0; i < 256; i++)
        group_membership[i] <= '0;
    end else if (cfg_write) begin
      if (int'(cfg_address) >= MMIO_SAT_BASE &&
          int'(cfg_address) < (MMIO_SAT_BASE + SAT_TABLE_DEPTH * 32)) begin
        automatic int idx = (int'(cfg_address) - MMIO_SAT_BASE) / 32;
        automatic int field = ((int'(cfg_address) - MMIO_SAT_BASE) % 32) / 8;
        case (field)
          0: sat_table[idx] <= {
            cfg_writedata[63:48],
            cfg_writedata[47:32],
            sat_table[idx].dcd_region_base,
            sat_table[idx].dcd_region_size,
            cfg_writedata[31:29],
            cfg_writedata[28]
          };
          1: sat_table[idx] <= {
            sat_table[idx].host_id,
            sat_table[idx].group_id,
            cfg_writedata,
            sat_table[idx].dcd_region_size,
            sat_table[idx].permissions,
            sat_table[idx].valid
          };
          2: sat_table[idx] <= {
            sat_table[idx].host_id,
            sat_table[idx].group_id,
            sat_table[idx].dcd_region_base,
            cfg_writedata,
            sat_table[idx].permissions,
            sat_table[idx].valid
          };
          default: begin end
        endcase
      end
    end
  end

endmodule
