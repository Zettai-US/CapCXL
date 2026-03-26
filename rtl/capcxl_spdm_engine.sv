//=====================================================================
// SPDM Engine
//=====================================================================
// DMTF SPDM (Secure Protocol and Data Model) responder
// Establishes secure session key between CPU and CEU via DOE mailbox
// Implements KEY_EXCHANGE for deriving and provisioning capability tokens

`timescale 1ns/1ps
`include "capcxl_pkg.sv"

module capcxl_spdm_engine #(
  parameter TOKEN_WIDTH = 6
) (
  input  logic                              clk,
  input  logic                              rst_n,

  // SPDM over DOE (Data Object Exchange) Mailbox Interface
  // Typically runs on CXL AVMM CSR interface
  input  logic [31:0]                       doe_data_in,
  input  logic                              doe_data_valid,
  output logic [31:0]                       doe_data_out,
  output logic                              doe_data_valid_out,

  // Derived Key Output (to CEU)
  output logic [TOKEN_WIDTH-1:0]            derived_key,
  output logic                              key_valid,

  // Session State (for monitoring)
  output capcxl_pkg::spdm_state_t           spdm_state
);

  import capcxl_pkg::*;

  //-------------------------------------------------------------------
  // SPDM State Machine
  //-------------------------------------------------------------------

  spdm_state_t state, next_state;
  logic [31:0] request_buffer [256];  // Packet buffer for request
  logic [7:0] request_len;
  logic [31:0] response_buffer [256];
  logic [7:0] response_len;

  //-------------------------------------------------------------------
  // Simplified SPDM Response Generator
  // (Full implementation would require full SPDM protocol stack)
  //-------------------------------------------------------------------

  logic [TOKEN_WIDTH-1:0] nonce_requester;
  logic [TOKEN_WIDTH-1:0] nonce_responder;
  logic [TOKEN_WIDTH-1:0] session_key;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= SPDM_STATE_IDLE;
      key_valid <= 1'b0;
      derived_key <= 0;
      spdm_state <= SPDM_STATE_IDLE;
      request_len <= 0;
      response_len <= 0;
    end else begin
      state <= next_state;
      spdm_state <= next_state;

      if (doe_data_valid) begin
        // Buffer incoming SPDM message
        request_buffer[request_len] <= doe_data_in;
        request_len <= request_len + 1;
      end

      case (next_state)
        SPDM_STATE_HELLO: begin
          // Extract requester nonce from HELLO message (simplified)
          nonce_requester <= doe_data_in[TOKEN_WIDTH-1:0];
        end

        SPDM_STATE_KEY_EXCHANGE: begin
          // On KEY_EXCHANGE, derive session key from nonces and secrets
          // Simplified: XOR of nonces (real implementation uses HMAC-SHA256)
          session_key <= (nonce_requester ^ nonce_responder);
        end

        SPDM_STATE_FINISH: begin
          // KEY_EXCHANGE complete, provision key to CEU
          derived_key <= session_key;
          key_valid <= 1'b1;
        end

        SPDM_STATE_ACTIVE: begin
          // Session is active, key remains valid
          key_valid <= 1'b1;
        end

        SPDM_STATE_ERROR: begin
          // Protocol error, invalidate key
          key_valid <= 1'b0;
        end

        default: begin
          key_valid <= 1'b0;
        end
      endcase
    end
  end

  //-------------------------------------------------------------------
  // State Transition Logic
  //-------------------------------------------------------------------

  always_comb begin
    next_state = state;

    case (state)
      SPDM_STATE_IDLE: begin
        if (doe_data_valid) begin
          // Detect SPDM GET_VERSION message (message type 0x00)
          next_state = SPDM_STATE_HELLO;
        end
      end

      SPDM_STATE_HELLO: begin
        // After HELLO response sent, expect GET_CAPABILITIES
        if (doe_data_valid) begin
          next_state = SPDM_STATE_GET_CAPS;
        end
      end

      SPDM_STATE_GET_CAPS: begin
        // After CAPABILITIES, expect NEGOTIATE_ALGORITHMS
        if (doe_data_valid) begin
          next_state = SPDM_STATE_NEG_ALGO;
        end
      end

      SPDM_STATE_NEG_ALGO: begin
        // After ALGORITHMS sent, expect GET_DIGEST
        if (doe_data_valid) begin
          next_state = SPDM_STATE_GET_DIGEST;
        end
      end

      SPDM_STATE_GET_DIGEST: begin
        // After DIGESTS sent, expect GET_CERTIFICATE
        if (doe_data_valid) begin
          next_state = SPDM_STATE_GET_CERT;
        end
      end

      SPDM_STATE_GET_CERT: begin
        // After CERTIFICATE sent, expect CHALLENGE
        if (doe_data_valid) begin
          next_state = SPDM_STATE_CHALLENGE;
        end
      end

      SPDM_STATE_CHALLENGE: begin
        // After CHALLENGE_AUTH sent, expect KEY_EXCHANGE
        if (doe_data_valid) begin
          next_state = SPDM_STATE_KEY_EXCHANGE;
        end
      end

      SPDM_STATE_KEY_EXCHANGE: begin
        // After KEY_EXCHANGE_RSP sent, expect FINISH
        if (doe_data_valid) begin
          next_state = SPDM_STATE_FINISH;
        end
      end

      SPDM_STATE_FINISH: begin
        // After FINISH_RSP sent, session is active
        next_state = SPDM_STATE_ACTIVE;
      end

      SPDM_STATE_ACTIVE: begin
        // Session is stable, remain active
        // Error handling: transition to ERROR on integrity failure
        if (doe_data_valid && request_buffer[0][7:0] == 8'hFF) begin
          // Error indication
          next_state = SPDM_STATE_ERROR;
        end
      end

      SPDM_STATE_ERROR: begin
        // Wait for reset or restart
        if (!rst_n) begin
          next_state = SPDM_STATE_IDLE;
        end
      end
    endcase
  end

  //-------------------------------------------------------------------
  // DOE Response Generation (simplified)
  //-------------------------------------------------------------------

  always_comb begin
    doe_data_valid_out = 1'b0;
    doe_data_out = 32'h0;

    // Generate minimal SPDM responses
    // Real implementation would construct proper SPDM messages with signatures
    case (state)
      SPDM_STATE_HELLO: begin
        doe_data_valid_out = 1'b1;
        // SPDM VERSION response (simplified)
        doe_data_out = 32'h0102_0304;  // Version: 1.2, responder nonce bytes
      end

      SPDM_STATE_NEG_ALGO: begin
        doe_data_valid_out = 1'b1;
        // SPDM ALGORITHMS response (simplified)
        doe_data_out = 32'h0001_0001;  // Algorithms: SHA256, ECDSA
      end

      SPDM_STATE_CHALLENGE: begin
        doe_data_valid_out = 1'b1;
        // SPDM CHALLENGE_AUTH response
        doe_data_out = {1'b1, nonce_responder};  // Signature bit + responder nonce
      end

      SPDM_STATE_KEY_EXCHANGE: begin
        doe_data_valid_out = 1'b1;
        // SPDM KEY_EXCHANGE_RSP: return handshake key
        doe_data_out = {session_key, 26'b0};
      end

      SPDM_STATE_FINISH: begin
        doe_data_valid_out = 1'b1;
        // SPDM FINISH_RSP: acknowledge
        doe_data_out = 32'hFFFF_FFFF;  // Success marker
      end

      default: begin
        doe_data_valid_out = 1'b0;
      end
    endcase
  end

endmodule

