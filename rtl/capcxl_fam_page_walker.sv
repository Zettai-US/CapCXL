`timescale 1ns/1ps

// CapCXL FAM PTE ABI v1, not a host CPU PTE format. Reset requires the
// memory responder to be quiesced too; transaction IDs never wrap in service.
module capcxl_fam_page_walker #(
  parameter int unsigned TIMEOUT_CYCLES = 1024
) (
  input logic clk, rst_n,
  input logic req_valid,
  output logic req_ready,
  input logic [63:0] req_npa,
  input logic [31:0] req_bytes,
  input logic [2:0] req_access,
  input logic [63:0] cfg_root,
  input logic [63:0] cfg_pt_base,
  input logic [64:0] cfg_pt_top,
  input logic [63:0] cfg_data_base,
  input logic [64:0] cfg_data_top,
  output logic mem_req_valid,
  input logic mem_req_ready,
  output logic [63:0] mem_req_addr,
  output logic [31:0] mem_req_id,
  input logic mem_rsp_valid,
  output logic mem_rsp_ready,
  input logic [31:0] mem_rsp_id,
  input logic [63:0] mem_rsp_data,
  input logic mem_rsp_error,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [63:0] rsp_fama,
  output logic rsp_fault,
  output logic [3:0] rsp_reason
);
  localparam logic [3:0] OK = 0, REQUEST = 1, PTE = 2, PERMISSION = 3,
      APERTURE = 4, MEMORY = 5, TIMEOUT = 6, CROSS_LEAF = 7, ID_EXHAUSTED = 8;
  localparam logic [64:0] ADDRESS_LIMIT = {1'b1, 64'b0};
  typedef enum logic [1:0] {IDLE, FETCH, WAIT_RESPONSE, DONE} state_t;
  state_t state;
  logic [63:0] npa, table_base, pt_base, data_base;
  logic [64:0] pt_top, data_top;
  logic [31:0] bytes, timer, next_id, pending_id;
  logic [2:0] access_type, perms;
  logic [1:0] level;
  logic id_exhausted;
  logic [8:0] index;
  logic [64:0] pte_end, data_end, offset_end, leaf_size;
  logic [63:0] pte_address, pte_base, offset_mask, leaf_address;
  logic [2:0] effective_perms;
  logic fetch_allowed, root_valid, malformed, leaf_misaligned;

  always_comb begin
    case (level)
      3: index = npa[47:39];
      2: index = npa[38:30];
      1: index = npa[29:21];
      default: index = npa[20:12];
    endcase
    pte_address = table_base | {52'b0, index, 3'b0};
    pte_end = {1'b0, pte_address} + 65'd8;
    fetch_allowed = pte_address >= pt_base && pte_end <= pt_top;
    root_valid = cfg_root[11:0] == 0 && cfg_root >= cfg_pt_base &&
                 {1'b0, cfg_root} + 65'd4096 <= cfg_pt_top &&
                 cfg_pt_top <= ADDRESS_LIMIT && cfg_data_top <= ADDRESS_LIMIT &&
                 {1'b0, cfg_pt_base} < cfg_pt_top &&
                 {1'b0, cfg_data_base} < cfg_data_top;
    pte_base = {12'b0, mem_rsp_data[51:12], 12'b0};
    malformed = !mem_rsp_data[0] || |mem_rsp_data[63:52] ||
                |mem_rsp_data[11:5];
    effective_perms = perms & mem_rsp_data[4:2];
    case (level)
      2: offset_mask = 64'h3fffffff;
      1: offset_mask = 64'h1fffff;
      default: offset_mask = 64'hfff;
    endcase
    leaf_misaligned = (pte_base & offset_mask) != 0;
    leaf_address = pte_base | (npa & offset_mask);
    data_end = {1'b0, leaf_address} + {33'b0, bytes};
    offset_end = {1'b0, npa & offset_mask} + {33'b0, bytes};
    leaf_size = {1'b0, offset_mask} + 65'd1;
  end

  assign req_ready = state == IDLE;
  assign rsp_valid = state == DONE;
  assign mem_req_valid = state == FETCH && fetch_allowed && !id_exhausted;
  assign mem_req_addr = pte_address;
  assign mem_req_id = next_id;
  assign mem_rsp_ready = rst_n;

  task automatic fault(input logic [3:0] reason);
    rsp_fama <= 0;
    rsp_fault <= 1;
    rsp_reason <= reason;
    state <= DONE;
  endtask

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      npa <= 0; table_base <= 0; pt_base <= 0; pt_top <= 0;
      data_base <= 0; data_top <= 0;
      bytes <= 0; access_type <= 0; perms <= 0; level <= 0;
      timer <= 0; next_id <= 0; pending_id <= 0; id_exhausted <= 0;
      rsp_fama <= 0; rsp_fault <= 0; rsp_reason <= OK;
    end else begin
      case (state)
        IDLE: if (req_valid) begin
          npa <= req_npa; bytes <= req_bytes; access_type <= req_access;
          table_base <= cfg_root; pt_base <= cfg_pt_base; pt_top <= cfg_pt_top;
          data_base <= cfg_data_base; data_top <= cfg_data_top;
          perms <= 3'b111; level <= 3; timer <= 0;
          rsp_fama <= 0; rsp_fault <= 0; rsp_reason <= OK;
          if (req_npa[63:48] != 0 || req_bytes == 0 || req_access == 0)
            fault(REQUEST);
          else if (!root_valid) fault(APERTURE);
          else state <= FETCH;
        end
        FETCH: begin
          if (!fetch_allowed) fault(APERTURE);
          else if (id_exhausted) fault(ID_EXHAUSTED);
          else if (mem_req_ready) begin
            pending_id <= next_id;
            if (next_id == 32'hffffffff) id_exhausted <= 1;
            else next_id <= next_id + 1;
            timer <= 0;
            state <= WAIT_RESPONSE;
          end else if (timer >= TIMEOUT_CYCLES - 1) fault(TIMEOUT);
          else timer <= timer + 1;
        end
        WAIT_RESPONSE: begin
          // Unmatched late responses are consumed but cannot complete this walk.
          if (mem_rsp_valid && mem_rsp_id == pending_id) begin
            timer <= 0;
            if (mem_rsp_error) fault(MEMORY);
            else if (malformed) fault(PTE);
            else if ((access_type & effective_perms) != access_type)
              fault(PERMISSION);
            else if (mem_rsp_data[1]) begin
              if (level == 3 || leaf_misaligned) fault(PTE);
              else if (offset_end > leaf_size) fault(CROSS_LEAF);
              else if (leaf_address < data_base || data_end > data_top ||
                       data_end > ADDRESS_LIMIT ||
                       ({1'b0, leaf_address} < pt_top && data_end > {1'b0, pt_base}))
                fault(APERTURE);
              else begin
                rsp_fama <= leaf_address;
                rsp_fault <= 0;
                rsp_reason <= OK;
                state <= DONE;
              end
            end else if (level == 0) fault(PTE);
            else begin
              table_base <= pte_base;
              perms <= effective_perms;
              level <= level - 1;
              state <= FETCH;
            end
          end else if (timer >= TIMEOUT_CYCLES - 1) fault(TIMEOUT);
          else timer <= timer + 1;
        end
        DONE: if (rsp_ready) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
endmodule
