// SHA-256 compression, FIPS 180-4 section 6.2. One round per clock.
// start is accepted only when !busy. init selects the standard IV; otherwise
// the previous digest is the chaining value. Blocks and digests are big endian.
// Padding belongs to the caller. done pulses after the updated digest is valid.
module capcxl_sha256_block (
  input  logic clk, rst_n, start, init,
  input  logic [511:0] block_data,
  output logic busy, done,
  output logic [255:0] digest
);
  localparam logic [31:0] IV [0:7] = '{
    32'h6a09e667,32'hbb67ae85,32'h3c6ef372,32'ha54ff53a,
    32'h510e527f,32'h9b05688c,32'h1f83d9ab,32'h5be0cd19};
  localparam logic [31:0] K [0:63] = '{
    32'h428a2f98,32'h71374491,32'hb5c0fbcf,32'he9b5dba5,
    32'h3956c25b,32'h59f111f1,32'h923f82a4,32'hab1c5ed5,
    32'hd807aa98,32'h12835b01,32'h243185be,32'h550c7dc3,
    32'h72be5d74,32'h80deb1fe,32'h9bdc06a7,32'hc19bf174,
    32'he49b69c1,32'hefbe4786,32'h0fc19dc6,32'h240ca1cc,
    32'h2de92c6f,32'h4a7484aa,32'h5cb0a9dc,32'h76f988da,
    32'h983e5152,32'ha831c66d,32'hb00327c8,32'hbf597fc7,
    32'hc6e00bf3,32'hd5a79147,32'h06ca6351,32'h14292967,
    32'h27b70a85,32'h2e1b2138,32'h4d2c6dfc,32'h53380d13,
    32'h650a7354,32'h766a0abb,32'h81c2c92e,32'h92722c85,
    32'ha2bfe8a1,32'ha81a664b,32'hc24b8b70,32'hc76c51a3,
    32'hd192e819,32'hd6990624,32'hf40e3585,32'h106aa070,
    32'h19a4c116,32'h1e376c08,32'h2748774c,32'h34b0bcb5,
    32'h391c0cb3,32'h4ed8aa4a,32'h5b9cca4f,32'h682e6ff3,
    32'h748f82ee,32'h78a5636f,32'h84c87814,32'h8cc70208,
    32'h90befffa,32'ha4506ceb,32'hbef9a3f7,32'hc67178f2};
  logic [31:0] w [0:15];
  logic [31:0] hash_q [0:7];
  logic [31:0] a,b,c,d,e,f,g,h;
  logic [31:0] t1,t2,next_w;
  logic [5:0] round_q;
  logic finish_q;

  function automatic logic [31:0] ror(input logic [31:0] x, input integer n);
    return (x >> n) | (x << (32-n));
  endfunction
  always_comb begin
    t1 = h + (ror(e,6)^ror(e,11)^ror(e,25)) + ((e&f)^((~e)&g)) + K[round_q] + w[0];
    t2 = (ror(a,2)^ror(a,13)^ror(a,22)) + ((a&b)^(a&c)^(b&c));
    next_w = (ror(w[14],17)^ror(w[14],19)^(w[14]>>10)) + w[9]
           + (ror(w[1],7)^ror(w[1],18)^(w[1]>>3)) + w[0];
    for (int i=0;i<8;i++) digest[255-i*32 -: 32] = hash_q[i];
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      busy<=0; done<=0; finish_q<=0; round_q<=0;
      a<=0; b<=0; c<=0; d<=0; e<=0; f<=0; g<=0; h<=0;
      for (int i=0;i<16;i++) w[i]<=0;
      for (int i=0;i<8;i++) hash_q[i]<=0;
    end else begin
      done<=0;
      if (!busy && start) begin
        busy<=1; finish_q<=0; round_q<=0;
        for (int i=0;i<16;i++) w[i]<=block_data[511-i*32 -: 32];
        if (init) begin
          for (int i=0;i<8;i++) hash_q[i]<=IV[i];
          a<=IV[0]; b<=IV[1]; c<=IV[2]; d<=IV[3];
          e<=IV[4]; f<=IV[5]; g<=IV[6]; h<=IV[7];
        end else begin
          a<=hash_q[0]; b<=hash_q[1]; c<=hash_q[2]; d<=hash_q[3];
          e<=hash_q[4]; f<=hash_q[5]; g<=hash_q[6]; h<=hash_q[7];
        end
      end else if (busy && finish_q) begin
        hash_q[0]<=hash_q[0]+a; hash_q[1]<=hash_q[1]+b;
        hash_q[2]<=hash_q[2]+c; hash_q[3]<=hash_q[3]+d;
        hash_q[4]<=hash_q[4]+e; hash_q[5]<=hash_q[5]+f;
        hash_q[6]<=hash_q[6]+g; hash_q[7]<=hash_q[7]+h;
        busy<=0; done<=1; finish_q<=0;
      end else if (busy) begin
        h<=g; g<=f; f<=e; e<=d+t1; d<=c; c<=b; b<=a; a<=t1+t2;
        for (int i=0;i<15;i++) w[i]<=w[i+1];
        w[15]<=next_w;
        if (round_q==63) finish_q<=1;
        else round_q<=round_q+1'b1;
      end
    end
  end
endmodule
