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
#(
  parameter bit PIPELINE_COMPARE = 1'b0,
  parameter bit PIPELINE_CFG_READ = 1'b0
)
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL.mem request interface (from CXL IP) ---
  input  logic                          mem_req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   mem_req_addr,
  // Exclusive end of the entire byte footprint, including carry-out.
  input  logic [PHYS_ADDR_WIDTH:0]     mem_req_end,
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
  logic [PHYS_ADDR_WIDTH:0]   sat_dcd_region_limit [SAT_TABLE_DEPTH];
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
  logic                        partial_valid_q;
  logic                        bank_valid_q;
  logic                        result_valid_q;
  logic                        result_hit_q;
  logic                        result_allow_q;
  logic [PHYS_ADDR_WIDTH-1:0] req_addr_q;
  logic [15:0]                 req_host_id_q;
  logic [2:0]                  req_type_q;
  logic [63:0]                 req_data_q;

  // At 450 MHz, request selection plus a full-width comparison is too long.
  // Snapshot both halves and policy metadata on the acceptance edge, then
  // combine them in the next stage. Configuration writes during the lookup
  // therefore cannot change the policy used by that accepted request.
  localparam int COMPARE_HALF = PHYS_ADDR_WIDTH / 2;
  typedef struct packed {
    logic base_hi_gt, base_hi_eq, base_lo_ge;
    logic end_hi_lt, end_hi_eq, end_lo_le;
    logic eligible, permitted;
  } partial_compare_t;
  partial_compare_t partial_q [SAT_TABLE_DEPTH];
  logic request_hi_gt_q, request_hi_eq_q, request_lo_gt_q;
  logic request_end_in_space_q;
  logic [SAT_TABLE_DEPTH-1:0] partial_match;
  wire partial_range_valid = request_end_in_space_q &&
    (request_hi_gt_q || (request_hi_eq_q && request_lo_gt_q));

  always_comb begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++)
      partial_match[i] = partial_q[i].eligible && partial_range_valid &&
        (partial_q[i].base_hi_gt || (partial_q[i].base_hi_eq && partial_q[i].base_lo_ge)) &&
        (partial_q[i].end_hi_lt || (partial_q[i].end_hi_eq && partial_q[i].end_lo_le));
  end

  wire result_allowed = result_hit_q && result_allow_q;
  localparam logic [PHYS_ADDR_WIDTH:0] ADDRESS_SPACE_END =
    {1'b1, {PHYS_ADDR_WIDTH{1'b0}}};
  wire request_range_valid = mem_req_end > {1'b0, mem_req_addr} &&
                            mem_req_end <= ADDRESS_SPACE_END;
  wire result_consumed = result_valid_q &&
                         (!result_allowed || mem_out_ready);

  assign mem_req_ready = !partial_valid_q && !compare_valid_q && !bank_valid_q &&
                         !result_valid_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      compare_valid_q <= 1'b0;
      partial_valid_q <= 1'b0;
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

      if (partial_valid_q) begin
        for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
          match_q[i] <= partial_match[i];
          allow_q[i] <= partial_match[i] && partial_q[i].permitted;
        end
        compare_valid_q <= 1'b1;
        partial_valid_q <= 1'b0;
      end

      if (mem_req_valid && mem_req_ready) begin
        if (PIPELINE_COMPARE) begin
          request_hi_gt_q <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF] >
                            {1'b0, mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF]};
          request_hi_eq_q <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF] ==
                            {1'b0, mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF]};
          request_lo_gt_q <= mem_req_end[COMPARE_HALF-1:0] > mem_req_addr[COMPARE_HALF-1:0];
          request_end_in_space_q <= mem_req_end <= ADDRESS_SPACE_END;
          for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
            partial_q[i].base_hi_gt <= mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF] >
                                      sat_dcd_region_base[i][PHYS_ADDR_WIDTH-1:COMPARE_HALF];
            partial_q[i].base_hi_eq <= mem_req_addr[PHYS_ADDR_WIDTH-1:COMPARE_HALF] ==
                                      sat_dcd_region_base[i][PHYS_ADDR_WIDTH-1:COMPARE_HALF];
            partial_q[i].base_lo_ge <= mem_req_addr[COMPARE_HALF-1:0] >=
                                      sat_dcd_region_base[i][COMPARE_HALF-1:0];
            partial_q[i].end_hi_lt <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF] <
                                     sat_dcd_region_limit[i][PHYS_ADDR_WIDTH:COMPARE_HALF];
            partial_q[i].end_hi_eq <= mem_req_end[PHYS_ADDR_WIDTH:COMPARE_HALF] ==
                                     sat_dcd_region_limit[i][PHYS_ADDR_WIDTH:COMPARE_HALF];
            partial_q[i].end_lo_le <= mem_req_end[COMPARE_HALF-1:0] <=
                                     sat_dcd_region_limit[i][COMPARE_HALF-1:0];
            partial_q[i].eligible <= sat_valid[i] &&
              (sat_host_id[i] == mem_req_host_id || sat_host_id[i] == 16'hFFFF) &&
              sat_dcd_region_limit[i] <= ADDRESS_SPACE_END;
            partial_q[i].permitted <= (mem_req_type != 3'b000) &&
              ((mem_req_type & sat_permissions[i]) == mem_req_type);
          end
          partial_valid_q <= 1'b1;
        end else begin
          for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
            match_q[i] <= sat_valid[i] &&
                          request_range_valid &&
                          (sat_host_id[i] == mem_req_host_id ||
                           sat_host_id[i] == 16'hFFFF) &&
                          mem_req_addr >= sat_dcd_region_base[i] &&
                          mem_req_end <= sat_dcd_region_limit[i] &&
                          sat_dcd_region_limit[i] <= ADDRESS_SPACE_END;
            allow_q[i] <= sat_valid[i] &&
                          request_range_valid &&
                          (sat_host_id[i] == mem_req_host_id ||
                           sat_host_id[i] == 16'hFFFF) &&
                          mem_req_addr >= sat_dcd_region_base[i] &&
                          mem_req_end <= sat_dcd_region_limit[i] &&
                          sat_dcd_region_limit[i] <= ADDRESS_SPACE_END &&
                          (mem_req_type != 3'b000) &&
                          ((mem_req_type & sat_permissions[i]) == mem_req_type);
          end
          compare_valid_q <= 1'b1;
        end
        req_addr_q      <= mem_req_addr;
        req_host_id_q   <= mem_req_host_id;
        req_type_q      <= mem_req_type;
        req_data_q      <= mem_req_data;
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
  // Local copies avoid broadcasting one field/data register across all 256
  // entries. The one-hot write select qualifies these unreset payload stages.
  (* DONT_MERGE = "TRUE" *) logic [1:0] cfg_write_field_q [SAT_BANK_COUNT];
  (* DONT_MERGE = "TRUE" *) logic [63:0] cfg_writedata_q [SAT_BANK_COUNT];

  assign cfg_waitrequest = 1'b0;

  localparam int CFG_READ_BANK_SIZE = 4;
  localparam int CFG_READ_BANK_COUNT = SAT_TABLE_DEPTH / CFG_READ_BANK_SIZE;
  // Config reads: snapshot four-entry local banks at acceptance, then combine
  // the bank results. One-hot decode avoids a device-wide 256:1 payload mux.
  // Both stages accept one read per cycle; readdatavalid follows the extra
  // response cycle. Snapshotting before a same-edge write commit preserves
  // the original read-before-write behavior.
  logic [SAT_TABLE_DEPTH-1:0] cfg_read_select;
  logic [SAT_TABLE_DEPTH-1:0] cfg_read_meta_select, cfg_read_base_select, cfg_read_size_select;
  logic [63:0] cfg_read_bank_meta_d [CFG_READ_BANK_COUNT];
  logic [63:0] cfg_read_bank_base_d [CFG_READ_BANK_COUNT];
  logic [63:0] cfg_read_bank_size_d [CFG_READ_BANK_COUNT];
  logic [63:0] cfg_read_bank_d [CFG_READ_BANK_COUNT];
  logic [63:0] cfg_read_bank_q [CFG_READ_BANK_COUNT];
  logic [CFG_READ_BANK_COUNT-1:0] cfg_read_bank_select_d, cfg_read_bank_select_q;
  localparam int CFG_READ_GROUP_SIZE = 8;
  localparam int CFG_READ_GROUP_COUNT = CFG_READ_BANK_COUNT / CFG_READ_GROUP_SIZE;
  logic [63:0] cfg_read_group_d [CFG_READ_GROUP_COUNT];
  logic [63:0] cfg_read_group_q [CFG_READ_GROUP_COUNT];
  logic cfg_read_group_valid_q;
  logic [63:0] cfg_read_result;
  logic [63:0] cfg_readdata_q;
  logic cfg_read_bank_valid_q;

  always_comb begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      // The board's extra reduction stage carries the high address decode
      // alongside the first payload snapshot. Keep the wide bank address
      // decode out of the first-stage data mux without moving the snapshot.
      cfg_read_select[i] = PIPELINE_CFG_READ ?
        cfg_address[6:5] == 2'(i % CFG_READ_BANK_SIZE) :
        cfg_address[15:5] == (11'h080 + 11'(i));
      cfg_read_meta_select[i] = cfg_read_select[i] && cfg_address[4:3] == 2'd0;
      cfg_read_base_select[i] = cfg_read_select[i] && cfg_address[4:3] == 2'd1;
      cfg_read_size_select[i] = cfg_read_select[i] && cfg_address[4:3] == 2'd2;
    end

    for (int bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin
      cfg_read_bank_select_d[bank] = cfg_address[15:7] == (9'h020 + 9'(bank));
      cfg_read_bank_meta_d[bank] = '0;
      cfg_read_bank_base_d[bank] = '0;
      cfg_read_bank_size_d[bank] = '0;
      for (int slot = 0; slot < CFG_READ_BANK_SIZE; slot++) begin
        cfg_read_bank_meta_d[bank] |=
          {64{cfg_read_meta_select[bank*CFG_READ_BANK_SIZE+slot]}} & {
            sat_host_id[bank*CFG_READ_BANK_SIZE+slot],
            sat_group_id[bank*CFG_READ_BANK_SIZE+slot],
            sat_permissions[bank*CFG_READ_BANK_SIZE+slot],
            sat_valid[bank*CFG_READ_BANK_SIZE+slot], 28'b0};
        cfg_read_bank_base_d[bank] |=
          {64{cfg_read_base_select[bank*CFG_READ_BANK_SIZE+slot]}} &
            sat_dcd_region_base[bank*CFG_READ_BANK_SIZE+slot];
        cfg_read_bank_size_d[bank] |=
          {64{cfg_read_size_select[bank*CFG_READ_BANK_SIZE+slot]}} &
            sat_dcd_region_size[bank*CFG_READ_BANK_SIZE+slot];
      end
      // Decode the field before reduction so each output bit sees a balanced
      // one-hot reduction without a trailing field mux.
      cfg_read_bank_d[bank] = cfg_read_bank_meta_d[bank] |
                              cfg_read_bank_base_d[bank] | cfg_read_bank_size_d[bank];
    end

    // At the board clock, combine nearby banks before the final reduction.
    // Each stage remains able to accept a configuration read every cycle.
    for (int group_index = 0; group_index < CFG_READ_GROUP_COUNT; group_index++) begin
      cfg_read_group_d[group_index] = '0;
      for (int bank = 0; bank < CFG_READ_GROUP_SIZE; bank++)
        cfg_read_group_d[group_index] |= cfg_read_bank_q[group_index*CFG_READ_GROUP_SIZE+bank] &
          {64{cfg_read_bank_select_q[group_index*CFG_READ_GROUP_SIZE+bank]}};
    end
    cfg_read_result = '0;
    if (PIPELINE_CFG_READ) begin
      for (int group_index = 0; group_index < CFG_READ_GROUP_COUNT; group_index++)
        cfg_read_result |= cfg_read_group_q[group_index];
    end else begin
      for (int bank = 0; bank < CFG_READ_BANK_COUNT; bank++)
        cfg_read_result |= cfg_read_bank_q[bank];
    end
  end

  // No reset or global read enable is needed on the snapshot payload. The
  // valid pipeline flushes pending responses on reset.
  always_ff @(posedge clk) begin
    cfg_read_bank_select_q <= cfg_read_bank_select_d;
    for (int bank = 0; bank < CFG_READ_BANK_COUNT; bank++)
      cfg_read_bank_q[bank] <= cfg_read_bank_d[bank];
    for (int group_index = 0; group_index < CFG_READ_GROUP_COUNT; group_index++)
      cfg_read_group_q[group_index] <= cfg_read_group_d[group_index];
    cfg_readdata_q <= cfg_read_result;
  end

  // Response validity flushes the unreset payload on reset. Keeping the data
  // stage free of reset and enable lets the fitter retime the readback tree.
  assign cfg_readdata = cfg_readdatavalid ? cfg_readdata_q : 64'b0;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cfg_readdatavalid <= 1'b0;
      cfg_read_bank_valid_q <= 1'b0;
      cfg_read_group_valid_q <= 1'b0;
    end else begin
      cfg_read_bank_valid_q <= cfg_read;
      cfg_read_group_valid_q <= cfg_read_bank_valid_q;
      cfg_readdatavalid <= PIPELINE_CFG_READ ? cfg_read_group_valid_q : cfg_read_bank_valid_q;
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
      end
    end
  end

  always_ff @(posedge clk) begin
    for (int bank = 0; bank < SAT_BANK_COUNT; bank++) begin
      cfg_write_field_q[bank] <= cfg_address[4:3];
      cfg_writedata_q[bank] <= cfg_writedata;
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
        if (cfg_write_select_q[i] && cfg_write_field_q[i/SAT_BANK_SIZE] == 2'd0)
          sat_valid[i] <= cfg_writedata_q[i/SAT_BANK_SIZE][28];
      end
    end
  end

  // Keep the payload flops free of asynchronous clears so Quartus can retime
  // the SAT paths. Software must write payload fields before setting
  // the corresponding valid bit.
  always_ff @(posedge clk) begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      if (cfg_write_select_q[i]) begin
        case (cfg_write_field_q[i/SAT_BANK_SIZE])
          0: begin
            sat_host_id[i]     <= cfg_writedata_q[i/SAT_BANK_SIZE][63:48];
            sat_group_id[i]    <= cfg_writedata_q[i/SAT_BANK_SIZE][47:32];
            sat_permissions[i] <= cfg_writedata_q[i/SAT_BANK_SIZE][31:29];
          end
          1: begin
            sat_dcd_region_base[i] <= cfg_writedata_q[i/SAT_BANK_SIZE];
            sat_dcd_region_limit[i] <=
              {1'b0, cfg_writedata_q[i/SAT_BANK_SIZE]} + {1'b0, sat_dcd_region_size[i]};
          end
          2: begin
            sat_dcd_region_size[i] <= cfg_writedata_q[i/SAT_BANK_SIZE];
            sat_dcd_region_limit[i] <=
              {1'b0, sat_dcd_region_base[i]} + {1'b0, cfg_writedata_q[i/SAT_BANK_SIZE]};
          end
          default: begin end
        endcase
      end
    end
  end

endmodule
