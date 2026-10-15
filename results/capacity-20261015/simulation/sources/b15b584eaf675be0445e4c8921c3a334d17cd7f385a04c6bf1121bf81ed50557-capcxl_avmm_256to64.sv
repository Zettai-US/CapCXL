//------------------------------------------------------------------------------
// 256-bit CXL PIO BAR Avalon-MM to 64-bit CapCXL CSR adapter
//------------------------------------------------------------------------------

`timescale 1ns/1ps

module capcxl_avmm_256to64 (
  input  logic         clk,
  input  logic         rst_n,

  input  logic [63:0]  s_address,
  input  logic         s_read,
  output logic [255:0] s_readdata,
  output logic         s_readdatavalid,
  input  logic         s_write,
  input  logic [255:0] s_writedata,
  input  logic [31:0]  s_byteenable,
  input  logic [4:0]   s_burstcount,
  output logic         s_waitrequest,
  output logic [1:0]   s_response,
  output logic         s_writeresponsevalid,

  output logic [21:0]  m_address,
  output logic         m_read,
  output logic         m_write,
  output logic [63:0]  m_writedata,
  output logic [7:0]   m_byteenable,
  input  logic         m_waitrequest,
  input  logic [63:0]  m_readdata,
  input  logic         m_readdatavalid
);

  localparam logic [1:0] AVMM_OKAY   = 2'b00;
  localparam logic [1:0] AVMM_DECERR = 2'b11;

  typedef enum logic [1:0] {
    IDLE,
    ISSUE_READ,
    WAIT_READ_DATA,
    ISSUE_WRITE
  } state_t;

  state_t state;
  // Keep lane selection and the request snapshot on this side of the CSR
  // boundary; retiming the snapshot pulled vendor request decode into it.
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
  logic [1:0] lane_q;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
  logic [21:0] address_q;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
  logic [63:0] writedata_q;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *)
  logic [7:0] byteenable_q;

  logic [3:0] lane_used;
  logic [1:0] selected_lane;
  logic       exactly_one_lane;
  logic       request_valid;

  always_comb begin
    lane_used[0] = |s_byteenable[7:0];
    lane_used[1] = |s_byteenable[15:8];
    lane_used[2] = |s_byteenable[23:16];
    lane_used[3] = |s_byteenable[31:24];

    selected_lane = 2'd0;
    unique case (lane_used)
      4'b0001: selected_lane = 2'd0;
      4'b0010: selected_lane = 2'd1;
      4'b0100: selected_lane = 2'd2;
      4'b1000: selected_lane = 2'd3;
      default: selected_lane = 2'd0;
    endcase

    exactly_one_lane = (lane_used == 4'b0001) ||
                       (lane_used == 4'b0010) ||
                       (lane_used == 4'b0100) ||
                       (lane_used == 4'b1000);
    request_valid = (s_read ^ s_write) &&
                    (s_burstcount == 5'd1) &&
                    (s_address[4:0] == 5'b0) &&
                    (s_address[63:22] == 42'b0) &&
                    exactly_one_lane;
  end

  always_comb begin
    s_waitrequest = (state != IDLE);

    m_address = address_q;
    m_read = (state == ISSUE_READ);
    m_write = (state == ISSUE_WRITE);
    m_writedata = writedata_q;
    m_byteenable = byteenable_q;
  end

  // The state machine qualifies this payload. Capture in IDLE and hold it
  // throughout downstream stalls; payload reset is unnecessary and prevents
  // retiming across the heavily loaded CSR address bus.
  always_ff @(posedge clk) begin
    if (state == IDLE) begin
      lane_q <= selected_lane;
      // Accepted requests have s_address[4:0] == 0, so no adder is needed.
      address_q <= {s_address[21:5], selected_lane, 3'b000};
      unique case (selected_lane)
        2'd0: begin
          writedata_q <= s_writedata[63:0];
          byteenable_q <= s_byteenable[7:0];
        end
        2'd1: begin
          writedata_q <= s_writedata[127:64];
          byteenable_q <= s_byteenable[15:8];
        end
        2'd2: begin
          writedata_q <= s_writedata[191:128];
          byteenable_q <= s_byteenable[23:16];
        end
        default: begin
          writedata_q <= s_writedata[255:192];
          byteenable_q <= s_byteenable[31:24];
        end
      endcase
    end
  end

  // A response's data and lane are qualified by the registered valid/status.
  // Keep this wide payload outside the request-error and reset control cones.
  logic [63:0] response_data_q;
  logic [3:0] response_lane_q;
  always_ff @(posedge clk) begin
    response_data_q <= m_readdata;
    for (int lane = 0; lane < 4; lane++) response_lane_q[lane] <= lane_q == 2'(lane);
  end
  always_comb begin
    for (int lane = 0; lane < 4; lane++)
      s_readdata[lane*64 +: 64] = (s_readdatavalid && s_response == AVMM_OKAY && response_lane_q[lane])
                                  ? response_data_q : 64'b0;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      s_readdatavalid <= 1'b0;
      s_response <= AVMM_OKAY;
      s_writeresponsevalid <= 1'b0;
    end else begin
      s_readdatavalid <= 1'b0;
      s_writeresponsevalid <= 1'b0;

      unique case (state)
        IDLE: begin
          if (s_read || s_write) begin
            if (!request_valid) begin
              s_response <= AVMM_DECERR;
              if (s_read) begin
                s_readdatavalid <= 1'b1;
              end
              if (s_write)
                s_writeresponsevalid <= 1'b1;
            end else begin
              s_response <= AVMM_OKAY;
              state <= s_read ? ISSUE_READ : ISSUE_WRITE;
            end
          end
        end

        ISSUE_READ: begin
          if (!m_waitrequest) begin
            if (m_readdatavalid) begin
              s_readdatavalid <= 1'b1;
              s_response <= AVMM_OKAY;
              state <= IDLE;
            end else begin
              state <= WAIT_READ_DATA;
            end
          end
        end

        WAIT_READ_DATA: begin
          if (m_readdatavalid) begin
            s_readdatavalid <= 1'b1;
            s_response <= AVMM_OKAY;
            state <= IDLE;
          end
        end

        ISSUE_WRITE: begin
          if (!m_waitrequest) begin
            s_writeresponsevalid <= 1'b1;
            s_response <= AVMM_OKAY;
            state <= IDLE;
          end
        end

        default: state <= IDLE;
      endcase
    end
  end

endmodule
