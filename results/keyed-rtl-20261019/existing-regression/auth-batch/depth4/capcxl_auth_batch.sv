`timescale 1ns/1ps
// Optional authorization front-end, not connected to the board top.
// A query must check the entire footprint against HDM, SAT and trusted CEU
// context. ctx is a trusted descriptor identity, NOT a requester-supplied tag.
// Management asserts pause, waits for idle AND downstream ownership drain,
// updates policy, then resumes. idle alone does not mean memory has retired.
// Payload includes original byte enables; callers supply the full backend
// footprint (64 bytes even for a partial line write). No CXL packets are merged.
module capcxl_auth_batch #(
  parameter int DEPTH = 4,
  parameter int COLLECT_CYCLES = 4,
  parameter int PAYLOAD_W = 576,
  parameter int ID_W = 16,
  parameter int CTX_W = 32
) (
  input logic clk, rst_n, pause,
  output logic idle,
  input logic req_valid,
  output logic req_ready,
  input logic [63:0] req_addr,
  input logic [31:0] req_bytes,
  input logic [15:0] req_host,
  input logic [CTX_W-1:0] req_ctx,
  input logic [2:0] req_rights,
  input logic [ID_W-1:0] req_id,
  input logic [PAYLOAD_W-1:0] req_payload,
  output logic query_valid,
  input logic query_ready,
  output logic [63:0] query_addr,
  output logic [31:0] query_bytes,
  output logic [15:0] query_host,
  output logic [CTX_W-1:0] query_ctx,
  output logic [2:0] query_rights,
  input logic decision_valid,
  output logic decision_ready,
  input logic decision_allow,
  output logic out_valid,
  input logic out_ready,
  output logic out_allow,
  output logic [63:0] out_addr,
  output logic [31:0] out_bytes,
  output logic [ID_W-1:0] out_id,
  output logic [PAYLOAD_W-1:0] out_payload
);
  localparam int CW = $clog2(DEPTH+1) < 1 ? 1 : $clog2(DEPTH+1);
  localparam int IW = $clog2(DEPTH) < 1 ? 1 : $clog2(DEPTH);
  localparam int TW = $clog2(COLLECT_CYCLES+1) < 1 ? 1 : $clog2(COLLECT_CYCLES+1);
  typedef enum logic [2:0] {EMPTY, COLLECT, ISSUE, WAIT_DECISION, REPLAY} state_t;
  state_t state;
  logic [CW-1:0] count, index;
  logic [TW-1:0] age;
  logic individual;
  logic [63:0] addresses [DEPTH];
  logic [31:0] lengths [DEPTH];
  logic [ID_W-1:0] ids [DEPTH];
  logic [PAYLOAD_W-1:0] payloads [DEPTH];
  logic allowed [DEPTH];
  logic [15:0] host;
  logic [CTX_W-1:0] context_id;
  logic [2:0] rights;
  logic [64:0] end_addr, next_end, span;
  logic compatible;

  initial begin
    if (DEPTH < 1 || DEPTH > 16 || COLLECT_CYCLES < 1)
      $fatal(1, "Invalid authorization batch parameters");
  end
  always_comb begin
    next_end = {1'b0,req_addr} + {33'b0,req_bytes};
    span = next_end - {1'b0,addresses[0]};
    compatible = req_bytes != 0 && rights != 0 && req_host == host &&
      req_ctx == context_id && req_rights == rights &&
      {1'b0,req_addr} == end_addr && !end_addr[64] &&
      next_end <= {1'b1,64'b0} && span <= 65'h0ffffffff &&
      lengths[0] != 0 && count < CW'(DEPTH);
    idle = state == EMPTY;
    req_ready = !pause && (state == EMPTY || (state == COLLECT && compatible));
    query_valid = state == ISSUE;
    query_addr = individual ? addresses[IW'(index)] : addresses[0];
    query_bytes = individual ? lengths[IW'(index)] : 32'(end_addr - {1'b0,addresses[0]});
    query_host = host;
    query_ctx = context_id;
    query_rights = rights;
    decision_ready = state == WAIT_DECISION;
    out_valid = state == REPLAY;
    out_allow = allowed[IW'(index)];
    out_id = ids[IW'(index)];
    out_bytes = lengths[IW'(index)];
    out_addr = out_allow ? addresses[IW'(index)] : 64'b0;
    out_payload = out_allow ? payloads[IW'(index)] : '0;
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= EMPTY; count <= '0; index <= '0; age <= '0;
      individual <= 0; host <= '0; context_id <= '0; rights <= '0; end_addr <= '0;
      for (int i=0;i<DEPTH;i++) begin
        addresses[i] <= '0; lengths[i] <= '0; ids[i] <= '0;
        payloads[i] <= '0; allowed[i] <= 0;
      end
    end else begin
      case (state)
        EMPTY: if (req_valid && req_ready) begin
          addresses[0] <= req_addr; lengths[0] <= req_bytes;
          ids[0] <= req_id; payloads[0] <= req_payload;
          host <= req_host; context_id <= req_ctx; rights <= req_rights;
          end_addr <= next_end; count <= CW'(1); index <= '0;
          age <= '0; individual <= 0;
          state <= DEPTH == 1 ? ISSUE : COLLECT;
        end
        COLLECT: begin
          age <= age + TW'(1);
          if (pause || (req_valid && !compatible) || age == TW'(COLLECT_CYCLES-1))
            state <= ISSUE;
          if (req_valid && req_ready) begin
            addresses[IW'(count)] <= req_addr; lengths[IW'(count)] <= req_bytes;
            ids[IW'(count)] <= req_id; payloads[IW'(count)] <= req_payload;
            end_addr <= next_end; count <= count + CW'(1);
            if (count == CW'(DEPTH-1)) state <= ISSUE;
          end
        end
        ISSUE: if (query_ready) state <= WAIT_DECISION;
        WAIT_DECISION: if (decision_valid) begin
          if (!individual && !decision_allow && count > CW'(1)) begin
            // A union of independently valid grants may not cover one query.
            individual <= 1; index <= '0; state <= ISSUE;
          end else if (individual) begin
            allowed[IW'(index)] <= decision_allow;
            if (index + CW'(1) == count) begin index <= '0; state <= REPLAY; end
            else begin index <= index + CW'(1); state <= ISSUE; end
          end else begin
            for (int i=0;i<DEPTH;i++) allowed[i] <= decision_allow;
            index <= '0; state <= REPLAY;
          end
        end
        REPLAY: if (out_ready) begin
          if (index + CW'(1) == count) begin
            state <= EMPTY; count <= '0; index <= '0;
          end else index <= index + CW'(1);
        end
        default: state <= EMPTY;
      endcase
    end
  end
endmodule
