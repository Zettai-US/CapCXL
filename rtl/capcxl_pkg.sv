//------------------------------------------------------------------------------
// CapCXL Package - Common types and parameters for the CapCXL architecture
//------------------------------------------------------------------------------

`timescale 1ns/1ps

package capcxl_pkg;

  // CapCXL address parameters
  localparam int PHYS_ADDR_WIDTH   = 64;
  localparam int LAM_BIT_HI        = 62;  // Upper LAM bit position
  localparam int LAM_BIT_LO        = 57;  // Lower LAM bit position (6 bits for token)
  localparam int LAM_TOKEN_WIDTH   = LAM_BIT_HI - LAM_BIT_LO + 1; // 6 bits
  localparam int CBIT_POS          = 57;  // C-bit position (bit 57, after LAM strip)
  localparam int CAP_TOKEN_WIDTH   = LAM_TOKEN_WIDTH; // Must match LAM bit range
  localparam int REAL_VA_WIDTH     = 57;  // Real VA is untouched below LAM

  // Shadow register parameters
  localparam int SHADOW_REG_COUNT  = 64;  // token-indexed: entry address = token
  localparam int SHADOW_REG_WIDTH  = 64;

  // Per-object metadata tag table (CHERI metadata reservation)
  localparam int META_TABLE_DEPTH  = 4096;
  localparam int META_IDX_WIDTH    = $clog2(META_TABLE_DEPTH); // 12

  // CEU XOR key width
  localparam int XOR_KEY_WIDTH     = CAP_TOKEN_WIDTH;

  // CXL device type definitions
  typedef enum logic [1:0] {
    CXL_TYPE1 = 2'b00,  // CXL.cache only
    CXL_TYPE2 = 2'b01,  // CXL.cache + CXL.mem (accelerator)
    CXL_TYPE3 = 2'b10   // CXL.mem only (memory expander)
  } cxl_device_type_t;

  // Capability token structure (fat pointer metadata)
  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base_addr;   // Base address of capability
    logic [PHYS_ADDR_WIDTH-1:0] end_addr;    // End address (bounds)
    logic [CAP_TOKEN_WIDTH-1:0] token;       // Capability token
    logic [2:0]                 permissions;  // R/W/X permissions
    logic                       valid;       // Capability valid
  } capability_t;

  // Shadow register entry (base + bounds + token)
  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base;
    logic [PHYS_ADDR_WIDTH-1:0] bound;
    logic [CAP_TOKEN_WIDTH-1:0] token;
    logic [2:0]                 perms;  // RWX
    logic                       cbit;   // The CHERI-style C-bit
    logic                       valid;
  } shadow_reg_entry_t;

  // Metadata tag table entry: per-object capability metadata reserved
  // in hardware, indexed by XOR-fold hash of the 4KB page number.
  typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0]  obj_base;
    logic [PHYS_ADDR_WIDTH-1:0]  obj_bound;
    logic [PHYS_ADDR_WIDTH-1:12] page_base; // 4KB page number
    logic [CAP_TOKEN_WIDTH-1:0]  token;
    logic [2:0]                  perms;
    logic                        valid;
  } meta_entry_t;

  // CEU command for MMIO doorbell interface
  typedef enum logic [3:0] {
    CEU_CMD_NOP         = 4'h0,
    CEU_CMD_GEN_TOKEN   = 4'h1,  // Generate new capability token
    CEU_CMD_REVOKE      = 4'h2,  // Revoke a capability token
    CEU_CMD_VERIFY      = 4'h3,  // Verify a token (manual)
    CEU_CMD_SET_KEY     = 4'h4,  // Set XOR secret key
    CEU_CMD_QUERY       = 4'h5,  // Query capability status
    CEU_CMD_SET_SHADOW  = 4'h6,  // Write a shadow register
    CEU_CMD_GET_SHADOW  = 4'h7   // Read a shadow register
  } ceu_cmd_t;

  // CEU status codes
  typedef enum logic [3:0] {
    CEU_STS_OK          = 4'h0,
    CEU_STS_FAULT       = 4'h1,  // Token verification failed
    CEU_STS_BOUNDS      = 4'h2,  // Bounds check failed
    CEU_STS_PERM        = 4'h3,  // Permission violation
    CEU_STS_REVOKED     = 4'h4,  // Token was revoked
    CEU_STS_BUSY        = 4'hF
  } ceu_status_t;

  // Access control entry for Type 3 device SAT table
  typedef struct packed {
    logic [15:0] host_id;
    logic [15:0] group_id;       // Global user group
    logic [63:0] dcd_region_base;
    logic [63:0] dcd_region_size;
    logic [2:0]  permissions;    // RWX for this host/group
    logic        valid;
  } sat_entry_t;

  localparam int SAT_TABLE_DEPTH  = 256;
  localparam int SAT_ADDR_WIDTH   = $clog2(SAT_TABLE_DEPTH);

  // Revocation bitmap: 1 bit per token value (2^TOKEN_WIDTH entries)
  localparam int REVOKE_BITMAP_DEPTH = 1 << CAP_TOKEN_WIDTH; // 64 entries for 6-bit tokens

  // MMIO doorbell register map offsets
  localparam int MMIO_CEU_CMD       = 32'h0000_0000;
  localparam int MMIO_CEU_STATUS    = 32'h0000_0008;
  localparam int MMIO_CEU_TOKEN_IN  = 32'h0000_0010;
  localparam int MMIO_CEU_TOKEN_OUT = 32'h0000_0018;
  localparam int MMIO_CEU_ADDR_IN   = 32'h0000_0020;
  localparam int MMIO_CEU_ADDR_OUT  = 32'h0000_0028;
  localparam int MMIO_CEU_KEY       = 32'h0000_0030;
  localparam int MMIO_FAULT_ADDR    = 32'h0000_0038;  // Last fault address capture
  localparam int MMIO_FAULT_INFO    = 32'h0000_0040;  // Last fault reason + count
  localparam int MMIO_REVOKE_BITMAP = 32'h0000_0080;  // Revocation bitmap base (8 bytes = 64 bits)
  localparam int MMIO_SHADOW_BASE   = 32'h0000_0100;  // Shadow regs start here
  localparam int MMIO_META_PAGE     = 32'h0000_0300;  // meta doorbell: page
  localparam int MMIO_META_BASE     = 32'h0000_0308;  // meta doorbell: obj base
  localparam int MMIO_META_BOUND    = 32'h0000_0310;  // meta doorbell: obj bound
  localparam int MMIO_META_CTRL     = 32'h0000_0318;  // meta doorbell: commit
  localparam int MMIO_META_CFG      = 32'h0000_0320;  // bit0: miss-pass, bit1: physical DPA
  localparam int MMIO_META_FLUSH    = 32'h0000_0328;  // write bit0: invalidate all metadata
  localparam int MMIO_SAT_BASE      = 32'h0000_1000;  // SAT table starts here

endpackage
