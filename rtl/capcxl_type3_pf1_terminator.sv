module capcxl_type3_pf1_terminator #(
`ifdef CAPCXL_BAR_SCRATCH
  parameter bit SCRATCH_ENABLE = 1'b1
`else
  parameter bit SCRATCH_ENABLE = 1'b0
`endif
) (
  input  logic        clk,
  input  logic        reset_n,
  input  logic [21:0] address,
  input  logic        read,
  input  logic        write,
  input  logic [7:0]  byteenable,
  input  logic [63:0] writedata,
  input  logic        poison,
  output logic [63:0] readdata,
  output logic        readdatavalid,
  output logic        waitrequest
);
  typedef enum logic [1:0] {IDLE, READ_RESPONSE, WRITE_ACK} state_t;
  state_t state;
  logic [63:0] read_value;
  localparam logic [63:0] BAR_ID = 64'h43415043584C0001;
  localparam logic [63:0] SCRATCH_ABI = 64'h5343524154434801;
  logic [63:0] scratch [64];
  logic [63:0] accepted_bytes, accepted_writes;
  logic [63:0] decoded_read, enabled_bytes;
  wire scratch_sel = SCRATCH_ENABLE && address >= 22'h001000 &&
                     address < 22'h001200 && address[2:0] == 3'b0;

  always_comb begin
    enabled_bytes = 0;
    for (int i = 0; i < 8; i++)
      enabled_bytes = enabled_bytes + {63'b0, byteenable[i]};
    decoded_read = 0;
    if (address == 0) decoded_read = BAR_ID;
    if (SCRATCH_ENABLE) begin
      case (address)
        22'h000008: decoded_read = 64'h1;
        22'h000010: decoded_read = SCRATCH_ABI;
        22'h000018: decoded_read = 64'd512;
        22'h000020: decoded_read = accepted_bytes;
        22'h000028: decoded_read = accepted_writes;
        default: if (scratch_sel) decoded_read = scratch[address[8:3]];
      endcase
    end
  end

  // The user-owned configuration extension is empty. BAR2 is a read-only
  // identity aperture by default. Diagnostic-only scratch has no control effects.
  // The IP owns standard configuration registers and PCIe completion framing.
  always_ff @(posedge clk) begin
    if (!reset_n) begin
      state <= IDLE;
      read_value <= 64'b0;
      accepted_bytes <= 0;
      accepted_writes <= 0;
      if (SCRATCH_ENABLE)
        for (int word_index = 0; word_index < 64; word_index++)
          scratch[word_index] <= 0;
    end else if (state != IDLE) begin
      state <= IDLE;
      // Commit only on the actual acceptance edge; reset cancels pending offers.
      if (state == WRITE_ACK && write && scratch_sel && !poison) begin
        for (int byte_index = 0; byte_index < 8; byte_index++)
          if (byteenable[byte_index])
            scratch[address[8:3]][byte_index*8 +: 8] <= writedata[byte_index*8 +: 8];
        accepted_bytes <= accepted_bytes + enabled_bytes;
        accepted_writes <= accepted_writes + 1;
      end
    end else if (write) begin
      state <= WRITE_ACK;
    end else if (read) begin
      state <= READ_RESPONSE;
      for (int byte_index = 0; byte_index < 8; byte_index++)
        read_value[byte_index*8 +: 8] <= byteenable[byte_index] ?
            decoded_read[byte_index*8 +: 8] : 8'b0;
    end
  end

  assign readdata = read_value;
  assign readdatavalid = reset_n && state == READ_RESPONSE;
  assign waitrequest = !reset_n || state == IDLE;
endmodule
