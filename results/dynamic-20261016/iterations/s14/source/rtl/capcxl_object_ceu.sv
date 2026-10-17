`timescale 1ns/1ps
// One stripe's demand-filled object directory. The memory port is private to
// the board adapter: it must never be reachable from ordinary CXL requests.
// No transaction is re-used after a timeout: a sticky fault blocks admission
// until the complete memory path is reset/quiesced. This prevents late replies
// from authorizing a later request. All configuration uses pause + BOTH idle.
module capcxl_object_ceu #(
  parameter logic [63:0] RAW_BYTES = capcxl_object_pkg::OBJECT_RAW_BYTES,
  parameter logic [63:0] PAYLOAD_BYTES = capcxl_object_pkg::OBJECT_PAYLOAD_BYTES,
  parameter int SLICE = 0,
  parameter int CACHE_LINES = capcxl_object_pkg::OBJECT_CACHE_LINES,
  parameter int TIMEOUT_CYCLES = 65536
)(
  input logic clk, rst_n,
  input logic req_valid,
  output logic req_ready,
  input logic [51:0] req_dpa,
  input logic req_write,
  input logic [15:0] req_host,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic rsp_allow,
  input logic cfg_valid,
  output logic cfg_ready,
  input logic cfg_quiesced,
  input logic [2:0] cfg_command,
  input logic [24:0] cfg_object,
  input logic [127:0] cfg_record,
  output logic cfg_done, cfg_error,
  output logic [127:0] cfg_readback,
  output logic idle, armed, fault,
  output logic [63:0] lookups, hits, misses, fills, denied, invalidations,
  output logic mem_valid,
  input logic mem_ready,
  output logic mem_write,
  output logic [51:0] mem_address,
  output logic [511:0] mem_wdata,
  output logic [63:0] mem_wstrb,
  input logic mem_rsp_valid,
  output logic mem_rsp_ready,
  input logic [511:0] mem_rdata,
  input logic mem_error
);
  import capcxl_object_pkg::*;
  localparam int CW = $clog2(CACHE_LINES);
  localparam int TW = $clog2(TIMEOUT_CYCLES+1);
  localparam logic [24:0] OBJECTS = 25'(PAYLOAD_BYTES >> OBJECT_SHIFT);
  localparam logic [22:0] LAST_LINE = 23'((PAYLOAD_BYTES >> (OBJECT_SHIFT+2))-1);
  typedef enum logic [3:0] {IDLE, CACHE_READ, CACHE_CHECK, FETCH, FETCH_WAIT,
    RECORD_SELECT, RECORD_CHECK, RESPONSE, CFG_PREPARE, CFG_WRITE, CFG_WRITE_WAIT, CFG_VERIFY,
    CFG_VERIFY_WAIT, CFG_VERIFY_CHECK, CFG_COMPLETE, LOCKED} state_t;
  state_t state;
  logic [CACHE_LINES-1:0] cache_valid;
  logic [22:0] cache_tag [CACHE_LINES];
  // Synchronous read without a data reset permits block RAM inference.
  logic [511:0] cache_data [CACHE_LINES];
  logic [511:0] line_q;
  logic [22:0] tag_q;
  logic valid_q;
  logic [24:0] object_q;
  logic [9:0] offset_q;
  logic write_q;
  logic probe_q;
  logic [15:0] host_q;
  logic [22:0] cfg_line;
  logic [2:0] command_q;
  logic [127:0] record_q;
  logic [TW-1:0] timer;
  object_record_t selected_record;
  object_record_t record_check_q;
  logic [30:0] record_crc_q;
  logic [511:0] prepared_write_data, write_data_q;
  logic verify_ok_q;
  wire [CW-1:0] cache_index = object_q[2 +: CW];
  wire [22:0] object_line = object_q[24:2];
  wire [22:0] active_line = (state == FETCH || state == FETCH_WAIT) ? object_line : cfg_line;
  wire expired = timer == TW'(TIMEOUT_CYCLES-1);
  wire cfg_is_read = command_q == OBJ_READ;
  wire cfg_is_init = command_q == OBJ_INIT;
  wire [1:0] lane = object_q[1:0];
  assign selected_record = object_record_t'(line_q[128*lane +: 128]);

  initial begin
    assert(CACHE_LINES >= 2 && CACHE_LINES <= 256 && (CACHE_LINES & (CACHE_LINES-1)) == 0)
      else $fatal(1,"Object cache must have 2..256 power-of-two lines");
    assert(PAYLOAD_BYTES != 0 && PAYLOAD_BYTES[11:0] == 0 &&
           PAYLOAD_BYTES + (PAYLOAD_BYTES >> 5) <= RAW_BYTES &&
           (PAYLOAD_BYTES >> OBJECT_SHIFT) < (64'd1 << 25) && (SLICE == 0 || SLICE == 1))
      else $fatal(1,"Object-directory geometry does not fit");
    assert(TIMEOUT_CYCLES >= 8) else $fatal(1,"Timeout too short");
  end
  assign idle = state == IDLE;
  assign req_ready = rst_n && state == IDLE && !cfg_valid && !fault;
  assign cfg_ready = rst_n && state == IDLE && !fault;
  assign rsp_valid = state == RESPONSE;
  assign mem_valid = state == FETCH || state == CFG_WRITE || state == CFG_VERIFY;
  assign mem_write = state == CFG_WRITE;
  // Striping discards DPA bit 6 in mc_top. Replicas occupy the same local
  // line in their own channel. Four independent records share each read.
  assign mem_address = 52'(PAYLOAD_BYTES) + {22'b0,active_line,7'b0} + 52'(SLICE*64);
  assign mem_rsp_ready = state == FETCH_WAIT || state == CFG_WRITE_WAIT ||
                         state == CFG_VERIFY_WAIT || state == LOCKED;
  always_comb begin
    prepared_write_data = 0;
    mem_wstrb = cfg_is_init ? 64'hffff_ffff_ffff_ffff : (64'hffff << (16*lane));
    for (int k=0; k<4; k++) begin
      prepared_write_data[128*k +: 128] = record_q;
      prepared_write_data[128*k +: 25] = {cfg_line,2'(k)};
      prepared_write_data[128*k+97 +: 31] = object_crc31(prepared_write_data[128*k +: 97]);
    end
  end
  assign mem_wdata = write_data_q;
  always_ff @(posedge clk) begin
    if (state == CFG_PREPARE) write_data_q <= prepared_write_data;
    if (state == RECORD_SELECT) begin
      record_check_q <= selected_record;
      record_crc_q <= object_crc31(selected_record[96:0]);
    end
    if (state == CACHE_READ) begin
      line_q <= cache_data[cache_index];
      tag_q <= cache_tag[cache_index];
      valid_q <= cache_valid[cache_index];
    end
    if (state == FETCH_WAIT && mem_rsp_valid && !mem_error) begin
      line_q <= mem_rdata;
      cache_data[cache_index] <= mem_rdata;
      cache_tag[cache_index] <= object_line;
    end
    if (state == CFG_VERIFY_WAIT && mem_rsp_valid) begin
      // Register the wide readback comparison before it fans out to armed,
      // fault, state and initialization progress. Preserve full-line checking
      // for INIT and selected-record checking for partial UPDATE.
      verify_ok_q <= !mem_error && (cfg_is_read ||
        (cfg_is_init ? mem_rdata == mem_wdata :
         mem_rdata[128*lane +: 128] == mem_wdata[128*lane +: 128]));
    end
  end
  task automatic lock_fault;
    fault <= 1;
    armed <= 0;
    cache_valid <= 0;
    cfg_error <= 1;
    state <= LOCKED;
  endtask
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE; cache_valid <= 0; object_q <= 0; offset_q <= 0;
      write_q <= 0; probe_q <= 0; host_q <= 0; cfg_line <= 0; command_q <= 0;
      record_q <= 0; timer <= 0; rsp_allow <= 0;
      cfg_done <= 0; cfg_error <= 0; cfg_readback <= 0;
      armed <= 0; fault <= 0;
      lookups <= 0; hits <= 0; misses <= 0; fills <= 0;
      denied <= 0; invalidations <= 0;
    end else begin
      cfg_done <= 0;
      case (state)
        IDLE: begin
          timer <= 0;
          if (cfg_valid && cfg_ready) begin
            cfg_error <= 0;
            command_q <= cfg_command; object_q <= cfg_object;
            record_q <= cfg_record; cfg_line <= cfg_object[24:2];
            if (!cfg_quiesced || cfg_object >= OBJECTS ||
                cfg_command < OBJ_INIT || cfg_command > OBJ_CHECK) begin
              cfg_error <= 1; state <= CFG_COMPLETE;
            end else begin
              if (cfg_command != OBJ_CHECK) begin
                cache_valid <= 0; invalidations <= invalidations+1;
              end
              case (cfg_command)
                OBJ_INIT: begin armed <= 0; cfg_line <= 0; state <= CFG_PREPARE; end
                OBJ_UPDATE: state <= CFG_PREPARE;
                OBJ_INVALIDATE: state <= CFG_COMPLETE;
                OBJ_READ: state <= CFG_VERIFY;
                OBJ_CHECK: begin
                  // Privileged, non-destructive policy probe through the
                  // SAME demand fetch/cache/check states as CXL traffic.
                  // No denied CXL load is needed to test revocation on a CPU.
                  probe_q <= 1; rsp_allow <= 0; lookups <= lookups+1;
                  host_q <= cfg_record[43:28]; write_q <= cfg_record[27];
                  offset_q <= cfg_record[53:44];
                  state <= armed && cfg_record[49:44] == 0 ? CACHE_READ : RESPONSE;
                end
                default: state <= CFG_COMPLETE;
              endcase
            end
          end else if (req_valid && req_ready) begin
            lookups <= lookups+1;
            object_q <= req_dpa[34:10]; offset_q <= req_dpa[9:0];
            write_q <= req_write; host_q <= req_host; rsp_allow <= 0; probe_q <= 0;
            if (!armed || req_dpa >= 52'(PAYLOAD_BYTES) || req_dpa[5:0] != 0) begin
              state <= RESPONSE;
            end else state <= CACHE_READ;
          end
        end
        CACHE_READ: state <= CACHE_CHECK;
        CACHE_CHECK: begin
          if (valid_q && tag_q == object_line) begin hits <= hits+1; state <= RECORD_SELECT; end
          else begin misses <= misses+1; state <= FETCH; timer <= 0; end
        end
        FETCH: begin
          if (mem_ready) begin state <= FETCH_WAIT; timer <= 0; end
          else if (expired) begin lock_fault(); rsp_allow <= 0; end
          else timer <= timer+1;
        end
        FETCH_WAIT: begin
          if (mem_rsp_valid) begin
            timer <= 0;
            if (mem_error) begin lock_fault(); rsp_allow <= 0; end
            else begin
              cache_valid[cache_index] <= 1; fills <= fills+1;
              state <= RECORD_SELECT;
            end
          end else if (expired) begin lock_fault(); rsp_allow <= 0; end
          else timer <= timer+1;
        end
        RECORD_SELECT: state <= RECORD_CHECK;
        RECORD_CHECK: begin
          rsp_allow <= record_check_q.valid && record_check_q.check_bits == record_crc_q &&
            record_check_q.object_id == object_q && record_check_q.host_id == host_q &&
            (write_q ? record_check_q.write_allowed : record_check_q.read_allowed) &&
            record_check_q.lower <= offset_q &&
            {1'b0,offset_q}+11'd64 <= record_check_q.upper && record_check_q.upper <= 1024;
          state <= RESPONSE;
        end
        RESPONSE: if (rsp_ready || probe_q) begin
          if (!rsp_allow) denied <= denied+1;
          if (probe_q) begin
            cfg_readback <= {127'b0,rsp_allow}; state <= CFG_COMPLETE; probe_q <= 0;
          end else state <= IDLE;
        end
        CFG_PREPARE: state <= CFG_WRITE;
        CFG_WRITE: begin
          if (mem_ready) begin state <= CFG_WRITE_WAIT; timer <= 0; end
          else if (expired) lock_fault();
          else timer <= timer+1;
        end
        CFG_WRITE_WAIT: begin
          if (mem_rsp_valid) begin
            timer <= 0;
            if (mem_error) lock_fault(); else state <= CFG_VERIFY;
          end else if (expired) lock_fault();
          else timer <= timer+1;
        end
        CFG_VERIFY: begin
          if (mem_ready) begin state <= CFG_VERIFY_WAIT; timer <= 0; end
          else if (expired) lock_fault();
          else timer <= timer+1;
        end
        CFG_VERIFY_WAIT: begin
          if (mem_rsp_valid) begin
            timer <= 0;
            cfg_readback <= mem_rdata[128*lane +: 128];
            state <= CFG_VERIFY_CHECK;
          end else if (expired) lock_fault();
          else timer <= timer+1;
        end
        CFG_VERIFY_CHECK: begin
          if (!verify_ok_q) lock_fault();
          else if (cfg_is_init && cfg_line != LAST_LINE) begin
            cfg_line <= cfg_line+1; state <= CFG_PREPARE;
          end else begin
            if (cfg_is_init) armed <= 1;
            state <= CFG_COMPLETE;
          end
        end
        CFG_COMPLETE: begin cfg_done <= 1; state <= IDLE; end
        LOCKED: begin
          // Never reuse an unresolved transaction. Management sees sticky
          // FAULT; the adapter completes the owned host request as an error.
          cfg_done <= 1;
        end
        default: lock_fault();
      endcase
    end
  end
endmodule
