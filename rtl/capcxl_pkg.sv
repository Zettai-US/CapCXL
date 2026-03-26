//=====================================================================
// CapCXL Package: Common types, parameters, and register definitions
//=====================================================================
// Capability-Based Memory Protection for CXL
// Implements CHERI-style spatial and temporal memory safety with XOR tokens

package capcxl_pkg;

  //-------------------------------------------------------------------
  // Global Parameters
  //-------------------------------------------------------------------

  // Token encoding: LAM bits [62:57] encode capability token
  parameter TOKEN_WIDTH = 6;
  parameter TOKEN_MSB = 62;
  parameter TOKEN_LSB = 57;

  // Shadow register file
  parameter SHADOW_ENTRIES = 16;
  parameter SHADOW_ADDR_WIDTH = 4;

  // SAT (Source Address Table)
  parameter SAT_ENTRIES = 256;
  parameter SAT_ADDR_WIDTH = 8;

  // AXI-MM interface widths (for CXL R-tile)
  parameter AXI_ADDR_WIDTH = 64;
  parameter AXI_DATA_WIDTH = 512;  // HDM supports up to 512-bit data
  parameter AXI_ID_WIDTH = 12;

  // Host and group IDs for SAT
  parameter HOST_ID_WIDTH = 8;
  parameter GROUP_ID_WIDTH = 8;

  //-------------------------------------------------------------------
  // Type Definitions
  //-------------------------------------------------------------------

  // Capability Token Structure
  typedef struct packed {
    logic [TOKEN_WIDTH-1:0] token;    // XOR with secret key
    logic                   valid;    // Token is active
    logic                   c_bit;    // Capability bit (set by CEU after verification)
  } capability_token_t;

  // Shadow Register Entry (CHERI-style)
  typedef struct packed {
    logic [AXI_ADDR_WIDTH-1:0] base;         // Capability base address
    logic [AXI_ADDR_WIDTH-1:0] bound;        // Capability upper bound
    logic                      perm_read;    // Read permission
    logic                      perm_write;   // Write permission
    logic                      perm_exec;    // Execute permission
    logic                      valid;        // Entry is valid
    capability_token_t         capability;   // Associated token
  } shadow_entry_t;

  // SAT Entry (Source Address Table for Type 3)
  typedef struct packed {
    logic [HOST_ID_WIDTH-1:0]       host_id;        // Source host ID
    logic [GROUP_ID_WIDTH-1:0]      group_id;       // Access group
    logic [AXI_ADDR_WIDTH-1:0]      region_base;    // Region start address
    logic [AXI_ADDR_WIDTH-1:0]      region_size;    // Region size
    logic                           perm_read;      // Read allowed
    logic                           perm_write;     // Write allowed
    logic                           perm_exec;      // Execute allowed
    logic                           valid;          // Entry is valid
  } sat_entry_t;

  // CEU Command/Status Register definitions
  typedef enum logic [2:0] {
    CEU_CMD_NOP        = 3'b000,
    CEU_CMD_SET_TOKEN  = 3'b001,
    CEU_CMD_REVOKE_TOKEN = 3'b010,
    CEU_CMD_CLEAR_SHADOW = 3'b011,
    CEU_CMD_SET_KEY    = 3'b100    // Only writable by SPDM
  } ceu_cmd_t;

  // SAT Command definitions
  typedef enum logic [1:0] {
    SAT_CMD_NOP        = 2'b00,
    SAT_CMD_ADD_ENTRY  = 2'b01,
    SAT_CMD_DEL_ENTRY  = 2'b10,
    SAT_CMD_CLEAR_ALL  = 2'b11
  } sat_cmd_t;

  // SPDM State Machine
  typedef enum logic [3:0] {
    SPDM_STATE_IDLE        = 4'h0,
    SPDM_STATE_HELLO       = 4'h1,
    SPDM_STATE_GET_CAPS    = 4'h2,
    SPDM_STATE_NEG_ALGO    = 4'h3,
    SPDM_STATE_GET_DIGEST  = 4'h4,
    SPDM_STATE_GET_CERT    = 4'h5,
    SPDM_STATE_CHALLENGE   = 4'h6,
    SPDM_STATE_KEY_EXCHANGE = 4'h7,
    SPDM_STATE_FINISH      = 4'h8,
    SPDM_STATE_ACTIVE      = 4'h9,
    SPDM_STATE_ERROR       = 4'hF
  } spdm_state_t;

  //-------------------------------------------------------------------
  // MMIO Register Map (relative to BAR address)
  //-------------------------------------------------------------------
  // CEU MMIO (Port 0): Base address configurable via PCI BAR
  parameter CEU_MMIO_BASE = 64'h0000_0000;

  // CEU Registers (32-bit MMIO)
  parameter CEU_DOORBELL_OFFSET    = 32'h00;      // Write: command, Index: shadow entry
  parameter CEU_STATUS_OFFSET      = 32'h04;      // Read: CEU status/fault info
  parameter CEU_FAULT_ADDR_OFFSET  = 32'h08;      // Read: Address of failed access
  parameter CEU_TOKEN_OFFSET       = 32'h0C;      // Write: Token value for entry
  parameter CEU_BOUND_OFFSET       = 32'h10;      // Write: Upper bound
  parameter CEU_PERM_OFFSET        = 32'h14;      // Write: RWX permissions
  parameter CEU_CLEAR_OFFSET       = 32'h18;      // Write: Clear token (revoke)

  // SAT MMIO (Port 1): Base address configurable via PCI BAR
  parameter SAT_MMIO_BASE = 64'h0000_0000;

  // SAT Registers (32-bit MMIO)
  parameter SAT_ENTRY_IDX_OFFSET   = 32'h00;      // Write: SAT entry index
  parameter SAT_ENTRY_HOST_OFFSET  = 32'h04;      // Write: Host ID for entry
  parameter SAT_ENTRY_REGION_OFFSET = 32'h08;     // Write: Region base/size
  parameter SAT_ENTRY_PERM_OFFSET  = 32'h0C;      // Write: RWX permissions
  parameter SAT_CMD_OFFSET         = 32'h10;      // Write: SAT command
  parameter SAT_STATUS_OFFSET      = 32'h14;      // Read: SAT status
  parameter SAT_VIOLATION_ADDR_OFFSET = 32'h18;   // Read: Violation address

  //-------------------------------------------------------------------
  // Utility Functions
  //-------------------------------------------------------------------

  // Check if address is within capability bounds
  function automatic logic in_bounds(
    logic [AXI_ADDR_WIDTH-1:0] addr,
    logic [AXI_ADDR_WIDTH-1:0] base,
    logic [AXI_ADDR_WIDTH-1:0] bound
  );
    return (addr >= base && addr < bound);
  endfunction

  // Extract token from LAM bits
  function automatic logic [TOKEN_WIDTH-1:0] extract_token(
    logic [AXI_ADDR_WIDTH-1:0] addr
  );
    return addr[TOKEN_MSB:TOKEN_LSB];
  endfunction

  // Check token validity (XOR with key should yield 0)
  function automatic logic verify_token(
    logic [TOKEN_WIDTH-1:0] token,
    logic [TOKEN_WIDTH-1:0] secret_key
  );
    return (token ^ secret_key) == 0;
  endfunction

endpackage

