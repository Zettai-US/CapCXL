module footprint_before #(
      parameter AXI_ADDR_WIDTH=52, AXI_LEN_WIDTH=10, AXI_STRB_WIDTH=64,
      parameter MC_SINGLE_BEAT=1, PHYS_ADDR_WIDTH=64
    ) (input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_LEN_WIDTH-1:0] len,
       input [2:0] size, input [1:0] burst, output [2*PHYS_ADDR_WIDTH:0] result);
    typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base;
    logic [PHYS_ADDR_WIDTH:0]   limit;
  } footprint_t;
    function automatic footprint_t burst_footprint(
    input logic [AXI_ADDR_WIDTH-1:0] addr,
    input logic [AXI_LEN_WIDTH-1:0] len,
    input logic [2:0] size,
    input logic [1:0] burst
  );
    logic [PHYS_ADDR_WIDTH:0] first, span, limit;
    logic legal;
    first = (PHYS_ADDR_WIDTH+1)'(addr);
    if (MC_SINGLE_BEAT && AXI_STRB_WIDTH > 0 && AXI_STRB_WIDTH <= 4096 &&
        (AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0 &&
        AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH) && AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH) begin
      // One aligned power-of-two cache line cannot cross a 4 KiB page or
      // overflow the address space. Keep the extended exclusive end: the last
      // cache line may end exactly at 2**AXI_ADDR_WIDTH. Reject other lengths
      // directly, without putting burst arithmetic in the board's input path.
      span = (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (len == 0) && (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || burst == 2'b00);
    end else begin
      span = ((PHYS_ADDR_WIDTH+1)'(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || (burst == 2'b00 && len == 0)) &&
              (!MC_SINGLE_BEAT || len == 0) &&
              (limit > first) &&
              (limit <= ((PHYS_ADDR_WIDTH+1)'(1) << AXI_ADDR_WIDTH)) &&
              ((first >> 12) == ((limit - 1'b1) >> 12));
    end
    burst_footprint.base = first[PHYS_ADDR_WIDTH-1:0];
    burst_footprint.limit = legal ? limit : '0;
  endfunction
    
    assign result = burst_footprint(addr, len, size, burst);
    endmodule
    module footprint_after #(
      parameter AXI_ADDR_WIDTH=52, AXI_LEN_WIDTH=10, AXI_STRB_WIDTH=64,
      parameter MC_SINGLE_BEAT=1, PHYS_ADDR_WIDTH=64
    ) (input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_LEN_WIDTH-1:0] len,
       input [2:0] size, input [1:0] burst, output [2*PHYS_ADDR_WIDTH:0] result);
    typedef struct packed {
    logic [PHYS_ADDR_WIDTH-1:0] base;
    logic [PHYS_ADDR_WIDTH:0]   limit;
  } footprint_t;
    function automatic footprint_t burst_footprint(
    input logic [AXI_ADDR_WIDTH-1:0] addr,
    input logic [AXI_LEN_WIDTH-1:0] len,
    input logic [2:0] size,
    input logic [1:0] burst
  );
    logic [PHYS_ADDR_WIDTH:0] first, span, limit;
    logic legal;
    first = (PHYS_ADDR_WIDTH+1)'(addr);
    if (MC_SINGLE_BEAT && AXI_STRB_WIDTH > 0 && AXI_STRB_WIDTH <= 4096 &&
        (AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0 &&
        AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH) && AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH) begin
      // One aligned power-of-two cache line cannot cross a 4 KiB page or
      // overflow the address space. Keep the extended exclusive end: the last
      // cache line may end exactly at 2**AXI_ADDR_WIDTH. Reject other lengths
      // directly, without putting burst arithmetic in the board's input path.
      span = (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (len == 0) && (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || burst == 2'b00);
    end else begin
      span = ((PHYS_ADDR_WIDTH+1)'(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
      limit = first + span;
      legal = (size == 3'($clog2(AXI_STRB_WIDTH))) &&
              ((first & (PHYS_ADDR_WIDTH+1)'(AXI_STRB_WIDTH - 1)) == 0) &&
              (burst == 2'b01 || (burst == 2'b00 && len == 0)) &&
              (!MC_SINGLE_BEAT || len == 0) &&
              (limit > first) &&
              (limit <= ((PHYS_ADDR_WIDTH+1)'(1) << AXI_ADDR_WIDTH)) &&
              ((first >> 12) == ((limit - 1'b1) >> 12));
    end
    burst_footprint.base = first[PHYS_ADDR_WIDTH-1:0];
    burst_footprint.limit = legal ? limit : '0;
  endfunction
    localparam bit SPLIT_FOOTPRINT = MC_SINGLE_BEAT && AXI_STRB_WIDTH > 0 &&
    AXI_STRB_WIDTH <= 4096 && (AXI_STRB_WIDTH & (AXI_STRB_WIDTH-1)) == 0 &&
    AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH) && AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH;
localparam int HALF = PHYS_ADDR_WIDTH/2;
typedef struct packed {
      logic [PHYS_ADDR_WIDTH-1:0] base;
      logic [HALF:0] low_sum;
      logic [PHYS_ADDR_WIDTH-HALF:0] high_increment;
      logic legal;
    } split_t;
function automatic split_t split_line(
      input logic [AXI_ADDR_WIDTH-1:0] addr,
      input logic [AXI_LEN_WIDTH-1:0] len,
      input logic [2:0] size,
      input logic [1:0] burst
    );
      logic [PHYS_ADDR_WIDTH-1:0] first;
      first = PHYS_ADDR_WIDTH'(addr);
      split_line.base = first;
      split_line.low_sum = {1'b0,first[HALF-1:0]} + (HALF+1)'(AXI_STRB_WIDTH);
      split_line.high_increment = {1'b0,first[PHYS_ADDR_WIDTH-1:HALF]} + 1'b1;
      split_line.legal = len == 0 && size == 3'($clog2(AXI_STRB_WIDTH)) &&
        (first & PHYS_ADDR_WIDTH'(AXI_STRB_WIDTH-1)) == 0 &&
        (burst == 2'b01 || burst == 2'b00);
    endfunction
function automatic footprint_t finish_line(input split_t part);
      finish_line.base = part.base;
      finish_line.limit = !part.legal ? '0 : {
        part.low_sum[HALF] ? part.high_increment : {1'b0,part.base[PHYS_ADDR_WIDTH-1:HALF]},
        part.low_sum[HALF-1:0]};
    endfunction
    assign result = SPLIT_FOOTPRINT ? finish_line(split_line(addr, len, size, burst)) : burst_footprint(addr, len, size, burst);
    endmodule
    module miter #(
      parameter AXI_ADDR_WIDTH=52, AXI_LEN_WIDTH=10, AXI_STRB_WIDTH=64,
      parameter MC_SINGLE_BEAT=1
    ) (input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_LEN_WIDTH-1:0] len,
       input [2:0] size, input [1:0] burst, output equivalent);
    wire [128:0] before_result, after_result;
    footprint_before #(AXI_ADDR_WIDTH,AXI_LEN_WIDTH,AXI_STRB_WIDTH,MC_SINGLE_BEAT)
      before_dut (addr,len,size,burst,before_result);
    footprint_after #(AXI_ADDR_WIDTH,AXI_LEN_WIDTH,AXI_STRB_WIDTH,MC_SINGLE_BEAT)
      after_dut (addr,len,size,burst,after_result);
    assign equivalent = before_result == after_result;
    endmodule
    