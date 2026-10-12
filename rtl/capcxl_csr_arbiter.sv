// Two single-outstanding CSR clients. Capture the whole request and retain
// its owner/address through a delayed response (the router decodes address).
module capcxl_csr_arbiter #(
  parameter int TIMEOUT_CYCLES = 1024
)(
  input logic clk, rst_n,
  input logic [1:0][21:0] s_address,
  input logic [1:0] s_read, s_write,
  input logic [1:0][63:0] s_writedata,
  input logic [1:0][7:0] s_byteenable,
  output logic [1:0] s_waitrequest,
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON" *)
  output logic [1:0] s_readdatavalid, s_writeresponsevalid,
  output logic [1:0][63:0] s_readdata,
  output logic [21:0] m_address,
  output logic m_read, m_write,
  output logic [63:0] m_writedata,
  output logic [7:0] m_byteenable,
  input logic m_waitrequest, m_readdatavalid,
  input logic [63:0] m_readdata,
  output logic fault
);
  localparam int TIMER_W = $clog2(TIMEOUT_CYCLES + 1);
  typedef enum logic [1:0] {IDLE, ISSUE, WAIT_DATA} state_t;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON" *)
  state_t state;
  logic owner_q, next_q, read_q;
  logic [TIMER_W-1:0] timer_q;
  wire [1:0] request = s_read | s_write;
  wire grant = request[next_q] ? next_q : !next_q;
  wire accept = rst_n && state == IDLE && |request;
  wire issue_done = state == ISSUE && !m_waitrequest;
  wire read_done = read_q && m_readdatavalid &&
                   (issue_done || state == WAIT_DATA);
  wire expire = timer_q == TIMER_W'(TIMEOUT_CYCLES - 1);

  always_comb begin
    s_waitrequest = '1;
    if (accept) s_waitrequest[grant] = 1'b0;
  end
  assign m_read = rst_n && !fault && state == ISSUE && read_q;
  assign m_write = rst_n && !fault && state == ISSUE && !read_q;

  // Request payload is meaningful only in ISSUE/WAIT_DATA. Snapshot while
  // idle, without the reset/valid/fault fanout in the wide payload enables.
  // The control state still accepts exactly one owner and holds it to reply.
  always_ff @(posedge clk) begin
    if (state == IDLE) begin
      m_address <= s_address[grant];
      m_writedata <= s_writedata[grant];
      m_byteenable <= s_byteenable[grant];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      owner_q <= 0;
      next_q <= 0;
      read_q <= 0;
      timer_q <= 0;
      fault <= 0;
      s_readdatavalid <= 0;
      s_writeresponsevalid <= 0;
      s_readdata <= 0;
    end else begin
      s_readdatavalid <= 0;
      s_writeresponsevalid <= 0;
      if (accept) begin
        next_q <= !grant;
        if (fault) begin
          // Quarantine until reset: an untagged late reply cannot be reused.
          s_readdatavalid[grant] <= s_read[grant];
          s_writeresponsevalid[grant] <= !s_read[grant];
          s_readdata[grant] <= '1;
        end else begin
          owner_q <= grant;
          read_q <= s_read[grant];
          timer_q <= 0;
          state <= ISSUE;
        end
      end else if (state != IDLE) begin
        if (read_done || (issue_done && !read_q)) begin
          if (read_q) begin
            s_readdata[owner_q] <= m_readdata;
            s_readdatavalid[owner_q] <= 1;
          end
          else s_writeresponsevalid[owner_q] <= 1;
          state <= IDLE;
        end else if (expire) begin
          fault <= 1;
          state <= IDLE;
          s_readdatavalid[owner_q] <= read_q;
          s_writeresponsevalid[owner_q] <= !read_q;
          s_readdata[owner_q] <= '1;
        end else begin
          timer_q <= timer_q + 1'b1;
          if (issue_done) state <= WAIT_DATA;
        end
      end
    end
  end
`ifndef SYNTHESIS
  initial if (TIMEOUT_CYCLES < 2) $fatal(1, "CSR timeout must be >= 2");
`endif
endmodule
