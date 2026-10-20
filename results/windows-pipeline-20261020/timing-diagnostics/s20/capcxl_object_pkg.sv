// Native object-directory ABI 1. Raw DVSEC/HDM remains 32 GiB; applications
// receive only the aligned payload extent. The tail is internal DDR storage.
`timescale 1ns/1ps
package capcxl_object_pkg;
  localparam logic [63:0] OBJECT_RAW_BYTES = 64'd34359738368;
  localparam logic [63:0] OBJECT_PAYLOAD_BYTES = 64'd33317453824;
  localparam int OBJECT_SHIFT = 10;
  localparam int OBJECT_CACHE_LINES = 32;
  // Card 9100125: repeatable bit-22 corruption at DPA 0x53fac7200 on
  // 2026-10-16. Retire the containing 4 KiB page into reserved tail space.
  // This is a board-specific quarantine, not a claim about the DDR root cause.
  localparam logic [51:0] OBJECT_RETIRED_PAGE = 52'h000053fac7000;
  localparam logic [51:0] OBJECT_SPARE_PAGE = 52'h00007fffff000;
  localparam logic [63:0] OBJECT_CSR_MAGIC = 64'h434f424a00000001;
  // One 16-byte replica in each DDR channel: 32 bytes per 1 KiB slot total.
  // Generation is a management version, NOT a generation carried by CXL.mem.
  typedef struct packed {
    logic [30:0] check_bits;
    logic [31:0] generation;
    logic [10:0] upper;
    logic [9:0] lower;
    logic [15:0] host_id;
    logic write_allowed, read_allowed, valid;
    logic [24:0] object_id;
  } object_record_t;
  // Error detection, not authentication: CRC-31 over all 97 policy/version
  // bits. Hardware supplies this field on privileged writes. A corrupt
  // record can never be used merely because its permission bits look valid.
  function automatic logic [30:0] object_crc31(input logic [96:0] data);
    logic [30:0] crc;
    logic feedback;
    crc = 0;
    for(int i=96;i>=0;i--) begin
      feedback=crc[30]^data[i];
      crc={crc[29:0],1'b0};
      if(feedback) crc=crc^31'h04c11db7;
    end
    return crc;
  endfunction
  localparam logic [2:0] OBJ_INIT = 1, OBJ_UPDATE = 2,
                         OBJ_INVALIDATE = 3, OBJ_READ = 4, OBJ_CHECK = 5;
endpackage
