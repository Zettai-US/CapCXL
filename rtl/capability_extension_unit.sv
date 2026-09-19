//------------------------------------------------------------------------------
// Capability Extension Unit (CEU) - Enhanced
//------------------------------------------------------------------------------

`timescale 1ns/1ps

// The CEU is the core hardware security engine for CapCXL. It:
//   1. Walks device-visible DPA page metadata (normal Type-3 mode)
//   2. Optionally supports the legacy synthetic LAM-token test mode
//   2. Performs XOR-based token verification (public + secret parts)
//   3. Checks revocation bitmap for O(1) temporal safety
//   4. Sets C-bit (bit 57) to 1 on successful verification
//   5. Raises FAULT interrupt on token mismatch or revoked token
//   6. Provides MMIO doorbell interface for compiler communication
//   7. Captures fault address/reason for debugging
//
// Physical-tag verification:
//   CPU virtual-address tags are consumed by address translation and are not
//   carried on CXL.mem.  In physical_tag_mode the request DPA is therefore
//   looked up directly in the metadata table.  A hit enforces object bounds
//   and permissions; a miss follows tag_miss_pass.  The DPA is never modified.
//
// Legacy token verification:
//   The compiler assigns a token and encodes it in the LAM bits of the VA.
//   The CEU holds the secret XOR key. On each VA->PA translation:
//     token = LAM_bits XOR secret_key
//     If token == 0 -> FAULT (null token)
//     If revoke_bitmap[token] == 1 -> FAULT (revoked)
//     If no shadow register carries this token -> FAULT
//     If the token's shadow register bounds fail -> FAULT
//     Otherwise -> set C-bit to 1, pass address through
//
// Revocation bitmap:
//   64-entry bitmap (one per possible 6-bit token value).
//   CEU_CMD_REVOKE sets the bit; CEU_CMD_GEN_TOKEN clears it.
//   Checked inline during verification for O(1) temporal safety.
//
// Fault capture:
//   Last fault address and reason are captured in MMIO-readable registers.
//   Fault counter increments on each violation.
//------------------------------------------------------------------------------

module capability_extension_unit
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- Address translation path (inline on memory requests) ---
  input  logic                          req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   req_addr,       // Device-visible DPA
  input  logic [PHYS_ADDR_WIDTH-1:0]   req_end_addr,   // Inclusive burst end DPA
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
  // Revocation bitmap: 1 bit per token value
  //--------------------------------------------------------------------------
  logic [REVOKE_BITMAP_DEPTH-1:0] revoke_bitmap;

  //--------------------------------------------------------------------------
  // Fault capture registers
  //--------------------------------------------------------------------------
  logic [PHYS_ADDR_WIDTH-1:0] fault_capture_addr;
  logic [3:0]                 fault_capture_reason; // ceu_status_t encoding
  logic [31:0]                fault_count;

  //--------------------------------------------------------------------------
  // Token generation LFSR (simple PRNG for token generation)
  //--------------------------------------------------------------------------
  logic [CAP_TOKEN_WIDTH-1:0] lfsr_reg;
  logic [CAP_TOKEN_WIDTH-1:0] lfsr_next;
  logic                       gen_token_cmd;

  // 6-bit LFSR with taps at positions 6,5 (x^6 + x^5 + 1)
  assign lfsr_next = {lfsr_reg[CAP_TOKEN_WIDTH-2:0], lfsr_reg[CAP_TOKEN_WIDTH-1] ^ lfsr_reg[CAP_TOKEN_WIDTH-2]};
  assign gen_token_cmd = avmm_write &&
                         avmm_address == MMIO_CEU_CMD[15:0] &&
                         avmm_writedata[3:0] == CEU_CMD_GEN_TOKEN;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      lfsr_reg <= {{(CAP_TOKEN_WIDTH-4){1'b0}}, 4'hA}; // Non-zero seed
    else if ((req_valid && req_ready) || gen_token_cmd)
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
  function automatic logic [PHYS_ADDR_WIDTH-1:0] strip_lam_bits(
    input logic [PHYS_ADDR_WIDTH-1:0] addr
  );
    strip_lam_bits = addr;
    strip_lam_bits[LAM_BIT_HI:LAM_BIT_LO] = '0;
  endfunction

  // Stage 1: Extract LAM bits, compute XOR, check revocation
  logic                          s1_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   s1_addr;
  logic [PHYS_ADDR_WIDTH-1:0]   s1_real_addr;
  logic [PHYS_ADDR_WIDTH-1:0]   s1_real_end_addr;
  logic [LAM_TOKEN_WIDTH-1:0]   s1_lam_bits;
  logic [XOR_KEY_WIDTH-1:0]     s1_xor_result;
  logic [CAP_TOKEN_WIDTH-1:0]   s1_token;      // Decoded token
  logic                          s1_is_cxl;
  logic [2:0]                    s1_access_type;
  logic                          s1_has_lam;
  logic                          s1_revoked;    // Token is in revocation bitmap

  // Extract the LAM token from the address
  wire [LAM_TOKEN_WIDTH-1:0] addr_lam_bits = req_addr[LAM_BIT_HI:LAM_BIT_LO];
  wire                       addr_has_lam  = |addr_lam_bits;

  // XOR the LAM bits with the secret key to extract the token
  wire [XOR_KEY_WIDTH-1:0] xor_result = addr_lam_bits[XOR_KEY_WIDTH-1:0] ^ xor_secret_key;

  // Check revocation bitmap for the decoded token
  wire token_revoked = revoke_bitmap[xor_result];

  logic s2_valid;
  logic [PHYS_ADDR_WIDTH-1:0] s2_rsp_addr;
  logic [PHYS_ADDR_WIDTH-1:0] s2_req_addr;
  logic s2_fault;
  ceu_status_t s2_status;

  wire s2_ready = !s2_valid || rsp_ready;
  assign req_ready = !s1_valid || s2_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_valid       <= 1'b0;
      s1_addr        <= '0;
      s1_real_addr   <= '0;
      s1_real_end_addr <= '0;
      s1_lam_bits    <= '0;
      s1_xor_result  <= '0;
      s1_token       <= '0;
      s1_is_cxl      <= 1'b0;
      s1_access_type <= '0;
      s1_has_lam     <= 1'b0;
      s1_revoked     <= 1'b0;
    end else if (req_ready) begin
      s1_valid       <= req_valid;
      s1_addr        <= req_addr;
      s1_real_addr   <= strip_lam_bits(req_addr);
      s1_real_end_addr <= strip_lam_bits(req_end_addr);
      s1_lam_bits    <= addr_lam_bits;
      s1_xor_result  <= xor_result;
      s1_token       <= xor_result; // The decoded token
      s1_is_cxl      <= req_is_cxl;
      s1_access_type <= req_access_type;
      s1_has_lam     <= addr_has_lam;
      s1_revoked     <= addr_has_lam && token_revoked;
    end
  end

  //--------------------------------------------------------------------------
  // Stage 2: Verify token, bounds check, set C-bit
  //--------------------------------------------------------------------------
  logic                          token_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   checked_addr;

  // Token is valid if:
  //   - Key is loaded
  //   - Decoded token is non-zero (zero token = unauthenticated)
  //   - Token is not in revocation bitmap
  assign token_valid = key_valid && (|s1_token) && !s1_revoked;

  // Bounds check against token-matched shadow registers. The comparison uses
  // the real address with LAM bits stripped and C-bit clear; C-bit is only set
  // on the outgoing address after token+bounds+permission checks pass.
  logic shadow_token_match;
  logic shadow_bounds_ok;
  logic shadow_perms_ok;

  // Token-indexed shadow lookup: the entry address IS the token, so
  // every live token owns a dedicated slot (no CAM, no collisions).
  shadow_reg_entry_t shadow_entry;

  always_comb begin
    shadow_entry       = shadow_reg_file[s1_token];
    shadow_token_match = shadow_entry.valid && shadow_entry.cbit;
    shadow_bounds_ok   = shadow_token_match &&
                         (s1_real_addr >= shadow_entry.base) &&
                         (s1_real_end_addr >= s1_real_addr) &&
                         (s1_real_end_addr < shadow_entry.bound);
    shadow_perms_ok    = shadow_bounds_ok &&
                         |(s1_access_type & shadow_entry.perms);
  end

  //--------------------------------------------------------------------------
  // Metadata tag table (CHERI metadata reservation)
  // Three parallel synchronous-read words per entry.  Valid bits live in a
  // separately resettable bitmap so Quartus can infer M20K RAMs instead of
  // expanding a whole-table reset into registers.
  //   ctrl word: [3:1] perms, [9:4] token, [63:12] page_base
  //--------------------------------------------------------------------------
  (* ramstyle = "M20K" *) logic [63:0] meta_obj_base  [META_TABLE_DEPTH];
  (* ramstyle = "M20K" *) logic [63:0] meta_obj_bound [META_TABLE_DEPTH];
  (* ramstyle = "M20K" *) logic [63:0] meta_ctrl      [META_TABLE_DEPTH];
  logic [META_TABLE_DEPTH-1:0] meta_valid;
  logic        tag_miss_pass;       // reset 1: miss falls through to shadow
  logic        physical_tag_mode;   // reset 1: CXL.mem carries DPA, not VA LAM
  logic [63:0] mmio_meta_page;
  logic [63:0] mmio_meta_base;
  logic [63:0] mmio_meta_bound;

  function automatic logic [META_IDX_WIDTH-1:0] meta_hash(
    input logic [PHYS_ADDR_WIDTH-1:0] addr
  );
    // XOR 12-bit chunks of the 4 KiB page number.  Including addr[23:12]
    // makes consecutive pages map to distinct entries within a 16 MiB span.
    meta_hash = addr[23:12] ^ addr[35:24] ^ addr[47:36];
  endfunction

  logic [63:0] meta_ctrl_word;
  logic [63:0] s1_meta_base;
  logic [63:0] s1_meta_bound;
  logic [63:0] s1_meta_ctrl;
  logic        s1_meta_valid;
  logic        meta_hit;
  logic        meta_token_ok;
  logic        meta_bounds_ok;
  logic        meta_perms_ok;

  wire [PHYS_ADDR_WIDTH-1:0] req_real_addr = strip_lam_bits(req_addr);
  wire [META_IDX_WIDTH-1:0] req_meta_idx = meta_hash(req_real_addr);

  // Registered lookup is the read port of the three inferred metadata RAMs.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_meta_base  <= '0;
      s1_meta_bound <= '0;
      s1_meta_ctrl  <= '0;
      s1_meta_valid <= 1'b0;
    end else if (req_ready && req_valid) begin
      s1_meta_base  <= meta_obj_base[req_meta_idx];
      s1_meta_bound <= meta_obj_bound[req_meta_idx];
      s1_meta_ctrl  <= meta_ctrl[req_meta_idx];
      s1_meta_valid <= meta_valid[req_meta_idx];
    end
  end

  always_comb begin
    meta_ctrl_word = s1_meta_ctrl;
    meta_hit       = s1_meta_valid &&
                     (meta_ctrl_word[63:12] == s1_real_addr[63:12]);
    meta_token_ok  = (meta_ctrl_word[9:4] == s1_token);
    meta_bounds_ok = (s1_real_addr >= s1_meta_base) &&
                     (s1_real_end_addr >= s1_real_addr) &&
                     (s1_real_end_addr < s1_meta_bound);
    meta_perms_ok  = |(s1_access_type & meta_ctrl_word[3:1]);
  end

  // Stage 2 verification is combinational from the registered M20K output.
  // A final elastic register keeps that RAM-to-decision path out of the
  // interceptor state machine's 450 MHz timing path.
  logic current_fault;
  ceu_status_t current_status;

  always_comb begin
    checked_addr   = s1_has_lam ? s1_real_addr : s1_addr;
    current_fault  = 1'b0;
    current_status = CEU_STS_OK;

    if (s1_valid && s1_is_cxl && physical_tag_mode) begin
      if (meta_hit && !meta_bounds_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_BOUNDS;
      end else if (meta_hit && !meta_perms_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_PERM;
      end else if (!meta_hit && !tag_miss_pass) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end
    end else if (s1_valid && s1_is_cxl && !s1_has_lam) begin
      current_fault  = 1'b1;
      current_status = CEU_STS_FAULT;
    end else if (s1_valid && s1_has_lam) begin
      if (s1_revoked) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_REVOKED;
      end else if (!token_valid) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (!shadow_token_match) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (!shadow_bounds_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_BOUNDS;
      end else if (!shadow_perms_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_PERM;
      end else if (meta_hit && !meta_token_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else if (meta_hit && !meta_bounds_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_BOUNDS;
      end else if (meta_hit && !meta_perms_ok) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_PERM;
      end else if (!meta_hit && !tag_miss_pass) begin
        current_fault  = 1'b1;
        current_status = CEU_STS_FAULT;
      end else begin
        checked_addr[CBIT_POS] = 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_valid    <= 1'b0;
      s2_rsp_addr <= '0;
      s2_req_addr <= '0;
      s2_fault    <= 1'b0;
      s2_status   <= CEU_STS_OK;
    end else if (s2_ready) begin
      s2_valid    <= s1_valid;
      s2_rsp_addr <= checked_addr;
      s2_req_addr <= s1_addr;
      s2_fault    <= current_fault;
      s2_status   <= current_status;
    end
  end

  assign rsp_valid  = s2_valid;
  assign rsp_addr   = s2_rsp_addr;
  assign rsp_fault  = s2_fault;
  assign rsp_status = s2_status;

  // Fault interrupt: pulse on any fault
  assign fault_irq = rsp_valid && rsp_fault && rsp_ready;

  // Fault capture: latch address and reason on first fault (or update on each)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      fault_capture_addr   <= '0;
      fault_capture_reason <= '0;
      fault_count          <= '0;
    end else if (rsp_valid && rsp_fault && rsp_ready) begin
      fault_capture_addr   <= s2_req_addr;
      fault_capture_reason <= s2_status;
      fault_count          <= fault_count + 1'b1;
    end
  end

  //--------------------------------------------------------------------------
  // MMIO Doorbell Interface
  //--------------------------------------------------------------------------
  logic [63:0]              mmio_cmd_reg;
  logic [63:0]              mmio_status_reg;
  logic [63:0]              mmio_token_in;
  logic [63:0]              mmio_token_out;
  logic [63:0]              mmio_addr_in;
  logic [63:0]              mmio_addr_out;

  assign avmm_waitrequest = 1'b0;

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
          MMIO_FAULT_ADDR[15:0]:    avmm_readdata <= fault_capture_addr;
          MMIO_FAULT_INFO[15:0]:    avmm_readdata <= {28'b0, fault_count, fault_capture_reason};
          MMIO_REVOKE_BITMAP[15:0]: avmm_readdata <= {{(64-REVOKE_BITMAP_DEPTH){1'b0}}, revoke_bitmap};
          MMIO_META_CFG[15:0]:   avmm_readdata <= {62'b0, physical_tag_mode,
                                                   tag_miss_pass};
          MMIO_META_FLUSH[15:0]: avmm_readdata <= '0;
          MMIO_META_PAGE[15:0]:  avmm_readdata <= mmio_meta_page;
          MMIO_META_BASE[15:0]:  avmm_readdata <= mmio_meta_base;
          MMIO_META_BOUND[15:0]: avmm_readdata <= mmio_meta_bound;
          default: begin
            // Shadow register reads
            if (int'(avmm_address) >= MMIO_SHADOW_BASE &&
                int'(avmm_address) < (MMIO_SHADOW_BASE + SHADOW_REG_COUNT * 32)) begin
              automatic int idx = (int'(avmm_address) - MMIO_SHADOW_BASE) / 32;
              automatic int field = ((int'(avmm_address) - MMIO_SHADOW_BASE) % 32) / 8;
              case (field)
                0: avmm_readdata <= shadow_reg_file[idx].base;
                1: avmm_readdata <= shadow_reg_file[idx].bound;
                2: avmm_readdata <= {50'b0, shadow_reg_file[idx].valid,
                                     shadow_reg_file[idx].cbit,
                                     3'b0,
                                     shadow_reg_file[idx].perms,
                                     shadow_reg_file[idx].token};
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
      revoke_bitmap   <= '0;
      meta_valid      <= '0;
      for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
        shadow_reg_file[i] <= '0;
      end
      tag_miss_pass   <= 1'b1;
      physical_tag_mode <= 1'b1;
      mmio_meta_page  <= '0;
      mmio_meta_base  <= '0;
      mmio_meta_bound <= '0;
    end else if (spdm_key_valid && !spdm_key_loaded) begin
      // SPDM key provisioning: auto-load when KEY_EXCHANGE completes
      xor_secret_key  <= spdm_derived_key;
      key_valid       <= 1'b1;
      spdm_key_loaded <= 1'b1;
    end else if (avmm_write) begin
      case (avmm_address)
        MMIO_CEU_CMD[15:0]: begin
          mmio_cmd_reg <= avmm_writedata;
          case (ceu_cmd_t'(avmm_writedata[3:0]))
            CEU_CMD_GEN_TOKEN: begin
              // Generate a new token, skip revoked values
              automatic logic [CAP_TOKEN_WIDTH-1:0] new_token = lfsr_next;
              if (new_token == '0 || new_token == xor_secret_key) begin
                new_token = lfsr_next ^ {{(CAP_TOKEN_WIDTH-2){1'b0}}, 2'b11};
              end
              if (new_token == '0 || new_token == xor_secret_key) begin
                new_token = (xor_secret_key == {{(CAP_TOKEN_WIDTH-1){1'b0}}, 1'b1}) ?
                            {{(CAP_TOKEN_WIDTH-2){1'b0}}, 2'b10} :
                            {{(CAP_TOKEN_WIDTH-1){1'b0}}, 1'b1};
              end
              // Clear revocation bit for this new token
              revoke_bitmap[new_token] <= 1'b0;
              mmio_token_out  <= {58'b0, new_token};
              // The LAM value the compiler should use = token XOR secret_key
              mmio_addr_out   <= {58'b0, new_token ^ xor_secret_key};
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            CEU_CMD_SET_KEY: begin
              if (!spdm_key_loaded) begin
                xor_secret_key  <= mmio_token_in[XOR_KEY_WIDTH-1:0];
                key_valid       <= 1'b1;
              end
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            CEU_CMD_VERIFY: begin
              automatic logic [XOR_KEY_WIDTH-1:0] check_token;
              check_token = mmio_token_in[XOR_KEY_WIDTH-1:0] ^ xor_secret_key;
              if (check_token == '0) begin
                mmio_status_reg <= {60'b0, CEU_STS_FAULT}; // Null token
              end else if (revoke_bitmap[check_token]) begin
                mmio_status_reg <= {60'b0, CEU_STS_REVOKED};
              end else begin
                mmio_status_reg <= {60'b0, CEU_STS_OK};
              end
            end
            CEU_CMD_SET_SHADOW: begin
              automatic int idx = int'(mmio_token_in[19:16]);
              if (idx < SHADOW_REG_COUNT) begin
                shadow_reg_file[idx].base  <= mmio_addr_in;
                shadow_reg_file[idx].bound <= mmio_addr_out;
                shadow_reg_file[idx].token <= mmio_token_in[CAP_TOKEN_WIDTH-1:0];
                shadow_reg_file[idx].perms <= mmio_token_in[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
                shadow_reg_file[idx].cbit  <= mmio_token_in[12];
                shadow_reg_file[idx].valid <= mmio_token_in[13];
                mmio_status_reg <= {60'b0, CEU_STS_OK};
              end
            end
            CEU_CMD_REVOKE: begin
              // Revoke by token value: set bitmap bit
              automatic logic [CAP_TOKEN_WIDTH-1:0] revoke_token;
              revoke_token = mmio_token_in[CAP_TOKEN_WIDTH-1:0] ^ xor_secret_key;
              if (|revoke_token) begin
                revoke_bitmap[revoke_token] <= 1'b1;
              end
              // Also invalidate matching shadow register if index provided
              if (int'(mmio_addr_in[11:4]) < SHADOW_REG_COUNT) begin
                automatic int idx = int'(mmio_addr_in[11:4]);
                shadow_reg_file[idx].valid <= 1'b0;
              end
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            default: begin
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
          endcase
        end
        MMIO_CEU_TOKEN_IN[15:0]:  mmio_token_in  <= avmm_writedata;
        MMIO_CEU_ADDR_IN[15:0]:   mmio_addr_in   <= avmm_writedata;
        MMIO_CEU_ADDR_OUT[15:0]:  mmio_addr_out  <= avmm_writedata;
        MMIO_REVOKE_BITMAP[15:0]: revoke_bitmap   <= avmm_writedata[REVOKE_BITMAP_DEPTH-1:0];
        MMIO_META_PAGE[15:0]:  mmio_meta_page  <= avmm_writedata;
        MMIO_META_BASE[15:0]:  mmio_meta_base  <= avmm_writedata;
        MMIO_META_BOUND[15:0]: mmio_meta_bound <= avmm_writedata;
        MMIO_META_CTRL[15:0]: begin
          automatic int idx = int'(avmm_writedata[META_IDX_WIDTH-1:0]);
          meta_obj_base[idx]  <= mmio_meta_base;
          meta_obj_bound[idx] <= mmio_meta_bound;
          meta_ctrl[idx]      <= {mmio_meta_page[63:12],
                                  2'b00,
                                  avmm_writedata[29:24],
                                  avmm_writedata[18:16],
                                  avmm_writedata[15]};
          meta_valid[idx]     <= avmm_writedata[15];
          mmio_status_reg <= {60'b0, CEU_STS_OK};
        end
        MMIO_META_CFG[15:0]: begin
          tag_miss_pass     <= avmm_writedata[0];
          physical_tag_mode <= avmm_writedata[1];
        end
        MMIO_META_FLUSH[15:0]: begin
          if (avmm_writedata[0])
            meta_valid <= '0;
        end
        default: begin
          // Direct shadow register writes via MMIO
          if (int'(avmm_address) >= MMIO_SHADOW_BASE &&
              int'(avmm_address) < (MMIO_SHADOW_BASE + SHADOW_REG_COUNT * 32)) begin
            automatic int idx = (int'(avmm_address) - MMIO_SHADOW_BASE) / 32;
            automatic int field = ((int'(avmm_address) - MMIO_SHADOW_BASE) % 32) / 8;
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
