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
  parameter bit PIPELINE_CFG_READ = 1'b0,
  // Opt-in positive SAT-decision cache. CEU/HDM checks remain in the caller.
  parameter int LOOKUP_CACHE_ENTRIES = 0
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
  logic [PHYS_ADDR_WIDTH:0] req_end_q;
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

  wire lookup_cache_hit;
  if (LOOKUP_CACHE_ENTRIES > 0) begin : g_lookup_cache
    localparam int INDEX_W = LOOKUP_CACHE_ENTRIES > 1 ? $clog2(LOOKUP_CACHE_ENTRIES) : 1;
    initial assert(LOOKUP_CACHE_ENTRIES <= 64 &&
      (LOOKUP_CACHE_ENTRIES & (LOOKUP_CACHE_ENTRIES-1)) == 0)
      else $fatal(1, "SAT cache size must be a power of two, at most 64");
    typedef struct packed {
      logic [PHYS_ADDR_WIDTH-1:0] addr;
      logic [PHYS_ADDR_WIDTH:0] limit;
      logic [15:0] host_id;
      logic [2:0] req_type;
    } key_t;
    // This tiny, asynchronously probed table must not acquire a block-RAM
    // read/pass-through path in front of the one-cycle hit result.
    (* ramstyle = "logic" *) key_t keys [LOOKUP_CACHE_ENTRIES];
    logic [LOOKUP_CACHE_ENTRIES-1:0] valid_q;
    wire [INDEX_W-1:0] query_index = LOOKUP_CACHE_ENTRIES == 1 ? '0 : mem_req_addr[6 +: INDEX_W];
    wire [INDEX_W-1:0] fill_index = LOOKUP_CACHE_ENTRIES == 1 ? '0 : req_addr_q[6 +: INDEX_W];
    // Invalidate from ingress through the distributed configuration commit.
    // Four trailing clocks cover both CSR distribution registers and the
    // local write-enable stage, conservatively including direct-config mode.
    logic [3:0] cfg_pending_q;
    wire changing_policy = cfg_write || (|cfg_pending_q);
    logic fill_allowed_q;
    assign lookup_cache_hit = !changing_policy && valid_q[query_index] &&
      keys[query_index] == {mem_req_addr, mem_req_end, mem_req_host_id, mem_req_type};
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        valid_q <= '0;
        cfg_pending_q <= '0;
        fill_allowed_q <= 1'b0;
      end else begin
        cfg_pending_q <= {cfg_pending_q[2:0], cfg_write};
        if (mem_req_valid && mem_req_ready)
          fill_allowed_q <= !changing_policy;
        if (changing_policy) begin
          valid_q <= '0;
          // An old response held across an update must never refill the cache
          // after the configuration pipeline becomes quiet again.
          fill_allowed_q <= 1'b0;
        end else if (result_consumed && result_allowed && fill_allowed_q) begin
          keys[fill_index] <= {req_addr_q, req_end_q, req_host_id_q, req_type_q};
          valid_q[fill_index] <= 1'b1;
        end
      end
    end
  end else begin : g_no_lookup_cache
    assign lookup_cache_hit = 1'b0;
  end

  // Only validity/ownership is reset. Resetting the containing process for
  // unreset comparison payload synthesizes a global reset-dependent enable
  // on thousands of flops. Free-running payload stages are masked by the
  // valid pipeline, and preserve the policy snapshot at request acceptance.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      compare_valid_q <= 1'b0;
      partial_valid_q <= 1'b0;
      bank_valid_q <= 1'b0;
      result_valid_q <= 1'b0;
    end else begin
      partial_valid_q <= 1'b0;
      compare_valid_q <= partial_valid_q;
      bank_valid_q <= compare_valid_q;
      if (result_consumed) result_valid_q <= 1'b0;
      if (bank_valid_q) result_valid_q <= 1'b1;
      if (mem_req_valid && mem_req_ready) begin
        if (lookup_cache_hit) result_valid_q <= 1'b1;
        else if (PIPELINE_COMPARE) partial_valid_q <= 1'b1;
        else compare_valid_q <= 1'b1;
      end
    end
  end

  always_ff @(posedge clk) begin
    for (int bank = 0; bank < SAT_BANK_COUNT; bank++) begin
      bank_hit_q[bank] <= |match_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
      bank_allow_q[bank] <= |allow_q[bank*SAT_BANK_SIZE +: SAT_BANK_SIZE];
    end
    if (bank_valid_q) begin
      result_hit_q <= |bank_hit_q;
      result_allow_q <= |bank_allow_q;
    end
    if (mem_req_valid && mem_req_ready) begin
      if (lookup_cache_hit) begin
        result_hit_q <= 1'b1;
        result_allow_q <= 1'b1;
      end
      req_addr_q <= mem_req_addr;
      req_end_q <= mem_req_end;
      req_host_id_q <= mem_req_host_id;
      req_type_q <= mem_req_type;
      req_data_q <= mem_req_data;
    end
  end

  if (PIPELINE_COMPARE) begin : g_pipelined_compare
    always_ff @(posedge clk) begin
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
      for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
        match_q[i] <= partial_match[i];
        allow_q[i] <= partial_match[i] && partial_q[i].permitted;
      end
    end
  end else begin : g_direct_compare
    always_ff @(posedge clk) begin
      if (mem_req_valid && mem_req_ready) begin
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
  // Decode fields before the register, with separate local enables for the
  // base/size payload and cached limit. An entry-wide select otherwise drives
  // all 228 payload bits and a second field decoder on the critical route.
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *)
  logic [SAT_TABLE_DEPTH-1:0] cfg_meta_we_q, cfg_base_we_q, cfg_size_we_q;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *)
  logic [SAT_TABLE_DEPTH-1:0] cfg_limit_base_we_q, cfg_limit_size_we_q;
  assign cfg_waitrequest = 1'b0;

  localparam int CFG_READ_BANK_SIZE = 4;
  localparam int CFG_READ_BANK_COUNT = SAT_TABLE_DEPTH / CFG_READ_BANK_SIZE;
  localparam int CFG_GROUP_COUNT = 4;
  localparam int CFG_BANKS_PER_GROUP = CFG_READ_BANK_COUNT / CFG_GROUP_COUNT;
  // Distribute the board CSR request through two registered tiers. Each
  // four-entry bank sees its own address/data copy. Read and write commands
  // take exactly the same two cycles, preserving read-before-write ordering.
  // There is still one accepted command per cycle and no payload reset.
  (* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *)
  logic [15:0] cfg_local_address [CFG_READ_BANK_COUNT];
  (* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *)
  logic [63:0] cfg_local_data [CFG_READ_BANK_COUNT];
  logic [CFG_READ_BANK_COUNT-1:0] cfg_local_read, cfg_local_write;
  logic [CFG_READ_BANK_COUNT-1:0] cfg_enable_reset_n, cfg_valid_reset_n;
  (* altera_attribute = "-name DONT_MERGE_REGISTER ON" *)
  logic [63:0] cfg_writedata_q [CFG_READ_BANK_COUNT];

  if (PIPELINE_CFG_READ) begin : g_cfg_distribution
    (* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *)
    logic [15:0] address_q [CFG_GROUP_COUNT];
    (* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *)
    logic [63:0] data_q [CFG_GROUP_COUNT];
    (* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *)
    logic [CFG_GROUP_COUNT-1:0] read_q, write_q;
    (* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *)
    logic [CFG_GROUP_COUNT-1:0] group_reset_n;
    (* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *)
    logic [CFG_READ_BANK_COUNT-1:0] bank_reset_n;
    always_ff @(posedge clk) begin
      for (int group_index = 0; group_index < CFG_GROUP_COUNT; group_index++) begin
        address_q[group_index] <= cfg_address;
        data_q[group_index] <= cfg_writedata;
      end
      for (int bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin
        cfg_local_address[bank] <= address_q[bank/CFG_BANKS_PER_GROUP];
        cfg_local_data[bank] <= data_q[bank/CFG_BANKS_PER_GROUP];
      end
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        read_q <= '0;
        write_q <= '0;
        group_reset_n <= '0;
      end else begin
        read_q <= {CFG_GROUP_COUNT{cfg_read}};
        write_q <= {CFG_GROUP_COUNT{cfg_write}};
        group_reset_n <= '1;
      end
    end
    for (genvar bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin : g_bank
      wire group_run_n = group_reset_n[bank/CFG_BANKS_PER_GROUP];
      always_ff @(posedge clk or negedge group_run_n) begin
        if (!group_run_n) begin
          bank_reset_n[bank] <= 1'b0;
          cfg_local_read[bank] <= 1'b0;
          cfg_local_write[bank] <= 1'b0;
        end else begin
          bank_reset_n[bank] <= 1'b1;
          cfg_local_read[bank] <= read_q[bank/CFG_BANKS_PER_GROUP];
          cfg_local_write[bank] <= write_q[bank/CFG_BANKS_PER_GROUP];
        end
      end
    end
    // Local enables release before the first distributed command reaches
    // them, including a command accepted on the first post-reset clock.
    assign cfg_enable_reset_n = bank_reset_n;
    assign cfg_valid_reset_n = bank_reset_n;
  end else begin : g_cfg_direct
    (* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *)
    logic [CFG_READ_BANK_COUNT-1:0] bank_reset_n;
    always_ff @(posedge clk or negedge rst_n)
      if (!rst_n) bank_reset_n <= '0;
      else bank_reset_n <= '1;
    for (genvar bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin : g_bank
      assign cfg_local_address[bank] = cfg_address;
      assign cfg_local_data[bank] = cfg_writedata;
      assign cfg_local_read[bank] = cfg_read;
      assign cfg_local_write[bank] = cfg_write;
    end
    assign cfg_enable_reset_n = {CFG_READ_BANK_COUNT{rst_n}};
    assign cfg_valid_reset_n = bank_reset_n;
  end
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
  localparam int CFG_READ_GROUP_SIZE = 4;
  localparam int CFG_READ_GROUP_COUNT = CFG_READ_BANK_COUNT / CFG_READ_GROUP_SIZE;
  logic [63:0] cfg_read_group_d [CFG_READ_GROUP_COUNT];
  logic [63:0] cfg_read_group_q [CFG_READ_GROUP_COUNT];
  logic cfg_read_group_valid_q;
  localparam int CFG_READ_ROOT_SIZE = 4;
  localparam int CFG_READ_ROOT_COUNT = CFG_READ_GROUP_COUNT / CFG_READ_ROOT_SIZE;
  logic [63:0] cfg_read_root_d [CFG_READ_ROOT_COUNT];
  logic [63:0] cfg_read_root_q [CFG_READ_ROOT_COUNT];
  logic cfg_read_root_valid_q;
  logic [63:0] cfg_read_result;
  logic [63:0] cfg_readdata_q;
  logic cfg_read_bank_valid_q;

  always_comb begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      // The board's extra reduction stage carries the high address decode
      // alongside the first payload snapshot. Keep the wide bank address
      // decode out of the first-stage data mux without moving the snapshot.
      cfg_read_select[i] = PIPELINE_CFG_READ ?
        cfg_local_address[i/CFG_READ_BANK_SIZE][6:5] == 2'(i % CFG_READ_BANK_SIZE) :
        cfg_local_address[i/CFG_READ_BANK_SIZE][15:5] == (11'h080 + 11'(i));
      cfg_read_meta_select[i] = cfg_read_select[i] && cfg_local_address[i/CFG_READ_BANK_SIZE][4:3] == 2'd0;
      cfg_read_base_select[i] = cfg_read_select[i] && cfg_local_address[i/CFG_READ_BANK_SIZE][4:3] == 2'd1;
      cfg_read_size_select[i] = cfg_read_select[i] && cfg_local_address[i/CFG_READ_BANK_SIZE][4:3] == 2'd2;
    end

    for (int bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin
      cfg_read_bank_select_d[bank] = cfg_local_address[bank][15:7] == (9'h020 + 9'(bank));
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
    for (int root = 0; root < CFG_READ_ROOT_COUNT; root++) begin
      cfg_read_root_d[root] = '0;
      for (int group_index = 0; group_index < CFG_READ_ROOT_SIZE; group_index++)
        cfg_read_root_d[root] |= cfg_read_group_q[root*CFG_READ_ROOT_SIZE+group_index];
    end
    cfg_read_result = '0;
    if (PIPELINE_CFG_READ) begin
      for (int root = 0; root < CFG_READ_ROOT_COUNT; root++)
        cfg_read_result |= cfg_read_root_q[root];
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
    for (int root = 0; root < CFG_READ_ROOT_COUNT; root++)
      cfg_read_root_q[root] <= cfg_read_root_d[root];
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
      cfg_read_root_valid_q <= 1'b0;
    end else begin
      cfg_read_bank_valid_q <= cfg_local_read[0];
      cfg_read_group_valid_q <= cfg_read_bank_valid_q;
      cfg_read_root_valid_q <= cfg_read_group_valid_q;
      cfg_readdatavalid <= PIPELINE_CFG_READ ? cfg_read_root_valid_q : cfg_read_bank_valid_q;
    end
  end

  // Entry enables and valid bits share a nearby four-entry reset leaf. No
  // global release net drives the thousands of duplicated write-enable FFs.
  for (genvar bank = 0; bank < CFG_READ_BANK_COUNT; bank++) begin : g_cfg_commit_bank
    always_ff @(posedge clk) cfg_writedata_q[bank] <= cfg_local_data[bank];
    for (genvar slot = 0; slot < CFG_READ_BANK_SIZE; slot++) begin : g_entry
      localparam int ENTRY = bank*CFG_READ_BANK_SIZE + slot;
      wire selected = cfg_local_write[bank] &&
        cfg_local_address[bank][15:5] == (11'h080 + 11'(ENTRY));
      always_ff @(posedge clk or negedge cfg_enable_reset_n[bank]) begin
        if (!cfg_enable_reset_n[bank]) begin
          cfg_meta_we_q[ENTRY] <= 1'b0;
          cfg_base_we_q[ENTRY] <= 1'b0;
          cfg_size_we_q[ENTRY] <= 1'b0;
          cfg_limit_base_we_q[ENTRY] <= 1'b0;
          cfg_limit_size_we_q[ENTRY] <= 1'b0;
        end else begin
          cfg_meta_we_q[ENTRY] <= selected && cfg_local_address[bank][4:3] == 2'd0;
          cfg_base_we_q[ENTRY] <= selected && cfg_local_address[bank][4:3] == 2'd1;
          cfg_size_we_q[ENTRY] <= selected && cfg_local_address[bank][4:3] == 2'd2;
          cfg_limit_base_we_q[ENTRY] <= selected && cfg_local_address[bank][4:3] == 2'd1;
          cfg_limit_size_we_q[ENTRY] <= selected && cfg_local_address[bank][4:3] == 2'd2;
        end
      end
    end
    always_ff @(posedge clk or negedge cfg_valid_reset_n[bank]) begin
      if (!cfg_valid_reset_n[bank]) begin
        for (int slot = 0; slot < CFG_READ_BANK_SIZE; slot++)
          sat_valid[bank*CFG_READ_BANK_SIZE+slot] <= 1'b0;
      end else begin
        for (int slot = 0; slot < CFG_READ_BANK_SIZE; slot++) begin
          if (cfg_meta_we_q[bank*CFG_READ_BANK_SIZE+slot])
            sat_valid[bank*CFG_READ_BANK_SIZE+slot] <= cfg_writedata_q[bank][28];
        end
      end
    end
  end

  // Keep the payload flops free of asynchronous clears so Quartus can retime
  // the SAT paths. Software must write payload fields before setting
  // the corresponding valid bit.
  always_ff @(posedge clk) begin
    for (int i = 0; i < SAT_TABLE_DEPTH; i++) begin
      if (cfg_meta_we_q[i]) begin
        sat_host_id[i]     <= cfg_writedata_q[i/CFG_READ_BANK_SIZE][63:48];
        sat_group_id[i]    <= cfg_writedata_q[i/CFG_READ_BANK_SIZE][47:32];
        sat_permissions[i] <= cfg_writedata_q[i/CFG_READ_BANK_SIZE][31:29];
      end
      if (cfg_base_we_q[i])
        sat_dcd_region_base[i] <= cfg_writedata_q[i/CFG_READ_BANK_SIZE];
      if (cfg_size_we_q[i])
        sat_dcd_region_size[i] <= cfg_writedata_q[i/CFG_READ_BANK_SIZE];
      if (cfg_limit_base_we_q[i])
        sat_dcd_region_limit[i] <=
          {1'b0, cfg_writedata_q[i/CFG_READ_BANK_SIZE]} + {1'b0, sat_dcd_region_size[i]};
      else if (cfg_limit_size_we_q[i])
        sat_dcd_region_limit[i] <=
          {1'b0, sat_dcd_region_base[i]} + {1'b0, cfg_writedata_q[i/CFG_READ_BANK_SIZE]};
    end
  end

endmodule
