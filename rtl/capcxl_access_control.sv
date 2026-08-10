//------------------------------------------------------------------------------
// CapCXL Access Control Module (Device-side, for Type 3)
//------------------------------------------------------------------------------
// Implements the device-side access control for CXL Type 3 memory expander.
// Responsibilities:
//   1. SAT (Source Address Table) for per-host access verification
//   2. Group ID metadata for shared regions across hosts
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
  logic [15:0]                sat_host_id [SAT_TABLE_DEPTH];
  logic [15:0]                sat_group_id [SAT_TABLE_DEPTH];
  logic [PHYS_ADDR_WIDTH-1:0] sat_dcd_region_base [SAT_TABLE_DEPTH];
  logic [PHYS_ADDR_WIDTH-1:0] sat_dcd_region_size [SAT_TABLE_DEPTH];
  logic [PHYS_ADDR_WIDTH-1:0] sat_dcd_region_limit [SAT_TABLE_DEPTH];
  logic [2:0]                 sat_permissions [SAT_TABLE_DEPTH];
  logic                       sat_valid [SAT_TABLE_DEPTH];

  //--------------------------------------------------------------------------
  // Access check pipeline
  //--------------------------------------------------------------------------
  // Register the 256 comparisons, reduce them in 16-entry banks, then reduce
  // the banks. The interceptor permits one outstanding SAT request, so this
  // fixed-latency pipeline removes the 256-way combinational path without
  // changing request ordering.
  localparam int SAT_BANK_SIZE  = 16;
  localparam int SAT_BANK_COUNT = SAT_TABLE_DEPTH / SAT_BANK_SIZE;

  logic [SAT_TABLE_DEPTH-1:0] match_q;
  logic [SAT_TABLE_DEPTH-1:0] allow_q;
  logic [SAT_BANK_COUNT-1:0]  bank_hit_q;
  logic [SAT_BANK_COUNT-1:0]  bank_allow_q;
  logic                        compare_valid_q;
  logic                        bank_valid_q;
  logic                        result_valid_q;
  logic                        result_hit_q;
  logic                        result_allow_q;
  logic [PHYS_ADDR_WIDTH-1:0] req_addr_q;
  logic [15:0]                 req_host_id_q;
  logic [2:0]                  req_type_q;
  logic [63:0]                 req_data_q;

  wire result_allowed = result_hit_q && result_allow_q;
  wire result_consumed = result_valid_q &&
                         (!result_allowed || mem_out_ready);

  assign mem_req_ready = !compare_valid_q && !bank_valid_q &&
                         !result_valid_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      compare_valid_q <= 1'b0;
      bank_valid_q    <= 1'b0;
      result_valid_q  <= 1'b0;
    end else begin
      if (result_consumed)
        result_valid_q <= 1'b0;

      if (bank_valid_q) begin
        result_hit_q   <= |bank_hit_q;
        result_allow_q <= |bank_allow_q;
        result_valid_q <= 1'b1;
        bank_valid_q   <= 1'b0;
      end

      if (compare_valid_q) begin
        for (int bank = 0; bank < SAT_BANK_COUNT; bank++) begin
          bank_hit_q[bank] <=
            |match_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
          bank_allow_q[bank] <=
            |allow_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
        end
        bank_valid_q    <= 1'b1;
        compare_valid_q <= 1'b0;
      end

      if (mem_req_valid && mem_req_ready) begin
        for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
          match_q[i] <= sat_valid[i] &&
                        (sat_host_id[i] == mem_req_host_id ||
                         sat_host_id[i] == 16'hFFFF) &&
                        mem_req_addr >= sat_dcd_region_base[i] &&
                        mem_req_addr < sat_dcd_region_limit[i];
          allow_q[i] <= sat_valid[i] &&
                        (sat_host_id[i] == mem_req_host_id ||
                         sat_host_id[i] == 16'hFFFF) &&
                        mem_req_addr >= sat_dcd_region_base[i] &&
                        mem_req_addr < sat_dcd_region_limit[i] &&
                        |(mem_req_type & sat_permissions[i]);
        end
        req_addr_q      <= mem_req_addr;
        req_host_id_q   <= mem_req_host_id;
        req_type_q      <= mem_req_type;
        req_data_q      <= mem_req_data;
        compare_valid_q <= 1'b1;
      end
    end
  end

  assign mem_out_valid = result_valid_q && result_allowed;
  assign mem_out_addr  = req_addr_q;
  assign mem_out_type  = req_type_q;
  assign mem_out_data  = req_data_q;

  assign access_violation = result_valid_q && !result_allowed;
  assign violation_host_id = req_host_id_q;
  assign violation_addr    = req_addr_q;
  assign violation_irq     = access_violation;

  //--------------------------------------------------------------------------
  // MMIO Configuration Interface
  //--------------------------------------------------------------------------
  // Allows management software to program the SAT table.
  //--------------------------------------------------------------------------
  logic [SAT_TABLE_DEPTH-1:0] cfg_write_select_q;
  logic [1:0]                 cfg_write_field_q;
  logic [63:0]                cfg_writedata_q;

  assign cfg_waitrequest = 1'b0;

  // Config reads
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cfg_readdata      <= '0;
      cfg_readdatavalid <= 1'b0;
    end else begin
      cfg_readdatavalid <= cfg_read;
      if (cfg_read) begin
        if (cfg_address >= 16'h1000 && cfg_address < 16'h3000) begin
          case (cfg_address[4:3])
            0: cfg_readdata <= {
              sat_host_id[{~cfg_address[12], cfg_address[11:5]}],
              sat_group_id[{~cfg_address[12], cfg_address[11:5]}],
              sat_permissions[{~cfg_address[12], cfg_address[11:5]}],
              sat_valid[{~cfg_address[12], cfg_address[11:5]}],
              28'b0
            };
            1: cfg_readdata <=
              sat_dcd_region_base[{~cfg_address[12], cfg_address[11:5]}];
            2: cfg_readdata <=
              sat_dcd_region_size[{~cfg_address[12], cfg_address[11:5]}];
            default: cfg_readdata <= '0;
          endcase
        end else begin
          cfg_readdata <= '0;
        end
      end
    end
  end

  // Decode the entry into a registered one-hot select before touching the SAT
  // payload. This confines each payload write enable to one local select bit.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cfg_write_select_q <= '0;
    end else begin
      cfg_write_select_q <= '0;
      if (cfg_write && cfg_address >= 16'h1000 &&
          cfg_address < 16'h3000) begin
        cfg_write_select_q[{~cfg_address[12], cfg_address[11:5]}] <= 1'b1;
        cfg_write_field_q <= cfg_address[4:3];
        cfg_writedata_q   <= cfg_writedata;
      end
    end
  end

  // A cleared valid bitmap makes every entry fail closed after reset. The SAT
  // payload does not need reset values because it is ignored while valid=0.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < SAT_TABLE_DEPTH; i++)
        sat_valid[i] <= 1'b0;
    end else begin
      for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
        if (cfg_write_select_q[i] && cfg_write_field_q == 2'd0)
          sat_valid[i] <= cfg_writedata_q[28];
      end
    end
  end

  // Keep the payload flops free of asynchronous clears so Quartus can retime
  // the 450 MHz SAT paths. Software must write payload fields before setting
  // the corresponding valid bit.
  always_ff @(posedge clk) begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      if (cfg_write_select_q[i]) begin
        case (cfg_write_field_q)
          0: begin
            sat_host_id[i]     <= cfg_writedata_q[63:48];
            sat_group_id[i]    <= cfg_writedata_q[47:32];
            sat_permissions[i] <= cfg_writedata_q[31:29];
          end
          1: begin
            sat_dcd_region_base[i] <= cfg_writedata_q;
            sat_dcd_region_limit[i] <=
              cfg_writedata_q + sat_dcd_region_size[i];
          end
          2: begin
            sat_dcd_region_size[i] <= cfg_writedata_q;
            sat_dcd_region_limit[i] <=
              sat_dcd_region_base[i] + cfg_writedata_q;
          end
          default: begin end
        endcase
      end
    end
  end

endmodule
