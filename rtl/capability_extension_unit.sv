//------------------------------------------------------------------------------
// Capability Extension Unit (CEU)
//------------------------------------------------------------------------------
// The CEU is the core hardware security engine for CapCXL. It:
//   1. Strips LAM bits from the physical address
//   2. Performs XOR-based token verification (public + secret parts)
//   3. Sets C-bit (bit 57) to 1 on successful verification
//   4. Raises FAULT interrupt on token mismatch
//   5. Provides MMIO doorbell interface for compiler communication
//
// Token verification:
//   The compiler assigns a token and encodes it in the LAM bits of the VA.
//   The CEU holds the secret XOR key. On each VA->PA translation:
//     result = LAM_bits XOR secret_key
//     If result != 0 -> FAULT (token forged or invalid)
//     If result == 0 -> set C-bit to 1, pass address through
//
// The OS cannot forge tokens because it doesn't know the secret key.
//------------------------------------------------------------------------------

module capability_extension_unit
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- Address translation path (inline on memory requests) ---
  input  logic                          req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   req_addr,       // Address with LAM bits
  input  logic                          req_is_cxl,     // Request is CXL (vs local)
  input  logic [2:0]                    req_access_type, // R/W/X
  output logic                          req_ready,

  output logic                          rsp_valid,
  output logic [PHYS_ADDR_WIDTH-1:0]   rsp_addr,       // Address with C-bit set, LAM zeroed
  output logic                          rsp_fault,      // Token verification failed
  output ceu_status_t                   rsp_status,
  input  logic                          rsp_ready,

  // --- Shadow register interface ---
  output shadow_reg_entry_t             shadow_regs [SHADOW_REG_COUNT],

  // --- MMIO Doorbell interface (Avalon-MM slave) ---
  input  logic [15:0]                   avmm_address,
  input  logic                          avmm_read,
  input  logic                          avmm_write,
  input  logic [63:0]                   avmm_writedata,
  input  logic [7:0]                    avmm_byteenable,
  output logic [63:0]                   avmm_readdata,
  output logic                          avmm_readdatavalid,
  output logic                          avmm_waitrequest,

  // --- SPDM-derived key input (from capcxl_spdm_engine) ---
  input  logic [XOR_KEY_WIDTH-1:0]      spdm_derived_key,
  input  logic                          spdm_key_valid,

  // --- Interrupt output ---
  output logic                          fault_irq
);

  //--------------------------------------------------------------------------
  // Secret XOR key register (set by SPDM or trusted entity, not accessible to OS)
  //--------------------------------------------------------------------------
  logic [XOR_KEY_WIDTH-1:0] xor_secret_key;
  logic                     key_valid;
  logic                     spdm_key_loaded;

  //--------------------------------------------------------------------------
  // Token generation LFSR (simple PRNG for token generation)
  //--------------------------------------------------------------------------
  logic [CAP_TOKEN_WIDTH-1:0] lfsr_reg;
  logic [CAP_TOKEN_WIDTH-1:0] lfsr_next;

  // 6-bit LFSR with taps at positions 6,5 (x^6 + x^5 + 1)
  assign lfsr_next = {lfsr_reg[CAP_TOKEN_WIDTH-2:0], lfsr_reg[CAP_TOKEN_WIDTH-1] ^ lfsr_reg[CAP_TOKEN_WIDTH-2]};

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      lfsr_reg <= {{(CAP_TOKEN_WIDTH-4){1'b0}}, 4'hA}; // Non-zero seed
    else if (req_valid && req_ready)
      lfsr_reg <= lfsr_next; // Advance on each request (adds entropy)
  end

  //--------------------------------------------------------------------------
  // Shadow Register File
  //--------------------------------------------------------------------------
  shadow_reg_entry_t shadow_reg_file [SHADOW_REG_COUNT];
  assign shadow_regs = shadow_reg_file;

  //--------------------------------------------------------------------------
  // Inline token verification pipeline
  //--------------------------------------------------------------------------
  // Stage 1: Extract LAM bits and compute XOR
  logic                          s1_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   s1_addr;
  logic [LAM_TOKEN_WIDTH-1:0]   s1_lam_bits;
  logic [XOR_KEY_WIDTH-1:0]     s1_xor_result;
  logic                          s1_is_cxl;
  logic [2:0]                    s1_access_type;
  logic                          s1_has_lam;    // Address has LAM bits set

  // Extract the LAM token from the address
  wire [LAM_TOKEN_WIDTH-1:0] addr_lam_bits = req_addr[LAM_BIT_HI:LAM_BIT_LO];
  wire                       addr_has_lam  = |addr_lam_bits;

  // XOR the LAM bits with the secret key
  // The compiler sets LAM = token XOR secret_key (public operation)
  // CEU checks: LAM XOR secret_key should equal the expected token
  // For the simple zero-check: compiler sets LAM = secret_key
  // Then: LAM XOR secret_key = 0 -> valid
  wire [XOR_KEY_WIDTH-1:0] xor_check = addr_lam_bits[XOR_KEY_WIDTH-1:0] ^ xor_secret_key;

  assign req_ready = !s1_valid || rsp_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_valid       <= 1'b0;
      s1_addr        <= '0;
      s1_lam_bits    <= '0;
      s1_xor_result  <= '0;
      s1_is_cxl      <= 1'b0;
      s1_access_type <= '0;
      s1_has_lam     <= 1'b0;
    end else if (req_ready) begin
      s1_valid       <= req_valid;
      s1_addr        <= req_addr;
      s1_lam_bits    <= addr_lam_bits;
      s1_xor_result  <= xor_check;
      s1_is_cxl      <= req_is_cxl;
      s1_access_type <= req_access_type;
      s1_has_lam     <= addr_has_lam;
    end
  end

  //--------------------------------------------------------------------------
  // Stage 2: Verify XOR result, bounds check, set C-bit
  //--------------------------------------------------------------------------
  logic                          token_valid;
  logic                          bounds_pass;
  logic [PHYS_ADDR_WIDTH-1:0]   clean_addr;

  // Token is valid if XOR result is zero
  assign token_valid = (s1_xor_result == '0) && key_valid;

  // Strip LAM bits and construct clean address
  // Zero out LAM field, set C-bit (bit 57) to 1 if token valid
  always_comb begin
    clean_addr = s1_addr;
    clean_addr[LAM_BIT_HI:LAM_BIT_LO] = '0;  // Zero out LAM bits
    if (s1_has_lam && token_valid)
      clean_addr[CBIT_POS] = 1'b1;  // Set C-bit (similar to AMD SEV C-bit)
  end

  // Bounds check against shadow registers
  // Find matching shadow register and verify bounds
  logic shadow_match;
  logic shadow_bounds_ok;
  logic shadow_perms_ok;

  always_comb begin
    shadow_match    = 1'b0;
    shadow_bounds_ok = 1'b0;
    shadow_perms_ok  = 1'b0;

    for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
      if (shadow_reg_file[i].valid &&
          clean_addr >= shadow_reg_file[i].base &&
          clean_addr <  shadow_reg_file[i].bound) begin
        shadow_match    = 1'b1;
        shadow_bounds_ok = 1'b1;
        // Check permissions: access_type is one-hot {X, W, R}
        shadow_perms_ok  = |(s1_access_type & shadow_reg_file[i].perms);
      end
    end
  end

  // Output logic
  assign rsp_valid  = s1_valid;

  always_comb begin
    rsp_addr   = clean_addr;
    rsp_fault  = 1'b0;
    rsp_status = CEU_STS_OK;

    if (s1_valid && s1_has_lam) begin
      if (!token_valid) begin
        rsp_fault  = 1'b1;
        rsp_status = CEU_STS_FAULT;
      end else if (shadow_match && !shadow_bounds_ok) begin
        rsp_fault  = 1'b1;
        rsp_status = CEU_STS_BOUNDS;
      end else if (shadow_match && !shadow_perms_ok) begin
        rsp_fault  = 1'b1;
        rsp_status = CEU_STS_PERM;
      end
    end
    // Addresses without LAM bits pass through unmodified (non-capability access)
  end

  // Fault interrupt: pulse on any fault
  assign fault_irq = rsp_valid && rsp_fault && rsp_ready;

  //--------------------------------------------------------------------------
  // MMIO Doorbell Interface
  //--------------------------------------------------------------------------
  // Allows compiler/runtime to communicate with CEU via MMIO registers.
  // Commands: generate token, revoke token, set secret key, write shadow regs
  //--------------------------------------------------------------------------
  logic [63:0]              mmio_cmd_reg;
  logic [63:0]              mmio_status_reg;
  logic [63:0]              mmio_token_in;
  logic [63:0]              mmio_token_out;
  logic [63:0]              mmio_addr_in;
  logic [63:0]              mmio_addr_out;

  assign avmm_waitrequest = 1'b0; // Single-cycle access

  // MMIO Read
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      avmm_readdata      <= '0;
      avmm_readdatavalid <= 1'b0;
    end else begin
      avmm_readdatavalid <= avmm_read;
      if (avmm_read) begin
        case (avmm_address)
          MMIO_CEU_CMD[15:0]:       avmm_readdata <= mmio_cmd_reg;
          MMIO_CEU_STATUS[15:0]:    avmm_readdata <= mmio_status_reg;
          MMIO_CEU_TOKEN_IN[15:0]:  avmm_readdata <= mmio_token_in;
          MMIO_CEU_TOKEN_OUT[15:0]: avmm_readdata <= mmio_token_out;
          MMIO_CEU_ADDR_IN[15:0]:   avmm_readdata <= mmio_addr_in;
          MMIO_CEU_ADDR_OUT[15:0]:  avmm_readdata <= mmio_addr_out;
          default: begin
            // Shadow register reads
            if (avmm_address >= MMIO_SHADOW_BASE[15:0] &&
                avmm_address < (MMIO_SHADOW_BASE[15:0] + SHADOW_REG_COUNT * 32)) begin
              automatic int idx = (avmm_address - MMIO_SHADOW_BASE[15:0]) / 32;
              automatic int field = ((avmm_address - MMIO_SHADOW_BASE[15:0]) % 32) / 8;
              case (field)
                0: avmm_readdata <= shadow_reg_file[idx].base;
                1: avmm_readdata <= shadow_reg_file[idx].bound;
                2: avmm_readdata <= {48'b0, shadow_reg_file[idx].valid,
                                     shadow_reg_file[idx].cbit,
                                     shadow_reg_file[idx].perms,
                                     4'b0, shadow_reg_file[idx].token};
                default: avmm_readdata <= '0;
              endcase
            end else begin
              avmm_readdata <= '0;
            end
          end
        endcase
      end
    end
  end

  // MMIO Write / Command execution
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mmio_cmd_reg    <= '0;
      mmio_status_reg <= '0;
      mmio_token_in   <= '0;
      mmio_token_out  <= '0;
      mmio_addr_in    <= '0;
      mmio_addr_out   <= '0;
      xor_secret_key  <= '0;
      key_valid       <= 1'b0;
      spdm_key_loaded <= 1'b0;
      for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
        shadow_reg_file[i] <= '0;
      end
    end else if (spdm_key_valid && !spdm_key_loaded) begin
      // SPDM key provisioning: auto-load when KEY_EXCHANGE completes
      xor_secret_key  <= spdm_derived_key;
      key_valid       <= 1'b1;
      spdm_key_loaded <= 1'b1;
    end else if (avmm_write) begin
      case (avmm_address)
        MMIO_CEU_CMD[15:0]: begin
          mmio_cmd_reg <= avmm_writedata;
          // Execute command immediately
          case (ceu_cmd_t'(avmm_writedata[3:0]))
            CEU_CMD_GEN_TOKEN: begin
              // Generate a new token using LFSR, XOR with secret to produce LAM value
              mmio_token_out  <= {57'b0, lfsr_next};
              // The compiler should set LAM = token XOR secret_key
              mmio_addr_out   <= {57'b0, lfsr_next ^ xor_secret_key};
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            CEU_CMD_SET_KEY: begin
              // Only allow manual key set if SPDM hasn't provisioned a key
              if (!spdm_key_loaded) begin
                xor_secret_key  <= mmio_token_in[XOR_KEY_WIDTH-1:0];
                key_valid       <= 1'b1;
              end
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            CEU_CMD_VERIFY: begin
              // Manual verification of a token
              if ((mmio_token_in[XOR_KEY_WIDTH-1:0] ^ xor_secret_key) == '0) begin
                mmio_status_reg <= {60'b0, CEU_STS_OK};
              end else begin
                mmio_status_reg <= {60'b0, CEU_STS_FAULT};
              end
            end
            CEU_CMD_SET_SHADOW: begin
              // Write shadow register: addr_in[7:4] = index
              automatic int idx = mmio_addr_in[7:4];
              if (idx < SHADOW_REG_COUNT) begin
                shadow_reg_file[idx].base  <= mmio_addr_in;
                shadow_reg_file[idx].bound <= mmio_addr_out;
                shadow_reg_file[idx].token <= mmio_token_in[CAP_TOKEN_WIDTH-1:0];
                shadow_reg_file[idx].perms <= mmio_token_in[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
                shadow_reg_file[idx].cbit  <= 1'b1;
                shadow_reg_file[idx].valid <= 1'b1;
                mmio_status_reg <= {60'b0, CEU_STS_OK};
              end
            end
            CEU_CMD_REVOKE: begin
              automatic int idx = mmio_addr_in[7:4];
              if (idx < SHADOW_REG_COUNT) begin
                shadow_reg_file[idx].valid <= 1'b0;
                mmio_status_reg <= {60'b0, CEU_STS_OK};
              end
            end
            default: begin
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
          endcase
        end
        MMIO_CEU_TOKEN_IN[15:0]:  mmio_token_in  <= avmm_writedata;
        MMIO_CEU_ADDR_IN[15:0]:   mmio_addr_in   <= avmm_writedata;
        MMIO_CEU_ADDR_OUT[15:0]:  mmio_addr_out  <= avmm_writedata;
        default: begin
          // Direct shadow register writes via MMIO
          if (avmm_address >= MMIO_SHADOW_BASE[15:0] &&
              avmm_address < (MMIO_SHADOW_BASE[15:0] + SHADOW_REG_COUNT * 32)) begin
            automatic int idx = (avmm_address - MMIO_SHADOW_BASE[15:0]) / 32;
            automatic int field = ((avmm_address - MMIO_SHADOW_BASE[15:0]) % 32) / 8;
            case (field)
              0: shadow_reg_file[idx].base  <= avmm_writedata;
              1: shadow_reg_file[idx].bound <= avmm_writedata;
              2: begin
                shadow_reg_file[idx].token <= avmm_writedata[CAP_TOKEN_WIDTH-1:0];
                shadow_reg_file[idx].perms <= avmm_writedata[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
                shadow_reg_file[idx].cbit  <= avmm_writedata[12];
                shadow_reg_file[idx].valid <= avmm_writedata[13];
              end
            endcase
          end
        end
      endcase
    end
  end

endmodule
