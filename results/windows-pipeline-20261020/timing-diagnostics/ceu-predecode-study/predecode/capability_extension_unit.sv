//------------------------------------------------------------------------------
// Capability Extension Unit (CEU) - Enhanced
//------------------------------------------------------------------------------

`timescale 1ns/1ps

// The CEU is the core hardware security engine for CapCXL. It:
//   1. Strips LAM bits from the physical address
//   2. Performs XOR-based token verification (public + secret parts)
//   3. Checks revocation bitmap for O(1) temporal safety
//   4. Sets C-bit (bit 57) to 1 on successful verification
//   5. Raises FAULT interrupt on token mismatch or revoked token
//   6. Provides MMIO doorbell interface for compiler communication
//   7. Captures fault address/reason for debugging
//
// Token verification:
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
#(parameter bit PIPELINE_MMIO = 1'b0)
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

  logic spdm_key_loaded;

  // The board CSR port carries one registered command into the local CEU
  // decode. The default standalone interface keeps its original latency.
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON" *)
  logic [15:0] csr_address;
  logic [63:0] csr_writedata;
  logic [7:0] csr_byteenable;
  logic csr_read, csr_write;
  if (PIPELINE_MMIO) begin : g_mmio_input
    always_ff @(posedge clk) begin
      csr_address <= avmm_address;
      csr_writedata <= avmm_writedata;
      csr_byteenable <= avmm_byteenable;
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin csr_read <= 0; csr_write <= 0; end
      else begin
        csr_read <= avmm_read;
        // Preserve provisioning priority on the acceptance edge as well as
        // at commit: a coincident host write must not reappear one cycle later.
        csr_write <= avmm_write && !(spdm_key_valid && !spdm_key_loaded);
      end
    end
  end else begin : g_mmio_direct
    assign csr_address = avmm_address;
    assign csr_writedata = avmm_writedata;
    assign csr_byteenable = avmm_byteenable;
    assign csr_read = avmm_read;
    assign csr_write = avmm_write;
  end


  //--------------------------------------------------------------------------
  // Secret XOR key register (set by SPDM or trusted entity, not accessible to OS)
  //--------------------------------------------------------------------------
  logic [XOR_KEY_WIDTH-1:0] xor_secret_key;
  logic                     key_valid;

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
  assign gen_token_cmd = csr_write &&
                         csr_address == MMIO_CEU_CMD[15:0] &&
                         csr_writedata[3:0] == CEU_CMD_GEN_TOKEN;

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
  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base, bound;
    logic [CAP_TOKEN_WIDTH-1:0] token;
    logic [2:0] perms;
    logic cbit;
  } shadow_payload_t;
  shadow_payload_t shadow_payload [SHADOW_REG_COUNT];
  logic [SHADOW_REG_COUNT-1:0] shadow_base_written, shadow_bound_written;
  logic [SHADOW_REG_COUNT-1:0] shadow_meta_written, shadow_valid_q;
  logic [SHADOW_REG_COUNT-1:0] shadow_base_we, shadow_bound_we, shadow_meta_we;
  logic [SHADOW_REG_COUNT-1:0] shadow_revoke;
  logic [63:0] shadow_base_data, shadow_bound_data, shadow_meta_data;

  // Reset the initialization flags, then expose zero for each unwritten field.
  // This preserves reset/readback behavior without clearing the wide payload.
  always_comb begin
    for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
      shadow_reg_file[i] = '0;
      if (shadow_base_written[i]) shadow_reg_file[i].base = shadow_payload[i].base;
      if (shadow_bound_written[i]) shadow_reg_file[i].bound = shadow_payload[i].bound;
      if (shadow_meta_written[i]) begin
        shadow_reg_file[i].token = shadow_payload[i].token;
        shadow_reg_file[i].perms = shadow_payload[i].perms;
        shadow_reg_file[i].cbit = shadow_payload[i].cbit;
      end
      shadow_reg_file[i].valid = shadow_valid_q[i];
    end
  end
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

  assign req_ready = !s1_valid || rsp_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_valid       <= 1'b0;
      s1_addr        <= '0;
      s1_real_addr   <= '0;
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
                         (s1_real_addr <  shadow_entry.bound);
    shadow_perms_ok    = shadow_bounds_ok &&
                         |(s1_access_type & shadow_entry.perms);
  end

  //--------------------------------------------------------------------------
  // Metadata tag table (CHERI metadata reservation)
  // Three parallel 64-bit words per entry (BRAM-friendly):
  //   ctrl word: [0] valid, [3:1] perms, [9:4] token, [63:12] page_base
  //--------------------------------------------------------------------------
  logic [63:0] meta_obj_base  [META_TABLE_DEPTH];
  logic [63:0] meta_obj_bound [META_TABLE_DEPTH];
  logic [63:0] meta_ctrl      [META_TABLE_DEPTH];
  logic        tag_miss_pass;       // reset 1: miss falls through to shadow
  logic [63:0] mmio_meta_page;
  logic [63:0] mmio_meta_base;
  logic [63:0] mmio_meta_bound;

  function automatic logic [META_IDX_WIDTH-1:0] meta_hash(
    input logic [PHYS_ADDR_WIDTH-1:0] addr
  );
    meta_hash = addr[51:40] ^ addr[39:28] ^ addr[27:16];
  endfunction

  wire [META_IDX_WIDTH-1:0] meta_idx = meta_hash(s1_real_addr);

  logic [63:0] meta_ctrl_word;
  logic        meta_hit;
  logic        meta_token_ok;
  logic        meta_bounds_ok;
  logic        meta_perms_ok;

  always_comb begin
    meta_ctrl_word = meta_ctrl[meta_idx];
    meta_hit       = meta_ctrl_word[0] &&
                     (meta_ctrl_word[63:12] == s1_real_addr[63:12]);
    meta_token_ok  = (meta_ctrl_word[9:4] == s1_token);
    meta_bounds_ok = (s1_real_addr >= meta_obj_base[meta_idx]) &&
                     (s1_real_addr <  meta_obj_bound[meta_idx]);
    meta_perms_ok  = |(s1_access_type & meta_ctrl_word[3:1]);
  end

  // Output logic
  assign rsp_valid = s1_valid;

  logic current_fault;
  ceu_status_t current_status;

  always_comb begin
    checked_addr   = s1_has_lam ? s1_real_addr : s1_addr;
    rsp_addr       = checked_addr;
    current_fault  = 1'b0;
    current_status = CEU_STS_OK;

    if (s1_valid && s1_is_cxl && !s1_has_lam) begin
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
        rsp_addr[CBIT_POS] = 1'b1;
      end
    end

    rsp_fault  = current_fault;
    rsp_status = current_status;
  end

  // Fault interrupt: pulse on any fault
  assign fault_irq = rsp_valid && rsp_fault && rsp_ready;

  // Fault capture: latch address and reason on first fault (or update on each)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      fault_capture_addr   <= '0;
      fault_capture_reason <= '0;
      fault_count          <= '0;
    end else if (rsp_valid && rsp_fault && rsp_ready) begin
      fault_capture_addr   <= s1_addr;
      fault_capture_reason <= current_status;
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

  // Decode each shadow entry independently. Only the entries overlapping
  // dedicated CSRs need those address exclusions in their write-enable cone.
  logic [SHADOW_REG_COUNT-1:0] shadow_direct_select;
  always_comb begin
    for (int idx = 0; idx < SHADOW_REG_COUNT; idx++) begin
      shadow_direct_select[idx] = csr_address[15:5] ==
          (11'(MMIO_SHADOW_BASE >> 5) + 11'(idx));
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_CMD >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_CEU_CMD[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_IN >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_CEU_TOKEN_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_IN >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_CEU_ADDR_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_OUT >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_CEU_ADDR_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_REVOKE_BITMAP >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_REVOKE_BITMAP[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_PAGE >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_META_PAGE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BASE >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_META_BASE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BOUND >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_META_BOUND[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_CTRL >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_META_CTRL[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_CFG >> 5))
        shadow_direct_select[idx] &= csr_address != MMIO_META_CFG[15:0];
    end
  end

  always_comb begin
    shadow_base_we = '0;
    shadow_bound_we = '0;
    shadow_meta_we = '0;
    shadow_revoke = '0;
    shadow_base_data = csr_writedata;
    shadow_bound_data = csr_writedata;
    shadow_meta_data = csr_writedata;
    if (csr_write && !(spdm_key_valid && !spdm_key_loaded)) begin
      for (int idx = 0; idx < SHADOW_REG_COUNT; idx++) begin
        shadow_base_we[idx] = shadow_direct_select[idx] && csr_address[4:3] == 0;
        shadow_bound_we[idx] = shadow_direct_select[idx] && csr_address[4:3] == 1;
        shadow_meta_we[idx] = shadow_direct_select[idx] && csr_address[4:3] == 2;
      end
      if (csr_address == MMIO_CEU_CMD[15:0]) begin
        case (ceu_cmd_t'(csr_writedata[3:0]))
          CEU_CMD_SET_SHADOW: begin
            if (int'(mmio_token_in[19:16]) < SHADOW_REG_COUNT) begin
              shadow_base_we[mmio_token_in[19:16]] = 1'b1;
              shadow_bound_we[mmio_token_in[19:16]] = 1'b1;
              shadow_meta_we[mmio_token_in[19:16]] = 1'b1;
              shadow_base_data = mmio_addr_in;
              shadow_bound_data = mmio_addr_out;
              shadow_meta_data = mmio_token_in;
            end
          end
          CEU_CMD_REVOKE: begin
            if (int'(mmio_addr_in[11:4]) < SHADOW_REG_COUNT)
              shadow_revoke[mmio_addr_in[11:4]] = 1'b1;
          end
          default: begin end
        endcase
      end
    end
  end

  always_ff @(posedge clk) begin
    for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
      if (shadow_base_we[i]) shadow_payload[i].base <= shadow_base_data;
      if (shadow_bound_we[i]) shadow_payload[i].bound <= shadow_bound_data;
      if (shadow_meta_we[i]) begin
        shadow_payload[i].token <= shadow_meta_data[CAP_TOKEN_WIDTH-1:0];
        shadow_payload[i].perms <= shadow_meta_data[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
        shadow_payload[i].cbit <= shadow_meta_data[12];
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      shadow_base_written <= '0;
      shadow_bound_written <= '0;
      shadow_meta_written <= '0;
      shadow_valid_q <= '0;
    end else begin
      for (int i = 0; i < SHADOW_REG_COUNT; i++) begin
        if (shadow_base_we[i]) shadow_base_written[i] <= 1'b1;
        if (shadow_bound_we[i]) shadow_bound_written[i] <= 1'b1;
        if (shadow_meta_we[i]) begin
          shadow_meta_written[i] <= 1'b1;
          shadow_valid_q[i] <= shadow_meta_data[13];
        end
        if (shadow_revoke[i]) shadow_valid_q[i] <= 1'b0;
      end
    end
  end

  assign avmm_waitrequest = 1'b0;

  // Decode the dedicated CSRs and shadow entries in parallel. Exclude a
  // dedicated address only from the shadow entry with which it overlaps.
  // Decode in parallel with csr_address's existing input register. The
  // bank snapshot still occurs on the same edge as the old implementation,
  // before simultaneous CSR writes commit. No CSR latency is added.
  function automatic logic shadow_read_hit(input logic [15:0] a, input int idx);
      shadow_read_hit = a[15:5] ==
          (11'(MMIO_SHADOW_BASE >> 5) + 11'(idx));
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_CMD >> 5))
        shadow_read_hit &= a != MMIO_CEU_CMD[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_STATUS >> 5))
        shadow_read_hit &= a != MMIO_CEU_STATUS[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_IN >> 5))
        shadow_read_hit &= a != MMIO_CEU_TOKEN_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_OUT >> 5))
        shadow_read_hit &= a != MMIO_CEU_TOKEN_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_IN >> 5))
        shadow_read_hit &= a != MMIO_CEU_ADDR_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_OUT >> 5))
        shadow_read_hit &= a != MMIO_CEU_ADDR_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_ADDR >> 5))
        shadow_read_hit &= a != MMIO_FAULT_ADDR[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_INFO >> 5))
        shadow_read_hit &= a != MMIO_FAULT_INFO[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_REVOKE_BITMAP >> 5))
        shadow_read_hit &= a != MMIO_REVOKE_BITMAP[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_CFG >> 5))
        shadow_read_hit &= a != MMIO_META_CFG[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_PAGE >> 5))
        shadow_read_hit &= a != MMIO_META_PAGE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BASE >> 5))
        shadow_read_hit &= a != MMIO_META_BASE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BOUND >> 5))
        shadow_read_hit &= a != MMIO_META_BOUND[15:0];
  endfunction
  function automatic logic [12:0] dedicated_read_decode(input logic [15:0] a);
    dedicated_read_decode[0] = a == MMIO_CEU_CMD[15:0];
    dedicated_read_decode[1] = a == MMIO_CEU_STATUS[15:0];
    dedicated_read_decode[2] = a == MMIO_CEU_TOKEN_IN[15:0];
    dedicated_read_decode[3] = a == MMIO_CEU_TOKEN_OUT[15:0];
    dedicated_read_decode[4] = a == MMIO_CEU_ADDR_IN[15:0];
    dedicated_read_decode[5] = a == MMIO_CEU_ADDR_OUT[15:0];
    dedicated_read_decode[6] = a == MMIO_FAULT_ADDR[15:0];
    dedicated_read_decode[7] = a == MMIO_FAULT_INFO[15:0];
    dedicated_read_decode[8] = a == MMIO_REVOKE_BITMAP[15:0];
    dedicated_read_decode[9] = a == MMIO_META_CFG[15:0];
    dedicated_read_decode[10] = a == MMIO_META_PAGE[15:0];
    dedicated_read_decode[11] = a == MMIO_META_BASE[15:0];
    dedicated_read_decode[12] = a == MMIO_META_BOUND[15:0];
  endfunction
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [SHADOW_REG_COUNT-1:0] shadow_base_select, shadow_bound_select, shadow_meta_select;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [12:0] dedicated_select;
  if (PIPELINE_MMIO) begin : g_read_predecode
    always_ff @(posedge clk) begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd0;
        shadow_bound_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd1;
        shadow_meta_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd2;
      end
      dedicated_select <= dedicated_read_decode(avmm_address);
    end
  end else begin : g_read_decode_direct
    always_comb begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd0;
        shadow_bound_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd1;
        shadow_meta_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd2;
      end
      dedicated_select = dedicated_read_decode(csr_address);
    end
  end
  localparam int READ_BANK_SIZE = 4;
  localparam int READ_BANK_COUNT = SHADOW_REG_COUNT / READ_BANK_SIZE;
  localparam int READ_GROUP_SIZE = 4;
  localparam int READ_GROUP_COUNT = READ_BANK_COUNT / READ_GROUP_SIZE;
  logic [63:0] shadow_read_data, mmio_read_data, dedicated_read_data;
  logic [63:0] read_bank_d [READ_BANK_COUNT];
  logic [63:0] read_bank_q [READ_BANK_COUNT];
  logic [63:0] read_group_d [READ_GROUP_COUNT];
  logic [63:0] read_group_q [READ_GROUP_COUNT];
  logic [63:0] dedicated_read_q, dedicated_group_q, pipeline_read_data;
  logic read_bank_valid_q, read_group_valid_q;
  always_comb begin
    shadow_read_data = '0;
    for (int bank = 0; bank < READ_BANK_COUNT; bank++) begin
      read_bank_d[bank] = '0;
      for (int slot = 0; slot < READ_BANK_SIZE; slot++) begin
        read_bank_d[bank] |= {64{shadow_base_select[bank*READ_BANK_SIZE+slot]}} & shadow_reg_file[bank*READ_BANK_SIZE+slot].base;
        read_bank_d[bank] |= {64{shadow_bound_select[bank*READ_BANK_SIZE+slot]}} & shadow_reg_file[bank*READ_BANK_SIZE+slot].bound;
        read_bank_d[bank] |= {64{shadow_meta_select[bank*READ_BANK_SIZE+slot]}} &
          {50'b0, shadow_reg_file[bank*READ_BANK_SIZE+slot].valid,
           shadow_reg_file[bank*READ_BANK_SIZE+slot].cbit, 3'b0,
           shadow_reg_file[bank*READ_BANK_SIZE+slot].perms,
           shadow_reg_file[bank*READ_BANK_SIZE+slot].token};
      end
      shadow_read_data |= read_bank_d[bank];
    end

    dedicated_read_data = 0;
    dedicated_read_data |= {64{dedicated_select[0]}} & mmio_cmd_reg;
    dedicated_read_data |= {64{dedicated_select[1]}} & mmio_status_reg;
    dedicated_read_data |= {64{dedicated_select[2]}} & mmio_token_in;
    dedicated_read_data |= {64{dedicated_select[3]}} & mmio_token_out;
    dedicated_read_data |= {64{dedicated_select[4]}} & mmio_addr_in;
    dedicated_read_data |= {64{dedicated_select[5]}} & mmio_addr_out;
    dedicated_read_data |= {64{dedicated_select[6]}} & fault_capture_addr;
    dedicated_read_data |= {64{dedicated_select[7]}} & {28'b0, fault_count, fault_capture_reason};
    dedicated_read_data |= {64{dedicated_select[8]}} & {{(64-REVOKE_BITMAP_DEPTH){1'b0}}, revoke_bitmap};
    dedicated_read_data |= {64{dedicated_select[9]}} & {63'b0, tag_miss_pass};
    dedicated_read_data |= {64{dedicated_select[10]}} & mmio_meta_page;
    dedicated_read_data |= {64{dedicated_select[11]}} & mmio_meta_base;
    dedicated_read_data |= {64{dedicated_select[12]}} & mmio_meta_bound;
    mmio_read_data = shadow_read_data | dedicated_read_data;
    pipeline_read_data = dedicated_group_q;
    for (int group_index = 0; group_index < READ_GROUP_COUNT; group_index++) begin
      read_group_d[group_index] = '0;
      for (int bank = 0; bank < READ_GROUP_SIZE; bank++)
        read_group_d[group_index] |= read_bank_q[group_index*READ_GROUP_SIZE+bank];
      pipeline_read_data |= read_group_q[group_index];
    end
  end

  if (PIPELINE_MMIO) begin : g_mmio_read_pipeline
    // Snapshot before writes commit on this clock, then reduce local groups.
    // Payload runs freely; reset only cancels response validity.
    always_ff @(posedge clk) begin
      for (int bank = 0; bank < READ_BANK_COUNT; bank++) read_bank_q[bank] <= read_bank_d[bank];
      for (int group_index = 0; group_index < READ_GROUP_COUNT; group_index++) read_group_q[group_index] <= read_group_d[group_index];
      dedicated_read_q <= dedicated_read_data;
      dedicated_group_q <= dedicated_read_q;
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        read_bank_valid_q <= 0;
        read_group_valid_q <= 0;
        avmm_readdatavalid <= 0;
        avmm_readdata <= 0;
      end else begin
        read_bank_valid_q <= csr_read;
        read_group_valid_q <= read_bank_valid_q;
        avmm_readdatavalid <= read_group_valid_q;
        if (read_group_valid_q) avmm_readdata <= pipeline_read_data;
      end
    end
  end else begin : g_mmio_read_direct
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        avmm_readdata <= '0;
        avmm_readdatavalid <= 1'b0;
      end else begin
        avmm_readdatavalid <= csr_read;
        if (csr_read) avmm_readdata <= mmio_read_data;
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
      for (int i = 0; i < META_TABLE_DEPTH; i++) begin
        meta_obj_base[i]  <= '0;
        meta_obj_bound[i] <= '0;
        meta_ctrl[i]      <= '0;
      end
      tag_miss_pass   <= 1'b1;
      mmio_meta_page  <= '0;
      mmio_meta_base  <= '0;
      mmio_meta_bound <= '0;
    end else if (spdm_key_valid && !spdm_key_loaded) begin
      // SPDM key provisioning: auto-load when KEY_EXCHANGE completes
      xor_secret_key  <= spdm_derived_key;
      key_valid       <= 1'b1;
      spdm_key_loaded <= 1'b1;
    end else if (csr_write) begin
      case (csr_address)
        MMIO_CEU_CMD[15:0]: begin
          mmio_cmd_reg <= csr_writedata;
          case (ceu_cmd_t'(csr_writedata[3:0]))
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
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
            default: begin
              mmio_status_reg <= {60'b0, CEU_STS_OK};
            end
          endcase
        end
        MMIO_CEU_TOKEN_IN[15:0]:  mmio_token_in  <= csr_writedata;
        MMIO_CEU_ADDR_IN[15:0]:   mmio_addr_in   <= csr_writedata;
        MMIO_CEU_ADDR_OUT[15:0]:  mmio_addr_out  <= csr_writedata;
        MMIO_REVOKE_BITMAP[15:0]: revoke_bitmap   <= csr_writedata[REVOKE_BITMAP_DEPTH-1:0];
        MMIO_META_PAGE[15:0]:  mmio_meta_page  <= csr_writedata;
        MMIO_META_BASE[15:0]:  mmio_meta_base  <= csr_writedata;
        MMIO_META_BOUND[15:0]: mmio_meta_bound <= csr_writedata;
        MMIO_META_CTRL[15:0]: begin
          automatic int idx = int'(csr_writedata[META_IDX_WIDTH-1:0]);
          meta_obj_base[idx]  <= mmio_meta_base;
          meta_obj_bound[idx] <= mmio_meta_bound;
          meta_ctrl[idx]      <= {mmio_meta_page[63:12],
                                  2'b00,
                                  csr_writedata[29:24],
                                  csr_writedata[18:16],
                                  csr_writedata[15]};
          mmio_status_reg <= {60'b0, CEU_STS_OK};
        end
        MMIO_META_CFG[15:0]:   tag_miss_pass <= csr_writedata[0];
        default: begin
          // Shadow storage updates use the parallel decoder above.
        end
      endcase
    end
  end

endmodule
