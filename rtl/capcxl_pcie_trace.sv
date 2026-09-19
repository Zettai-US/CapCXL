// Passive CXL.io flight recorder. PCIe resets do not erase its history.
module capcxl_pcie_trace #(
  parameter int DEPTH = 256,
  parameter int WORDS = 64,
  parameter int POST_CYCLES = 32,
  parameter int WATCHDOG_CYCLES = 4096,
  parameter int DEBUG_TIMEOUT = 4096
) (
  input logic capture_clk, ref_clk, reset_n,
  input logic [WORDS*32-1:0] sample_data,
  input logic [7:0] events, triggers, reset_levels,
  input logic [255:0] config_stats,
  input logic [1:0] config_stats_snapshot_ack,
  output logic config_stats_snapshot_req,
  input logic scan_clk, scan_cdr, scan_sdr, scan_udr, scan_tdi,
  input logic [7:0] scan_ir,
  output logic scan_tdo,
  input logic debug_waitrequest, debug_readdatavalid,
  input logic [31:0] debug_readdata,
  output logic debug_read,
  output logic [31:0] debug_address
);
  (* async_reg = "true" *) logic [1:0] capture_reset_release, ref_reset_release, scan_reset_release;
  wire capture_reset_n = capture_reset_release[1];
  wire ref_reset_n = ref_reset_release[1];
  wire scan_reset_n = scan_reset_release[1];
  always_ff @(posedge capture_clk or negedge reset_n)
    if (!reset_n) capture_reset_release <= 0;
    else capture_reset_release <= {capture_reset_release[0], 1'b1};
  always_ff @(posedge ref_clk or negedge reset_n)
    if (!reset_n) ref_reset_release <= 0;
    else ref_reset_release <= {ref_reset_release[0], 1'b1};
  always_ff @(posedge scan_clk or negedge reset_n)
    if (!reset_n) scan_reset_release <= 0;
    else scan_reset_release <= {scan_reset_release[0], 1'b1};
  localparam int PTR_W = $clog2(DEPTH);
  localparam int WORD_W = $clog2(WORDS);
  localparam int COUNT_W = PTR_W + 1;
  (* ramstyle = "M20K, no_rw_check" *) logic [WORDS*32-1:0] history [DEPTH];
  logic [63:0] cycles;
  logic [PTR_W-1:0] write_ptr, ptr_gray;
  logic [COUNT_W-1:0] valid_count, count_gray;
  logic frozen, triggered;
  logic [7:0] reason;
  logic [31:0] post_count;
  logic [WORDS*32-1:0] record_data;

  logic freeze_toggle, rearm_toggle, debug_toggle;
  logic [31:0] requested_debug_address;
  (* async_reg = "true" *) logic [2:0] freeze_sync, rearm_sync, debug_sync;
  (* async_reg = "true" *) logic [31:0] debug_addr_sync1, debug_addr_sync2;
  logic freeze_seen, rearm_seen, debug_seen;
  wire freeze_event = freeze_sync[2] != freeze_seen;
  wire rearm_event = rearm_sync[2] != rearm_seen;

  logic debug_busy, debug_accepted, debug_timeout, debug_valid, debug_done;
  logic [31:0] debug_result, debug_age;
  wire debug_accept = debug_read && !debug_waitrequest;
  always_ff @(posedge capture_clk or negedge capture_reset_n) begin
    if (!capture_reset_n) begin
      freeze_sync <= '0;
      rearm_sync <= '0;
      debug_sync <= '0;
      debug_addr_sync1 <= '0;
      debug_addr_sync2 <= '0;
      debug_seen <= 0;
      debug_busy <= 0;
      debug_accepted <= 0;
      debug_timeout <= 0;
      debug_valid <= 0;
      debug_done <= 0;
      debug_result <= 0;
      debug_age <= 0;
      debug_read <= 0;
      debug_address <= 0;
    end else begin
      freeze_sync <= {freeze_sync[1:0], freeze_toggle};
      rearm_sync <= {rearm_sync[1:0], rearm_toggle};
      debug_sync <= {debug_sync[1:0], debug_toggle};
      debug_addr_sync1 <= requested_debug_address;
      debug_addr_sync2 <= debug_addr_sync1;
      if (!debug_busy && !debug_timeout && debug_sync[2] != debug_seen) begin
        debug_seen <= debug_sync[2];
        debug_address <= debug_addr_sync2;
        debug_read <= 1;
        debug_busy <= 1;
        debug_accepted <= 0;
        debug_valid <= 0;
        debug_age <= 0;
      end else if (debug_busy) begin
        debug_age <= debug_age + 1;
        if (debug_accept) begin
          debug_read <= 0;
          debug_accepted <= 1;
        end
        if ((debug_accepted || debug_accept) && debug_readdatavalid) begin
          debug_read <= 0;
          debug_busy <= 0;
          debug_valid <= 1;
          debug_result <= debug_readdata;
          debug_done <= debug_seen;
        end else if (debug_age == DEBUG_TIMEOUT - 1) begin
          debug_read <= 0;
          debug_busy <= 0;
          // Lock out further requests: a late response must not match a new one.
          debug_timeout <= 1;
        end
      end
    end
  end

  logic heartbeat;
  (* async_reg = "true" *) logic [1:0] hb_sync;
  (* async_reg = "true" *) logic [7:0] levels_sync1, levels_sync2;
  (* async_reg = "true" *) logic [2:0] ref_rearm_sync;
  logic ref_rearm_seen, last_hb, clock_lost, watchdog_armed;
  logic [7:0] last_levels, high_seen, falling_seen;
  logic [63:0] ref_cycles, first_fall_cycle, clock_lost_cycle;
  logic [31:0] heartbeat_age;
  wire [7:0] falling = last_levels & ~levels_sync2 & high_seen;
  assign heartbeat = cycles[7];
  always_ff @(posedge ref_clk or negedge ref_reset_n) begin
    if (!ref_reset_n) begin
      hb_sync <= 0;
      levels_sync1 <= 0;
      levels_sync2 <= 0;
      ref_rearm_sync <= 0;
      ref_rearm_seen <= 0;
      last_hb <= 0;
      clock_lost <= 0;
      watchdog_armed <= 0;
      last_levels <= 0;
      high_seen <= 0;
      falling_seen <= 0;
      ref_cycles <= 0;
      first_fall_cycle <= 0;
      clock_lost_cycle <= 0;
      heartbeat_age <= 0;
    end else begin
      hb_sync <= {hb_sync[0], heartbeat};
      levels_sync1 <= reset_levels;
      levels_sync2 <= levels_sync1;
      ref_rearm_sync <= {ref_rearm_sync[1:0], rearm_toggle};
      ref_cycles <= ref_cycles + 1;
      last_levels <= levels_sync2;
      last_hb <= hb_sync[1];
      if (ref_rearm_sync[2] != ref_rearm_seen) begin
        ref_rearm_seen <= ref_rearm_sync[2];
        falling_seen <= 0;
        high_seen <= levels_sync2;
        first_fall_cycle <= 0;
        clock_lost <= 0;
        clock_lost_cycle <= 0;
        heartbeat_age <= 0;
        watchdog_armed <= 0;
      end else begin
        high_seen <= high_seen | levels_sync2;
        falling_seen <= falling_seen | falling;
        if (falling_seen == 0 && falling != 0)
          first_fall_cycle <= ref_cycles;
        if (hb_sync[1] != last_hb) begin
          heartbeat_age <= 0;
          watchdog_armed <= 1;
        end else if (watchdog_armed && heartbeat_age < WATCHDOG_CYCLES)
          heartbeat_age <= heartbeat_age + 1;
        if (watchdog_armed && !clock_lost && heartbeat_age == WATCHDOG_CYCLES - 1) begin
          clock_lost <= 1;
          clock_lost_cycle <= ref_cycles;
        end
      end
    end
  end

  (* async_reg = "true" *) logic [1:0] lost_sync;
  wire [7:0] effective_triggers = triggers | {2'b0, lost_sync[1], freeze_event, 4'b0};
  wire write_event = !frozen && (events != 0 || effective_triggers != 0 ||
                              triggered || cycles[11:0] == 0);
  always_comb begin
    record_data = sample_data;
    record_data[31:0] = cycles[31:0];
    record_data[63:32] = cycles[63:32];
    record_data[95:64] = {16'b0, effective_triggers, events};
  end
  // Separate RAM process preserves dual-clock inference and has no reset tree.
  always_ff @(posedge capture_clk) begin
    if (capture_reset_n && write_event && !rearm_event)
      history[write_ptr] <= record_data;
  end
  always_ff @(posedge capture_clk or negedge capture_reset_n) begin
    if (!capture_reset_n) begin
      cycles <= 0;
      write_ptr <= 0;
      ptr_gray <= 0;
      valid_count <= 0;
      count_gray <= 0;
      frozen <= 0;
      triggered <= 0;
      reason <= 0;
      post_count <= 0;
      freeze_seen <= 0;
      rearm_seen <= 0;
      lost_sync <= 0;
    end else begin
      cycles <= cycles + 1;
      freeze_seen <= freeze_sync[2];
      rearm_seen <= rearm_sync[2];
      lost_sync <= {lost_sync[0], clock_lost};
      if (rearm_event) begin
        write_ptr <= 0;
        ptr_gray <= 0;
        valid_count <= 0;
        count_gray <= 0;
        frozen <= 0;
        triggered <= 0;
        reason <= 0;
        post_count <= 0;
      end else if (!frozen) begin
        if (write_event) begin
          write_ptr <= write_ptr + 1'b1;
          ptr_gray <= ((write_ptr + 1'b1) >> 1) ^ (write_ptr + 1'b1);
          if (valid_count < COUNT_W'(DEPTH)) begin
            valid_count <= valid_count + 1'b1;
            count_gray <= ((valid_count + 1'b1) >> 1) ^ (valid_count + 1'b1);
          end
        end
        if (!triggered && effective_triggers != 0) begin
          triggered <= 1;
          reason <= effective_triggers;
          post_count <= POST_CYCLES;
        end
        if (triggered) begin
          if (post_count <= 1) frozen <= 1;
          else post_count <= post_count - 1;
        end
        if (freeze_event) begin
          frozen <= 1;
          if (!triggered) reason <= 8'h10;
        end
      end
    end
  end

  logic [31:0] shift_data, read_address, read_value;
  logic [WORDS*32-1:0] ram_read;
  (* async_reg = "true" *) logic [PTR_W-1:0] ptr_sync1, ptr_sync2;
  (* async_reg = "true" *) logic [COUNT_W-1:0] count_sync1, count_sync2;
  (* async_reg = "true" *) logic [31:0] meta_sync1, meta_sync2;
  (* async_reg = "true" *) logic [63:0] fall_time_sync1, fall_time_sync2;
  (* async_reg = "true" *) logic [63:0] lost_time_sync1, lost_time_sync2;
  (* async_reg = "true" *) logic [31:0] result_sync1, result_sync2;
  (* async_reg = "true" *) logic [15:0] ref_state_sync1, ref_state_sync2;
  (* async_reg = "true" *) logic [255:0] config_stats_sync1, config_stats_sync2;
  (* async_reg = "true" *) logic [1:0] config_ack_sync1, config_ack_sync2,
                                      config_ack_sync3;
  logic [PTR_W-1:0] read_ptr;
  logic [COUNT_W-1:0] read_count;
  // The wide RAM output is registered in TCK; the host address scan provides
  // more than two TCK cycles before capturing the selected 32-bit word.
  always_ff @(posedge scan_clk)
    ram_read <= history[read_address[WORD_W +: PTR_W]];
  always_comb begin
    read_ptr = ptr_sync2;
    for (int i = PTR_W-2; i >= 0; i--) read_ptr[i] = read_ptr[i+1] ^ ptr_sync2[i];
    read_count = count_sync2;
    for (int i = COUNT_W-2; i >= 0; i--) read_count[i] = read_count[i+1] ^ count_sync2[i];
    read_value = 32'hbad0add0;
    if (read_address < DEPTH*WORDS)
      read_value = ram_read[read_address[WORD_W-1:0]*32 +: 32];
    else case (read_address)
      32'h10000: read_value = 32'h43545243;
      32'h10001: read_value = 2;
      32'h10002: read_value = WORDS;
      32'h10003: read_value = DEPTH;
      32'h10004: read_value = meta_sync2;
      32'h10005: read_value = {{(32-PTR_W){1'b0}}, read_ptr};
      32'h10006: read_value = {{(32-COUNT_W){1'b0}}, read_count};
      32'h10007: read_value = {24'b0, meta_sync2[15:8]};
      32'h10008: read_value = fall_time_sync2[31:0];
      32'h10009: read_value = fall_time_sync2[63:32];
      32'h1000a: read_value = {24'b0, ref_state_sync2[15:8]};
      32'h1000b: read_value = {24'b0, ref_state_sync2[7:0]};
      32'h1000c: read_value = lost_time_sync2[31:0];
      32'h1000d: read_value = lost_time_sync2[63:32];
      32'h1000e: read_value = {28'b0,
          (debug_toggle != meta_sync2[7]) && !meta_sync2[4],
          meta_sync2[5] && (debug_toggle == meta_sync2[7]), meta_sync2[4:3]};
      32'h1000f: read_value = result_sync2;
      32'h10010: read_value = {30'b0, rearm_toggle != meta_sync2[17],
          rearm_toggle != meta_sync2[16]};
      32'h10011, 32'h10012, 32'h10013, 32'h10014,
      32'h10015, 32'h10016, 32'h10017, 32'h10018:
          read_value = config_stats_sync2[(read_address - 32'h10011)*32 +: 32];
      32'h10019: read_value = {28'b0,
          (config_ack_sync3 == {2{config_stats_snapshot_req}}),
          config_ack_sync3, config_stats_snapshot_req};
      default: read_value = 32'hbad0add0;
    endcase
  end
  assign scan_tdo = shift_data[0];
  always_ff @(posedge scan_clk or negedge scan_reset_n) begin
    if (!scan_reset_n) begin
      shift_data <= 0;
      read_address <= 0;
      freeze_toggle <= 0;
      rearm_toggle <= 0;
      debug_toggle <= 0;
      requested_debug_address <= 0;
      ptr_sync1 <= 0;
      ptr_sync2 <= 0;
      count_sync1 <= 0;
      count_sync2 <= 0;
      meta_sync1 <= 0;
      meta_sync2 <= 0;
      fall_time_sync1 <= 0;
      fall_time_sync2 <= 0;
      lost_time_sync1 <= 0;
      lost_time_sync2 <= 0;
      result_sync1 <= 0;
      result_sync2 <= 0;
      ref_state_sync1 <= 0;
      ref_state_sync2 <= 0;
      config_stats_sync1 <= 0;
      config_stats_sync2 <= 0;
      config_ack_sync1 <= 0;
      config_ack_sync2 <= 0;
      config_ack_sync3 <= 0;
      config_stats_snapshot_req <= 0;
    end else begin
      ptr_sync1 <= ptr_gray;
      ptr_sync2 <= ptr_sync1;
      count_sync1 <= count_gray;
      count_sync2 <= count_sync1;
      meta_sync1 <= {14'b0, ref_rearm_seen, rearm_seen, reason,
                     debug_done, debug_seen, debug_valid, debug_timeout,
                     debug_busy, clock_lost, triggered, frozen};
      meta_sync2 <= meta_sync1;
      fall_time_sync1 <= first_fall_cycle;
      fall_time_sync2 <= fall_time_sync1;
      lost_time_sync1 <= clock_lost_cycle;
      lost_time_sync2 <= lost_time_sync1;
      result_sync1 <= debug_result;
      result_sync2 <= result_sync1;
      ref_state_sync1 <= {falling_seen, levels_sync2};
      ref_state_sync2 <= ref_state_sync1;
      config_stats_sync1 <= config_stats;
      config_stats_sync2 <= config_stats_sync1;
      config_ack_sync1 <= config_stats_snapshot_ack;
      config_ack_sync2 <= config_ack_sync1;
      config_ack_sync3 <= config_ack_sync2;
      if (scan_cdr) shift_data <= scan_ir == 8'h02 ? read_value : 0;
      else if (scan_sdr) shift_data <= {scan_tdi, shift_data[31:1]};
      if (scan_udr) begin
        case (scan_ir)
          8'h01: read_address <= shift_data;
          8'h03: begin
            if (shift_data[0]) freeze_toggle <= ~freeze_toggle;
            if (shift_data[1]) rearm_toggle <= ~rearm_toggle;
          end
          8'h04: begin
            if (!meta_sync2[3] && !meta_sync2[4] && debug_toggle == meta_sync2[7]) begin
              requested_debug_address <= shift_data;
              debug_toggle <= ~debug_toggle;
            end
          end
          8'h05: begin
            if (shift_data[0] &&
                config_ack_sync3 == {2{config_stats_snapshot_req}})
              config_stats_snapshot_req <= ~config_stats_snapshot_req;
          end
          default: ;
        endcase
      end
    end
  end
endmodule
