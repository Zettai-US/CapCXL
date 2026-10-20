module footprint_before (
	addr,
	len,
	size,
	burst,
	result
);
	parameter AXI_ADDR_WIDTH = 52;
	parameter AXI_LEN_WIDTH = 10;
	parameter AXI_STRB_WIDTH = 64;
	parameter MC_SINGLE_BEAT = 1;
	parameter PHYS_ADDR_WIDTH = 64;
	input [AXI_ADDR_WIDTH - 1:0] addr;
	input [AXI_LEN_WIDTH - 1:0] len;
	input [2:0] size;
	input [1:0] burst;
	output wire [2 * PHYS_ADDR_WIDTH:0] result;
	function automatic [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] sv2v_cast_3CA8D;
		input reg [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] inp;
		sv2v_cast_3CA8D = inp;
	endfunction
	function automatic signed [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] sv2v_cast_3CA8D_signed;
		input reg signed [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] inp;
		sv2v_cast_3CA8D_signed = inp;
	endfunction
	function automatic signed [2:0] sv2v_cast_3_signed;
		input reg signed [2:0] inp;
		sv2v_cast_3_signed = inp;
	endfunction
	function automatic [(PHYS_ADDR_WIDTH + (PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)) - 1:0] burst_footprint;
		input reg [AXI_ADDR_WIDTH - 1:0] addr;
		input reg [AXI_LEN_WIDTH - 1:0] len;
		input reg [2:0] size;
		input reg [1:0] burst;
		reg [PHYS_ADDR_WIDTH:0] first;
		reg [PHYS_ADDR_WIDTH:0] span;
		reg [PHYS_ADDR_WIDTH:0] limit;
		reg legal;
		begin
			first = sv2v_cast_3CA8D(addr);
			if (((((MC_SINGLE_BEAT && (AXI_STRB_WIDTH > 0)) && (AXI_STRB_WIDTH <= 4096)) && ((AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0)) && (AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH))) && (AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH)) begin
				span = sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH);
				limit = first + span;
				legal = (((len == 0) && (size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH)))) && ((first & sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || (burst == 2'b00));
			end
			else begin
				span = (sv2v_cast_3CA8D(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
				limit = first + span;
				legal = ((((((size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH))) && ((first & sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || ((burst == 2'b00) && (len == 0)))) && (!MC_SINGLE_BEAT || (len == 0))) && (limit > first)) && (limit <= (sv2v_cast_3CA8D_signed(1) << AXI_ADDR_WIDTH))) && ((first >> 12) == ((limit - 1'b1) >> 12));
			end
			burst_footprint[PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)-:((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) >= ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) ? ((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) - ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0)) + 1 : (((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) - (PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1))) + 1)] = first[PHYS_ADDR_WIDTH - 1:0];
			burst_footprint[(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1-:(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)] = (legal ? limit : {(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) * 1 {1'sb0}});
		end
	endfunction
	assign result = burst_footprint(addr, len, size, burst);
endmodule
module footprint_after (
	addr,
	len,
	size,
	burst,
	result
);
	parameter AXI_ADDR_WIDTH = 52;
	parameter AXI_LEN_WIDTH = 10;
	parameter AXI_STRB_WIDTH = 64;
	parameter MC_SINGLE_BEAT = 1;
	parameter PHYS_ADDR_WIDTH = 64;
	input [AXI_ADDR_WIDTH - 1:0] addr;
	input [AXI_LEN_WIDTH - 1:0] len;
	input [2:0] size;
	input [1:0] burst;
	output wire [2 * PHYS_ADDR_WIDTH:0] result;
	function automatic [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] sv2v_cast_3CA8D;
		input reg [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] inp;
		sv2v_cast_3CA8D = inp;
	endfunction
	function automatic signed [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] sv2v_cast_3CA8D_signed;
		input reg signed [((PHYS_ADDR_WIDTH + 0) >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - (PHYS_ADDR_WIDTH + 0)) - 1:0] inp;
		sv2v_cast_3CA8D_signed = inp;
	endfunction
	function automatic signed [2:0] sv2v_cast_3_signed;
		input reg signed [2:0] inp;
		sv2v_cast_3_signed = inp;
	endfunction
	function automatic [(PHYS_ADDR_WIDTH + (PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)) - 1:0] burst_footprint;
		input reg [AXI_ADDR_WIDTH - 1:0] addr;
		input reg [AXI_LEN_WIDTH - 1:0] len;
		input reg [2:0] size;
		input reg [1:0] burst;
		reg [PHYS_ADDR_WIDTH:0] first;
		reg [PHYS_ADDR_WIDTH:0] span;
		reg [PHYS_ADDR_WIDTH:0] limit;
		reg legal;
		begin
			first = sv2v_cast_3CA8D(addr);
			if (((((MC_SINGLE_BEAT && (AXI_STRB_WIDTH > 0)) && (AXI_STRB_WIDTH <= 4096)) && ((AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0)) && (AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH))) && (AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH)) begin
				span = sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH);
				limit = first + span;
				legal = (((len == 0) && (size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH)))) && ((first & sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || (burst == 2'b00));
			end
			else begin
				span = (sv2v_cast_3CA8D(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
				limit = first + span;
				legal = ((((((size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH))) && ((first & sv2v_cast_3CA8D_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || ((burst == 2'b00) && (len == 0)))) && (!MC_SINGLE_BEAT || (len == 0))) && (limit > first)) && (limit <= (sv2v_cast_3CA8D_signed(1) << AXI_ADDR_WIDTH))) && ((first >> 12) == ((limit - 1'b1) >> 12));
			end
			burst_footprint[PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)-:((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) >= ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) ? ((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) - ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0)) + 1 : (((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) - (PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1))) + 1)] = first[PHYS_ADDR_WIDTH - 1:0];
			burst_footprint[(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1-:(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)] = (legal ? limit : {(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) * 1 {1'sb0}});
		end
	endfunction
	localparam [0:0] SPLIT_FOOTPRINT = ((((MC_SINGLE_BEAT && (AXI_STRB_WIDTH > 0)) && (AXI_STRB_WIDTH <= 4096)) && ((AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0)) && (AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH))) && (AXI_ADDR_WIDTH <= PHYS_ADDR_WIDTH);
	localparam signed [31:0] HALF = PHYS_ADDR_WIDTH / 2;
	function automatic [PHYS_ADDR_WIDTH - 1:0] sv2v_cast_8CB3D;
		input reg [PHYS_ADDR_WIDTH - 1:0] inp;
		sv2v_cast_8CB3D = inp;
	endfunction
	function automatic signed [((HALF + 0) >= 0 ? HALF + 1 : 1 - (HALF + 0)) - 1:0] sv2v_cast_04C2A_signed;
		input reg signed [((HALF + 0) >= 0 ? HALF + 1 : 1 - (HALF + 0)) - 1:0] inp;
		sv2v_cast_04C2A_signed = inp;
	endfunction
	function automatic signed [PHYS_ADDR_WIDTH - 1:0] sv2v_cast_8CB3D_signed;
		input reg signed [PHYS_ADDR_WIDTH - 1:0] inp;
		sv2v_cast_8CB3D_signed = inp;
	endfunction
	function automatic [((PHYS_ADDR_WIDTH + (HALF >= 0 ? HALF + 1 : 1 - HALF)) + ((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF))) + 0:0] split_line;
		input reg [AXI_ADDR_WIDTH - 1:0] addr;
		input reg [AXI_LEN_WIDTH - 1:0] len;
		input reg [2:0] size;
		input reg [1:0] burst;
		reg [PHYS_ADDR_WIDTH - 1:0] first;
		begin
			first = sv2v_cast_8CB3D(addr);
			split_line[PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))-:((PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) >= ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)) ? ((PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) - ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1))) + 1 : (((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)) - (PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)))) + 1)] = first;
			split_line[(HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)-:(((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)) >= (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1) ? (((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)) - (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)) + 1 : ((((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1) - ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) + 1)] = {1'b0, first[HALF - 1:0]} + sv2v_cast_04C2A_signed(AXI_STRB_WIDTH);
			split_line[((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0-:((((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0) >= 1 ? ((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0 : 2 - (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))] = {1'b0, first[PHYS_ADDR_WIDTH - 1:HALF]} + 1'b1;
			split_line[0] = (((len == 0) && (size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH)))) && ((first & sv2v_cast_8CB3D_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || (burst == 2'b00));
		end
	endfunction
	function automatic [(PHYS_ADDR_WIDTH + (PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)) - 1:0] finish_line;
		input reg [((PHYS_ADDR_WIDTH + (HALF >= 0 ? HALF + 1 : 1 - HALF)) + ((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF))) + 0:0] part;
		begin
			finish_line[PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)-:((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) >= ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) ? ((PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1)) - ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0)) + 1 : (((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) + 0) - (PHYS_ADDR_WIDTH + ((PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1))) + 1)] = part[PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))-:((PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) >= ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)) ? ((PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) - ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1))) + 1 : (((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)) - (PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)))) + 1)];
			finish_line[(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) - 1-:(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH)] = (!part[0] ? {(PHYS_ADDR_WIDTH >= 0 ? PHYS_ADDR_WIDTH + 1 : 1 - PHYS_ADDR_WIDTH) * 1 {1'sb0}} : {(part[(HALF >= 0 ? ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)) - (HALF - HALF) : (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1) - HALF)] ? part[((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0-:((((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0) >= 1 ? ((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0 : 2 - (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))] : {1'b0, part[(PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) - ((PHYS_ADDR_WIDTH - 1) - (PHYS_ADDR_WIDTH - 1)):(PHYS_ADDR_WIDTH + ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0))) - ((PHYS_ADDR_WIDTH - 1) - HALF)]}), part[(HALF >= 0 ? ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)) - (HALF - (HALF - 1)) : (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1) + (1 - HALF)):(HALF >= 0 ? ((HALF >= 0 ? HALF + 1 : 1 - HALF) + (((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 0)) - HALF : ((PHYS_ADDR_WIDTH - HALF) >= 0 ? (PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (PHYS_ADDR_WIDTH - HALF)) + 1)]});
		end
	endfunction
	assign result = (SPLIT_FOOTPRINT ? finish_line(split_line(addr, len, size, burst)) : burst_footprint(addr, len, size, burst));
endmodule
module miter (
	addr,
	len,
	size,
	burst,
	equivalent
);
	parameter AXI_ADDR_WIDTH = 52;
	parameter AXI_LEN_WIDTH = 10;
	parameter AXI_STRB_WIDTH = 64;
	parameter MC_SINGLE_BEAT = 1;
	input [AXI_ADDR_WIDTH - 1:0] addr;
	input [AXI_LEN_WIDTH - 1:0] len;
	input [2:0] size;
	input [1:0] burst;
	output wire equivalent;
	wire [128:0] before_result;
	wire [128:0] after_result;
	footprint_before #(
		.AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
		.AXI_LEN_WIDTH(AXI_LEN_WIDTH),
		.AXI_STRB_WIDTH(AXI_STRB_WIDTH),
		.MC_SINGLE_BEAT(MC_SINGLE_BEAT)
	) before_dut(
		.addr(addr),
		.len(len),
		.size(size),
		.burst(burst),
		.result(before_result)
	);
	footprint_after #(
		.AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
		.AXI_LEN_WIDTH(AXI_LEN_WIDTH),
		.AXI_STRB_WIDTH(AXI_STRB_WIDTH),
		.MC_SINGLE_BEAT(MC_SINGLE_BEAT)
	) after_dut(
		.addr(addr),
		.len(len),
		.size(size),
		.burst(burst),
		.result(after_result)
	);
	assign equivalent = before_result == after_result;
endmodule