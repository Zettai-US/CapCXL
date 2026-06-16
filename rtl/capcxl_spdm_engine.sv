//------------------------------------------------------------------------------
// CapCXL SPDM Engine - Secure Key Establishment via SPDM
//------------------------------------------------------------------------------
// Implements the device-side SPDM (Security Protocol and Data Model) responder
// for establishing a shared secret between the host CPU and the CXL device.
//
// SPDM (DMTF DSP0274) provides:
//   1. Mutual authentication between host and CXL device
//   2. Secure session key establishment via KEY_EXCHANGE
//   3. The derived session key is provisioned to the CEU as the XOR secret
//
// Protocol flow:
//   Host                          Device (this module)
//   GET_VERSION        -------->  VERSION
//   GET_CAPABILITIES   -------->  CAPABILITIES
//   NEGOTIATE_ALGORITHMS ------->  ALGORITHMS
//   GET_DIGESTS        -------->  DIGESTS
//   GET_CERTIFICATE    -------->  CERTIFICATE
//   CHALLENGE          -------->  CHALLENGE_AUTH
//   KEY_EXCHANGE       -------->  KEY_EXCHANGE_RSP
//                                 -> CEU receives derived key
//
// Transport: CXL DOE (Data Object Exchange) mailbox via AVMM CSR interface
//
// Crypto: Uses a lightweight HMAC-based key derivation (HKDF-like).
//   In production, replace with a certified hardware crypto engine.
//   For the FPGA prototype, we use a simplified HMAC-SHA256 core.
//------------------------------------------------------------------------------

