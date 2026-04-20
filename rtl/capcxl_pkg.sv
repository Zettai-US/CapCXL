//------------------------------------------------------------------------------
// CapCXL Package - Common types and parameters for the CapCXL architecture
//------------------------------------------------------------------------------
package capcxl_pkg;

  // CapCXL address parameters
  parameter int PHYS_ADDR_WIDTH   = 64;
  parameter int LAM_BIT_HI        = 62;  // Upper LAM bit position
  parameter int LAM_BIT_LO        = 57;  // Lower LAM bit position (6 bits for token)
  parameter int LAM_TOKEN_WIDTH   = LAM_BIT_HI - LAM_BIT_LO + 1; // 6 bits
  parameter int CBIT_POS          = 57;  // C-bit position (bit 57, after LAM strip)
  parameter int CAP_TOKEN_WIDTH   = LAM_TOKEN_WIDTH; // Must match LAM bit range
  parameter int REAL_VA_WIDTH     = 57;  // Real VA is untouched below LAM

  // Shadow register parameters
  parameter int SHADOW_REG_COUNT  = 16;  // Number of shadow register pairs
  parameter int SHADOW_REG_WIDTH  = 64;

  // CEU XOR key width
  parameter int XOR_KEY_WIDTH     = CAP_TOKEN_WIDTH;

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

  parameter int SAT_TABLE_DEPTH  = 256;
  parameter int SAT_ADDR_WIDTH   = $clog2(SAT_TABLE_DEPTH);

  // Revocation bitmap: 1 bit per token value (2^TOKEN_WIDTH entries)
  parameter int REVOKE_BITMAP_DEPTH = 1 << CAP_TOKEN_WIDTH; // 64 entries for 6-bit tokens

  // Near memory distributor
  parameter int NMD_INTERLEAVE_BIT  = 7;  // addr bit for channel select (128B interleave)
  parameter int NMD_NUM_CHANNELS    = 2;

  // MMIO doorbell register map offsets
  parameter int MMIO_CEU_CMD       = 16'h0000;
  parameter int MMIO_CEU_STATUS    = 16'h0008;
  parameter int MMIO_CEU_TOKEN_IN  = 16'h0010;
  parameter int MMIO_CEU_TOKEN_OUT = 16'h0018;
  parameter int MMIO_CEU_ADDR_IN   = 16'h0020;
  parameter int MMIO_CEU_ADDR_OUT  = 16'h0028;
  parameter int MMIO_CEU_KEY       = 16'h0030;
  parameter int MMIO_FAULT_ADDR    = 16'h0038;  // Last fault address capture
  parameter int MMIO_FAULT_INFO    = 16'h0040;  // Last fault reason + count
  parameter int MMIO_REVOKE_BITMAP = 16'h0080;  // Revocation bitmap base (8 bytes = 64 bits)
  parameter int MMIO_SHADOW_BASE   = 16'h0100;  // Shadow regs start here
  parameter int MMIO_SAT_BASE      = 16'h1000;  // SAT table starts here

endpackage
