// HMAC-SHA256 (RFC 2104), with keys of at most 32 bytes and messages of
// 0..64 bytes. Short keys are right padded with zeroes by the caller. Byte 0
// occupies the most significant byte of each port. Inputs are captured on
// start && !busy; changes while busy cannot change the operation.
// An invalid length is rejected with error and no done/digest publication.
module capcxl_hmac_sha256 (
  input  logic clk, rst_n, start,
  input  logic [255:0] key,
  input  logic [511:0] message,
  input  logic [6:0] message_bytes,
  output logic busy, done, error,
  output logic [255:0] digest
);
  typedef enum logic [2:0] {IDLE, INNER_KEY, INNER_MESSAGE, INNER_PAD,
                            OUTER_KEY, OUTER_DIGEST} state_t;
  state_t state;
  logic [255:0] key_q, inner_q;
  logic [511:0] message_q;
  logic [6:0] length_q;
  logic launch_q, sha_done, sha_busy, sha_init;
  logic [511:0] sha_block;
  logic [255:0] sha_digest;
  logic [63:0] inner_bits;
  assign busy = state != IDLE;
  assign inner_bits = (64'd64 + {57'b0,length_q}) << 3;
  always_comb begin
    sha_block='0;
    sha_init=0;
    case (state)
      INNER_KEY: begin
        sha_init=1;
        sha_block={key_q,256'b0}^{64{8'h36}};
      end
      INNER_MESSAGE: begin
        for (int i=0;i<64;i++) begin
          if (i<int'(length_q)) sha_block[511-i*8 -: 8]=message_q[511-i*8 -: 8];
          else if (i==int'(length_q)) sha_block[511-i*8 -: 8]=8'h80;
        end
        if (length_q<56) sha_block[63:0]=inner_bits;
      end
      INNER_PAD: begin
        if (length_q==64) sha_block[511:504]=8'h80;
        sha_block[63:0]=inner_bits;
      end
      OUTER_KEY: begin
        sha_init=1;
        sha_block={key_q,256'b0}^{64{8'h5c}};
      end
      OUTER_DIGEST: sha_block={inner_q,8'h80,184'b0,64'd768};
      default: ;
    endcase
  end
  capcxl_sha256_block u_sha (
    .clk, .rst_n, .start(launch_q), .init(sha_init), .block_data(sha_block),
    .busy(sha_busy), .done(sha_done), .digest(sha_digest)
  );
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state<=IDLE; launch_q<=0; done<=0; error<=0; digest<=0;
      key_q<=0; message_q<=0; inner_q<=0; length_q<=0;
    end else begin
      launch_q<=0; done<=0; error<=0;
      if (state==IDLE && start) begin
        if (message_bytes>64) error<=1;
        else begin
          key_q<=key; message_q<=message; length_q<=message_bytes;
          state<=INNER_KEY; launch_q<=1;
        end
      end else if (sha_done) begin
        case (state)
          INNER_KEY: begin state<=INNER_MESSAGE; launch_q<=1; end
          INNER_MESSAGE: begin
            if (length_q>=56) state<=INNER_PAD;
            else begin state<=OUTER_KEY; inner_q<=sha_digest; end
            launch_q<=1;
          end
          INNER_PAD: begin state<=OUTER_KEY; inner_q<=sha_digest; launch_q<=1; end
          OUTER_KEY: begin state<=OUTER_DIGEST; launch_q<=1; end
          OUTER_DIGEST: begin
            digest<=sha_digest; done<=1; state<=IDLE;
            key_q<=0; message_q<=0; inner_q<=0;
          end
          default: state<=IDLE;
        endcase
      end
    end
  end
endmodule
