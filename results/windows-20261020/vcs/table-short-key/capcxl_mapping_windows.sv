`timescale 1ns/1ps
// Trusted-kernel native CXL transport. PA[34:31] selects a provisioned grant;
// PA[30:0] is its cursor. Full keys arrive through privileged MMIO, NOT LAM.
// User PTEs are the authority boundary. UC mappings and kernel TLB shootdown
// are required before revoke/slot reuse; this does not protect against an OS
// that forges PTEs or accesses arbitrary physical addresses.
module capcxl_mapping_windows #(
  parameter logic [63:0] PAYLOAD_BYTES = capcxl_object_pkg::OBJECT_PAYLOAD_BYTES
)(
  input logic clk, rst_n, quiesced,
  input logic [7:0] address,
  input logic read, write,
  input logic [63:0] writedata,
  input logic [7:0] byteenable,
  output logic [63:0] readdata,
  output logic readdatavalid,
  input logic [1:0] req_valid, req_write,
  output logic [1:0] req_ready,
  input logic [1:0][51:0] req_address,
  output logic [1:0] rsp_valid, rsp_allow,
  input logic [1:0] rsp_ready,
  output logic [1:0][51:0] rsp_address,
  output logic idle
);
  // 16 address windows of at most 2 GiB within the existing 32 GiB HDM.
  // Window slots consume address space, not duplicate DDR storage.
  localparam logic [63:0] MAGIC = 64'h43415057494e0001;
  logic [15:0] live;
  logic [127:0] keys [16];
  logic [51:0] backing [16];
  logic [31:0] extent [16];
  logic [1:0] rights [16];
  logic [63:0] generation [16];
  logic [3:0] slot;
  logic [127:0] key_arg;
  logic [63:0] base_arg, size_arg;
  logic [1:0] rights_arg;
  logic error_q;
  logic [63:0] sequence_q;
  wire [64:0] proposed_end = {1'b0,base_arg}+{1'b0,size_arg};
  wire mint_legal = !live[slot] && key_arg != 0 && size_arg != 0 &&
    size_arg <= 64'h80000000 && base_arg[11:0] == 0 && size_arg[11:0] == 0 &&
    proposed_end <= {1'b0,PAYLOAD_BYTES} && proposed_end > {1'b0,base_arg} &&
    rights_arg != 0 && generation[slot] != 64'hffffffffffffffff;
  logic duplicate_key;
  always_comb begin
    duplicate_key = 0;
    for (int i=0;i<16;i++) duplicate_key |= live[i] && keys[i] == key_arg;
  end
  logic [1:0] busy;
  assign idle = !(|busy);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      live <= 0; slot <= 0; key_arg <= 0; base_arg <= 0; size_arg <= 0;
      rights_arg <= 0; error_q <= 0; sequence_q <= 0;
      readdatavalid <= 0; readdata <= 0;
      for (int i=0;i<16;i++) generation[i] <= 0;
    end else begin
      readdatavalid <= read;
      if (read) begin
        readdata <= 0;
        case (address)
          8'h00: readdata <= MAGIC;
          8'h08: readdata <= {45'b0,live,quiesced,idle,error_q};
          8'h10: readdata <= {60'b0,slot};
          8'h18: readdata <= key_arg[63:0];
          8'h20: readdata <= key_arg[127:64];
          8'h28: readdata <= base_arg;
          8'h30: readdata <= size_arg;
          8'h38: readdata <= {62'b0,rights_arg};
          8'h48: readdata <= sequence_q;
          8'h50: readdata <= generation[slot];
          8'h58: readdata <= live[slot] ? {12'b0,backing[slot]} : 64'b0;
          8'h60: readdata <= live[slot] ? {32'b0,extent[slot]} : 64'b0;
          8'h68: readdata <= live[slot] ? {62'b0,rights[slot]} : 64'b0;
          8'h70: readdata <= 64'h0010001f00001000; // 16 slots, shift 31, 4 KiB granule
          8'h78: readdata <= PAYLOAD_BYTES;
          default: ;
        endcase
      end
      if (write) begin
        // No command or argument may race an admitted lookup.
        if (!quiesced || !idle || byteenable != 8'hff) error_q <= 1;
        else case (address)
          8'h10: if (writedata < 16) slot <= writedata[3:0]; else error_q <= 1;
          8'h18: key_arg[63:0] <= writedata;
          8'h20: key_arg[127:64] <= writedata;
          8'h28: base_arg <= writedata;
          8'h30: size_arg <= writedata;
          8'h38: if (writedata > 0 && writedata < 4) rights_arg <= writedata[1:0]; else error_q <= 1;
          8'h40: begin
            sequence_q <= sequence_q + 1;
            if (writedata == 4) begin
              // Explicitly begin a fresh management transaction. An invalid
              // argument cannot silently mint using a previous argument.
              key_arg <= 0; base_arg <= 0; size_arg <= 0; rights_arg <= 0; error_q <= 0;
            end else if (error_q) error_q <= 1;
            else case (writedata)
              1: if (mint_legal && !duplicate_key) begin
                live[slot] <= 1; keys[slot] <= key_arg;
                backing[slot] <= base_arg[51:0]; extent[slot] <= size_arg[31:0];
                rights[slot] <= rights_arg; generation[slot] <= generation[slot]+1;
              end else error_q <= 1;
              // Full-key match prevents a stale management handle from
              // revoking a different grant after the slot was reused.
              2: if (live[slot] && keys[slot] == key_arg) live[slot] <= 0;
                 else error_q <= 1;
              3: if (!live[slot] || keys[slot][63:0] != key_arg[63:0]) error_q <= 1;
              default: error_q <= 1;
            endcase
          end
          default: error_q <= 1;
        endcase
      end
    end
  end

  for (genvar c=0;c<2;c++) begin : g_query
    typedef enum logic [1:0] {IDLE, CHECK, WAIT_CHECK, RESPONSE} state_t;
    state_t state;
    logic [30:0] cursor_q;
    logic [31:0] extent_q;
    logic [51:0] base_q;
    logic [1:0] rights_q;
    logic valid_q, write_q;
    logic check_ready, check_valid, check_fault;
    logic [51:0] translated_q;
    assign busy[c] = state != IDLE;
    assign req_ready[c] = rst_n && state == IDLE && !write;
    assign rsp_valid[c] = state == RESPONSE;
    assign rsp_address[c] = translated_q;
    capcxl_cheri_check u_bounds (
      .clk, .rst_n, .req_valid(state == CHECK), .req_ready(check_ready),
      .req_addr({33'b0,cursor_q}), .req_bytes(32'd64),
      .req_access(write_q ? 3'b010 : 3'b001),
      .cap_base(64'b0), .cap_top({33'b0,extent_q}),
      .cap_epoch(32'b0), .current_epoch(32'b0), .cap_perms({1'b0,rights_q}),
      .cap_tag(valid_q), .cap_sealed(1'b0),
      .rsp_valid(check_valid), .rsp_ready(state == WAIT_CHECK),
      .rsp_addr(), .rsp_fault(check_fault), .rsp_reason());
    always_ff @(posedge clk) begin
      if (req_valid[c] && req_ready[c]) begin
        cursor_q <= req_address[c][30:0];
        extent_q <= extent[req_address[c][34:31]];
        base_q <= backing[req_address[c][34:31]];
        rights_q <= rights[req_address[c][34:31]];
        valid_q <= live[req_address[c][34:31]] && req_address[c][51:35] == 0 &&
                   req_address[c][5:0] == 0;
        write_q <= req_write[c];
      end
      translated_q <= base_q + {21'b0,cursor_q};
    end
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin state <= IDLE; rsp_allow[c] <= 0; end
      else case (state)
        IDLE: if (req_valid[c] && req_ready[c]) state <= CHECK;
        CHECK: if (check_ready) state <= WAIT_CHECK;
        WAIT_CHECK: if (check_valid) begin rsp_allow[c] <= !check_fault; state <= RESPONSE; end
        RESPONSE: if (rsp_ready[c]) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
endmodule