module capcxl_spdm_engine
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- DOE Mailbox interface (from CXL IP's CSR AVMM) ---
  // The CXL IP routes SPDM messages to this interface via DOE
  input  logic [21:0]                   doe_avmm_address,
  input  logic                          doe_avmm_read,
  input  logic                          doe_avmm_write,
  input  logic [63:0]                   doe_avmm_writedata,
  input  logic [7:0]                    doe_avmm_byteenable,
  output logic [63:0]                   doe_avmm_readdata,
  output logic                          doe_avmm_readdatavalid,
  output logic                          doe_avmm_waitrequest,

  // --- Key output to CEU ---
  output logic [CAP_TOKEN_WIDTH-1:0]    spdm_derived_key,
  output logic                          spdm_key_valid,

  // --- Extended key output (256-bit session key for future use) ---
  output logic [255:0]                  spdm_session_key,
  output logic                          spdm_session_established,

  // --- Device identity (from CXL IP) ---
  input  logic [63:0]                   dev_serial_num,
  input  logic                          dev_serial_num_valid,

  // --- Status ---
  output logic [3:0]                    spdm_state,
  output logic                          spdm_error
);

  //--------------------------------------------------------------------------
  // SPDM Protocol State Machine
  //--------------------------------------------------------------------------
  typedef enum logic [3:0] {
    SPDM_IDLE              = 4'h0,
    SPDM_WAIT_VERSION      = 4'h1,
    SPDM_WAIT_CAPABILITIES = 4'h2,
    SPDM_WAIT_ALGORITHMS   = 4'h3,
    SPDM_WAIT_DIGESTS      = 4'h4,
    SPDM_WAIT_CERTIFICATE  = 4'h5,
    SPDM_WAIT_CHALLENGE    = 4'h6,
    SPDM_WAIT_KEY_EXCHANGE = 4'h7,
    SPDM_SESSION_ACTIVE    = 4'h8,
    SPDM_ERROR_STATE       = 4'hF
  } spdm_state_t;

  spdm_state_t state, next_state;
  assign spdm_state = state;

  // SPDM message codes (DMTF DSP0274)
  localparam [7:0] SPDM_GET_VERSION         = 8'h84;
  localparam [7:0] SPDM_VERSION             = 8'h04;
  localparam [7:0] SPDM_GET_CAPABILITIES    = 8'hE1;
  localparam [7:0] SPDM_CAPABILITIES        = 8'h61;
  localparam [7:0] SPDM_NEGOTIATE_ALGORITHMS = 8'hE3;
  localparam [7:0] SPDM_ALGORITHMS          = 8'h63;
  localparam [7:0] SPDM_GET_DIGESTS         = 8'h81;
  localparam [7:0] SPDM_DIGESTS             = 8'h01;
  localparam [7:0] SPDM_GET_CERTIFICATE     = 8'h82;
  localparam [7:0] SPDM_CERTIFICATE         = 8'h02;
  localparam [7:0] SPDM_CHALLENGE           = 8'h83;
  localparam [7:0] SPDM_CHALLENGE_AUTH       = 8'h03;
  localparam [7:0] SPDM_KEY_EXCHANGE        = 8'hE4;
  localparam [7:0] SPDM_KEY_EXCHANGE_RSP    = 8'h64;

  //--------------------------------------------------------------------------
  // DOE Mailbox Registers
  //--------------------------------------------------------------------------
  // DOE mailbox: host writes request, device reads and responds
  localparam DOE_CAP       = 22'h000;  // DOE capability register
  localparam DOE_CTRL      = 22'h008;  // DOE control register
  localparam DOE_STATUS    = 22'h010;  // DOE status register
  localparam DOE_WR_DATA   = 22'h018;  // DOE write data mailbox
  localparam DOE_RD_DATA   = 22'h020;  // DOE read data mailbox

  logic [63:0] doe_wr_fifo [16];  // Write FIFO (host -> device)
  logic [63:0] doe_rd_fifo [16];  // Read FIFO (device -> host)
  logic [3:0]  doe_wr_ptr, doe_wr_count;
  logic [3:0]  doe_rd_count;
  logic        doe_go;            // Host sets GO bit to trigger processing
  logic        doe_busy;
  logic        doe_data_ready;    // Response ready for host to read
  integer      doe_rd_fifo_idx;
  integer      doe_wr_fifo_idx;

  //--------------------------------------------------------------------------
  // Lightweight HMAC-like key derivation
  //--------------------------------------------------------------------------
  // Simplified KDF: key = HASH(device_secret || host_nonce || device_nonce)
  // In production, use HKDF-SHA256 with proper crypto IP
  //--------------------------------------------------------------------------
  logic [255:0] device_secret;    // Device-side secret (burned in or PUF-derived)
  logic [255:0] host_nonce;       // Random nonce from host (in KEY_EXCHANGE)
  logic [255:0] device_nonce;     // Random nonce from device
  logic [255:0] derived_key_full;

  // Simple LFSR-based nonce generator (replace with TRNG in production)
  logic [255:0] nonce_lfsr;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      nonce_lfsr <= {dev_serial_num, 192'hDEAD_BEEF_CAFE_BABE_1234_5678_9ABC_DEF0_FACE_B00C};
    else
      nonce_lfsr <= {nonce_lfsr[254:0], nonce_lfsr[255] ^ nonce_lfsr[253] ^ nonce_lfsr[250]};
  end

  // Simplified key derivation: XOR-fold of (secret || host_nonce || device_nonce)
  // This gives a 256-bit key. We extract CAP_TOKEN_WIDTH bits for the CEU.
  // In production, use HMAC-SHA256(device_secret, host_nonce || device_nonce)
  wire [255:0] kdf_input = device_secret ^ host_nonce ^ device_nonce;

  // Multi-round mixing (poor man's hash - replace with SHA-256 IP in production)
  function automatic [255:0] mix256(input [255:0] x);
    logic [255:0] t;
    t = x ^ {x[254:0], x[255]};                    // rotate-1 XOR
    t = t ^ {t[247:0], t[255:248]};                // rotate-8 XOR
    t = t ^ {128'b0, t[255:128]} ^ {t[127:0], 128'b0}; // fold
    return t;
  endfunction

  always_comb begin
    derived_key_full = mix256(mix256(mix256(kdf_input)));
  end

  //--------------------------------------------------------------------------
  // State machine
  //--------------------------------------------------------------------------
  logic [7:0] rx_msg_code;
  assign rx_msg_code = doe_wr_fifo[0][15:8]; // SPDM message code in byte 1

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state                  <= SPDM_IDLE;
      spdm_derived_key       <= '0;
      spdm_key_valid         <= 1'b0;
      spdm_session_key       <= '0;
      spdm_session_established <= 1'b0;
      spdm_error             <= 1'b0;
      doe_busy               <= 1'b0;
      doe_data_ready         <= 1'b0;
      doe_rd_count           <= '0;
      for (doe_rd_fifo_idx = 0; doe_rd_fifo_idx < 16; doe_rd_fifo_idx = doe_rd_fifo_idx + 1) begin
        doe_rd_fifo[doe_rd_fifo_idx] <= '0;
      end
      device_secret          <= 256'hA5A5_3C3C_6969_F0F0_DEAD_BEEF_CAFE_BABE_1111_2222_3333_4444_5555_6666_7777_8888;
      host_nonce             <= '0;
      device_nonce           <= '0;
    end else begin
      case (state)
        SPDM_IDLE: begin
          spdm_error <= 1'b0;
          if (doe_go && doe_wr_count > 0) begin
            doe_busy <= 1'b1;
            state    <= SPDM_WAIT_VERSION;
          end
        end

        SPDM_WAIT_VERSION: begin
          if (rx_msg_code == SPDM_GET_VERSION) begin
            // Respond with VERSION (SPDM 1.2)
            doe_rd_fifo[0] <= {40'b0, SPDM_VERSION, 8'h05, 8'h12}; // ver=1.2
            doe_rd_count   <= 4'd1;
            doe_data_ready <= 1'b1;
            doe_busy       <= 1'b0;
            state          <= SPDM_WAIT_CAPABILITIES;
          end else if (doe_go && doe_wr_count > 0) begin
            // Retry on new message
          end else begin
            state <= SPDM_IDLE; // Timeout fallback
          end
        end

        SPDM_WAIT_CAPABILITIES: begin
          if (doe_go && rx_msg_code == SPDM_GET_CAPABILITIES) begin
            doe_busy <= 1'b1;
            // Respond: support MEAS, CERT, CHAL, KEY_EX
            doe_rd_fifo[0] <= {32'h0000_006F, 16'b0, SPDM_CAPABILITIES, 8'h05};
            doe_rd_count   <= 4'd1;
            doe_data_ready <= 1'b1;
            doe_busy       <= 1'b0;
            state          <= SPDM_WAIT_ALGORITHMS;
          end
        end

        SPDM_WAIT_ALGORITHMS: begin
          if (doe_go && rx_msg_code == SPDM_NEGOTIATE_ALGORITHMS) begin
            doe_busy <= 1'b1;
            // Respond: SHA-256 + ECDSA-P256
            doe_rd_fifo[0] <= {32'h0000_0001, 16'b0, SPDM_ALGORITHMS, 8'h05};
            doe_rd_fifo[1] <= 64'h0000_0001_0000_0002; // BaseAsym=ECDSA, BaseHash=SHA256
            doe_rd_count   <= 4'd2;
            doe_data_ready <= 1'b1;
            doe_busy       <= 1'b0;
            state          <= SPDM_WAIT_CHALLENGE;
          end
        end

        SPDM_WAIT_CHALLENGE: begin
          if (doe_go && rx_msg_code == SPDM_CHALLENGE) begin
            doe_busy <= 1'b1;
            // Store host nonce from challenge message
            host_nonce[63:0]    <= doe_wr_fifo[1];
            host_nonce[127:64]  <= doe_wr_fifo[2];
            host_nonce[191:128] <= doe_wr_fifo[3];
            host_nonce[255:192] <= doe_wr_fifo[4];
            // Generate device nonce
            device_nonce <= nonce_lfsr;
            // Respond with CHALLENGE_AUTH (simplified)
            doe_rd_fifo[0] <= {48'b0, SPDM_CHALLENGE_AUTH, 8'h05};
            doe_rd_fifo[1] <= nonce_lfsr[63:0];
            doe_rd_fifo[2] <= nonce_lfsr[127:64];
            doe_rd_count   <= 4'd3;
            doe_data_ready <= 1'b1;
            doe_busy       <= 1'b0;
            state          <= SPDM_WAIT_KEY_EXCHANGE;
          end
        end

        SPDM_WAIT_KEY_EXCHANGE: begin
          if (doe_go && rx_msg_code == SPDM_KEY_EXCHANGE) begin
            doe_busy <= 1'b1;
            // Host sends its exchange data (nonce + opaque)
            host_nonce[63:0]    <= doe_wr_fifo[1];
            host_nonce[127:64]  <= doe_wr_fifo[2];
            host_nonce[191:128] <= doe_wr_fifo[3];
            host_nonce[255:192] <= doe_wr_fifo[4];

            // Derive session key
            spdm_session_key       <= derived_key_full;
            spdm_session_established <= 1'b1;

            // Extract CEU XOR key from derived key
            spdm_derived_key <= derived_key_full[CAP_TOKEN_WIDTH-1:0];
            spdm_key_valid   <= 1'b1;

            // Respond with KEY_EXCHANGE_RSP
            doe_rd_fifo[0] <= {48'b0, SPDM_KEY_EXCHANGE_RSP, 8'h05};
            doe_rd_fifo[1] <= device_nonce[63:0];
            doe_rd_fifo[2] <= device_nonce[127:64];
            // Include HMAC of transcript (simplified)
            doe_rd_fifo[3] <= derived_key_full[63:0] ^ device_secret[63:0];
            doe_rd_count   <= 4'd4;
            doe_data_ready <= 1'b1;
            doe_busy       <= 1'b0;
            state          <= SPDM_SESSION_ACTIVE;
          end
        end

        SPDM_SESSION_ACTIVE: begin
          // Session established, key provisioned to CEU
          // Can handle KEY_UPDATE messages here for key rotation
          if (doe_go && doe_wr_count > 0) begin
            // Handle potential re-keying or session termination
          end
        end

        SPDM_ERROR_STATE: begin
          spdm_error <= 1'b1;
          if (doe_go) state <= SPDM_IDLE; // Allow retry
        end

        default: state <= SPDM_IDLE;
      endcase
    end
  end

  //--------------------------------------------------------------------------
  // DOE Mailbox AVMM Interface
  //--------------------------------------------------------------------------
  assign doe_avmm_waitrequest = doe_busy;

  // DOE Write handling (host -> device)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      doe_wr_ptr   <= '0;
      doe_wr_count <= '0;
      doe_go       <= 1'b0;
      for (doe_wr_fifo_idx = 0; doe_wr_fifo_idx < 16; doe_wr_fifo_idx = doe_wr_fifo_idx + 1) begin
        doe_wr_fifo[doe_wr_fifo_idx] <= '0;
      end
    end else begin
      doe_go <= 1'b0; // Pulse
      if (doe_avmm_write && !doe_busy) begin
        case (doe_avmm_address)
          DOE_CTRL: begin
            if (doe_avmm_writedata[0]) begin // GO bit
              doe_go     <= 1'b1;
              doe_wr_ptr <= '0; // Reset for next message
            end
            if (doe_avmm_writedata[1]) begin // ABORT
              doe_wr_ptr   <= '0;
              doe_wr_count <= '0;
            end
          end
          DOE_WR_DATA: begin
            doe_wr_fifo[doe_wr_ptr] <= doe_avmm_writedata;
            doe_wr_ptr   <= doe_wr_ptr + 1'b1;
            doe_wr_count <= doe_wr_ptr + 1'b1;
          end
        endcase
      end
    end
  end

  // DOE Read handling (device -> host)
  logic [3:0] doe_rd_ptr_r;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      doe_avmm_readdata      <= '0;
      doe_avmm_readdatavalid <= 1'b0;
      doe_rd_ptr_r           <= '0;
    end else begin
      doe_avmm_readdatavalid <= doe_avmm_read;
      if (doe_avmm_write && !doe_busy && doe_avmm_address == DOE_CTRL && doe_avmm_writedata[0]) begin
        doe_rd_ptr_r <= '0;
      end
      if (doe_avmm_read) begin
        case (doe_avmm_address)
          DOE_CAP:     doe_avmm_readdata <= 64'h0001_0001; // DOE supported, SPDM
          DOE_STATUS:  doe_avmm_readdata <= {60'b0, doe_data_ready, doe_busy, 1'b0, 1'b1};
          DOE_RD_DATA: begin
            if (doe_data_ready && doe_rd_ptr_r < doe_rd_count) begin
              doe_avmm_readdata <= doe_rd_fifo[doe_rd_ptr_r];
              doe_rd_ptr_r      <= doe_rd_ptr_r + 1'b1;
            end else begin
              doe_avmm_readdata <= '0;
            end
          end
          default: doe_avmm_readdata <= '0;
        endcase
      end
    end
  end

endmodule
