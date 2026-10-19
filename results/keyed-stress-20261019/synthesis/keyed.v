module capcxl_cheri_check (
	clk,
	rst_n,
	req_valid,
	req_ready,
	req_addr,
	req_bytes,
	req_access,
	cap_tag,
	cap_sealed,
	cap_base,
	cap_top,
	cap_perms,
	cap_epoch,
	current_epoch,
	rsp_valid,
	rsp_ready,
	rsp_addr,
	rsp_fault,
	rsp_reason
);
	reg _sv2v_0;
	input wire clk;
	input wire rst_n;
	input wire req_valid;
	output wire req_ready;
	input wire [63:0] req_addr;
	input wire [31:0] req_bytes;
	input wire [2:0] req_access;
	input wire cap_tag;
	input wire cap_sealed;
	input wire [63:0] cap_base;
	input wire [64:0] cap_top;
	input wire [2:0] cap_perms;
	input wire [31:0] cap_epoch;
	input wire [31:0] current_epoch;
	output reg rsp_valid;
	input wire rsp_ready;
	output reg [63:0] rsp_addr;
	output reg rsp_fault;
	output reg [3:0] rsp_reason;
	localparam [3:0] OK = 4'd0;
	localparam [3:0] TAG = 4'd1;
	localparam [3:0] SEALED = 4'd2;
	localparam [3:0] REVOKED = 4'd3;
	localparam [3:0] PERMISSION = 4'd4;
	localparam [3:0] BOUNDS = 4'd5;
	localparam [64:0] ADDRESS_LIMIT = 65'b10000000000000000000000000000000000000000000000000000000000000000;
	reg [64:0] access_end;
	reg [3:0] reason;
	always @(*) begin
		if (_sv2v_0)
			;
		access_end = {1'b0, req_addr} + {33'b000000000000000000000000000000000, req_bytes};
		reason = OK;
		if (!cap_tag)
			reason = TAG;
		else if (cap_sealed)
			reason = SEALED;
		else if (cap_epoch != current_epoch)
			reason = REVOKED;
		else if ((req_access == 0) || ((req_access & cap_perms) != req_access))
			reason = PERMISSION;
		else if ((((((req_bytes == 0) || (cap_top > ADDRESS_LIMIT)) || ({1'b0, cap_base} >= cap_top)) || (req_addr < cap_base)) || (access_end > cap_top)) || (access_end > ADDRESS_LIMIT))
			reason = BOUNDS;
	end
	assign req_ready = !rsp_valid || rsp_ready;
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			rsp_valid <= 1'b0;
			rsp_addr <= 1'sb0;
			rsp_fault <= 1'b0;
			rsp_reason <= OK;
		end
		else if (req_ready) begin
			rsp_valid <= req_valid;
			if (req_valid) begin
				rsp_addr <= (reason == OK ? req_addr : 64'b0000000000000000000000000000000000000000000000000000000000000000);
				rsp_fault <= reason != OK;
				rsp_reason <= reason;
			end
		end
	initial _sv2v_0 = 0;
endmodule
module capcxl_keyed_host (
	clk,
	rst_n,
	freeze,
	fence_ack,
	idle,
	fault,
	cfg_valid,
	cfg_ready,
	cfg_domain,
	cfg_epoch,
	domain,
	epoch,
	cpu_valid,
	cpu_ready,
	cpu_id,
	cpu_va,
	cpu_key,
	cpu_write,
	cpu_lam_u57,
	cpu_wdata,
	cpu_rsp_valid,
	cpu_rsp_ready,
	cpu_rsp_id,
	cpu_status,
	cpu_rdata,
	xlate_valid,
	xlate_ready,
	xlate_va,
	xlate_id,
	xlate_write,
	xlate_rsp_valid,
	xlate_rsp_ready,
	xlate_rsp_id,
	xlate_pa,
	xlate_error,
	tx_valid,
	tx_ready,
	tx_header,
	tx_data,
	rx_valid,
	rx_ready,
	rx_header,
	rx_data,
	rx_status
);
	parameter signed [31:0] TIMEOUT_CYCLES = 65536;
	input wire clk;
	input wire rst_n;
	input wire freeze;
	output wire fence_ack;
	output wire idle;
	output reg fault;
	input wire cfg_valid;
	output wire cfg_ready;
	input wire [63:0] cfg_domain;
	input wire [63:0] cfg_epoch;
	output reg [63:0] domain;
	output reg [63:0] epoch;
	input wire cpu_valid;
	output wire cpu_ready;
	input wire [15:0] cpu_id;
	input wire [63:0] cpu_va;
	input wire [127:0] cpu_key;
	input wire cpu_write;
	input wire cpu_lam_u57;
	input wire [511:0] cpu_wdata;
	output wire cpu_rsp_valid;
	input wire cpu_rsp_ready;
	output reg [15:0] cpu_rsp_id;
	output reg [2:0] cpu_status;
	output reg [511:0] cpu_rdata;
	output wire xlate_valid;
	input wire xlate_ready;
	output wire [63:0] xlate_va;
	output wire [63:0] xlate_id;
	output wire xlate_write;
	input wire xlate_rsp_valid;
	output wire xlate_rsp_ready;
	input wire [63:0] xlate_rsp_id;
	input wire [63:0] xlate_pa;
	input wire xlate_error;
	output wire tx_valid;
	input wire tx_ready;
	output wire [511:0] tx_header;
	output wire [511:0] tx_data;
	input wire rx_valid;
	output wire rx_ready;
	input wire [511:0] rx_header;
	input wire [511:0] rx_data;
	input wire [2:0] rx_status;
	reg [2:0] state;
	reg [391:0] request_q;
	reg [63:0] next_txn;
	reg [63:0] va_q;
	reg [511:0] data_q;
	reg [$clog2(TIMEOUT_CYCLES + 1) - 1:0] timer;
	wire [63:0] masked_va;
	reg drain_xlate;
	reg drain_tx;
	assign masked_va = (cpu_lam_u57 ? cpu_va & 64'h81ffffffffffffff : cpu_va);
	assign idle = state == 3'd0;
	assign fence_ack = (freeze && idle) && !fault;
	assign cfg_ready = (freeze && idle) && !fault;
	assign cpu_ready = (((((rst_n && idle) && !freeze) && !fault) && (domain != 0)) && (epoch != 0)) && !cfg_valid;
	assign cpu_rsp_valid = state == 3'd5;
	assign xlate_valid = (state == 3'd1) || drain_xlate;
	assign xlate_va = va_q;
	assign xlate_id = request_q[263-:64];
	localparam [7:0] capcxl_key_transport_pkg_CKT_WRITE = 3;
	assign xlate_write = request_q[7-:8] == capcxl_key_transport_pkg_CKT_WRITE;
	assign xlate_rsp_ready = (state == 3'd2) || fault;
	assign tx_valid = (state == 3'd3) || drain_tx;
	localparam [31:0] capcxl_key_transport_pkg_CKT_MAGIC = 32'h31544b43;
	function automatic [511:0] capcxl_key_transport_pkg_ckt_encode;
		input reg [391:0] r;
		reg [511:0] h;
		begin
			h = 0;
			h[31:0] = capcxl_key_transport_pkg_CKT_MAGIC;
			h[39:32] = r[7-:8];
			h[63:48] = 16'd64;
			h[127:64] = r[263-:64];
			h[191:128] = r[327-:64];
			h[319:192] = r[199-:128];
			h[383:320] = r[71-:64];
			h[447:384] = r[391-:64];
			capcxl_key_transport_pkg_ckt_encode = h;
		end
	endfunction
	assign tx_header = capcxl_key_transport_pkg_ckt_encode(request_q);
	assign tx_data = data_q;
	assign rx_ready = (state == 3'd4) || fault;
	localparam [2:0] capcxl_key_transport_pkg_CKT_PROTOCOL = 2;
	task automatic fail_closed;
		begin
			fault <= 1;
			cpu_status <= capcxl_key_transport_pkg_CKT_PROTOCOL;
			cpu_rdata <= 0;
			state <= 3'd5;
			if ((state == 3'd1) && !xlate_ready)
				drain_xlate <= 1;
			if ((state == 3'd3) && !tx_ready)
				drain_tx <= 1;
		end
	endtask
	localparam [2:0] capcxl_key_transport_pkg_CKT_BACKEND = 3;
	localparam [2:0] capcxl_key_transport_pkg_CKT_DENIED = 1;
	localparam [2:0] capcxl_key_transport_pkg_CKT_OK = 0;
	localparam [7:0] capcxl_key_transport_pkg_CKT_READ = 1;
	function automatic signed [$clog2(TIMEOUT_CYCLES + 1) - 1:0] sv2v_cast_590F0_signed;
		input reg signed [$clog2(TIMEOUT_CYCLES + 1) - 1:0] inp;
		sv2v_cast_590F0_signed = inp;
	endfunction
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			state <= 3'd0;
			fault <= 0;
			domain <= 0;
			epoch <= 0;
			request_q <= 1'sb0;
			next_txn <= 1;
			va_q <= 0;
			data_q <= 0;
			timer <= 0;
			drain_xlate <= 0;
			drain_tx <= 0;
			cpu_rsp_id <= 0;
			cpu_status <= capcxl_key_transport_pkg_CKT_OK;
			cpu_rdata <= 0;
		end
		else begin
			if (drain_xlate && xlate_ready)
				drain_xlate <= 0;
			if (drain_tx && tx_ready)
				drain_tx <= 0;
			if (cfg_valid && cfg_ready) begin
				if (((cfg_domain != 0) && (cfg_epoch != 0)) && ((domain == 0) || ((cfg_domain == domain) && (cfg_epoch >= epoch)))) begin
					domain <= cfg_domain;
					epoch <= cfg_epoch;
				end
				else
					fault <= 1;
			end
			if ((state != 3'd0) && (state != 3'd5)) begin
				if (timer == sv2v_cast_590F0_signed(TIMEOUT_CYCLES - 1))
					fail_closed;
				else
					timer <= timer + 1'b1;
			end
			if (((state == 3'd0) || (state == 3'd5)) || (timer != sv2v_cast_590F0_signed(TIMEOUT_CYCLES - 1)))
				case (state)
					3'd0: begin
						timer <= 0;
						if (cpu_valid && cpu_ready) begin
							cpu_rsp_id <= cpu_id;
							cpu_rdata <= 0;
							cpu_status <= capcxl_key_transport_pkg_CKT_OK;
							request_q[391-:64] <= domain;
							request_q[327-:64] <= epoch;
							request_q[263-:64] <= next_txn;
							request_q[199-:128] <= cpu_key;
							request_q[71-:64] <= 0;
							request_q[7-:8] <= (cpu_write ? capcxl_key_transport_pkg_CKT_WRITE : capcxl_key_transport_pkg_CKT_READ);
							data_q <= (cpu_write ? cpu_wdata : 512'b0);
							va_q <= masked_va;
							if (next_txn == 64'hffffffffffffffff)
								fail_closed;
							else begin
								next_txn <= next_txn + 1'b1;
								if (((cpu_key == 0) || (masked_va[63:56] != 0)) || (masked_va[5:0] != 0)) begin
									cpu_status <= capcxl_key_transport_pkg_CKT_DENIED;
									state <= 3'd5;
								end
								else
									state <= 3'd1;
							end
						end
					end
					3'd1:
						if (xlate_ready) begin
							timer <= 0;
							state <= 3'd2;
						end
					3'd2:
						if (xlate_rsp_valid) begin
							timer <= 0;
							if (xlate_rsp_id != request_q[263-:64])
								fail_closed;
							else if ((xlate_error || (xlate_pa[63:52] != 0)) || (xlate_pa[5:0] != 0)) begin
								cpu_status <= capcxl_key_transport_pkg_CKT_DENIED;
								state <= 3'd5;
							end
							else begin
								request_q[71-:64] <= xlate_pa;
								state <= 3'd3;
							end
						end
					3'd3:
						if (tx_ready) begin
							timer <= 0;
							state <= 3'd4;
						end
					3'd4:
						if (rx_valid) begin
							timer <= 0;
							if ((rx_header != tx_header) || (rx_status > capcxl_key_transport_pkg_CKT_BACKEND))
								fail_closed;
							else begin
								cpu_status <= rx_status;
								cpu_rdata <= ((rx_status == capcxl_key_transport_pkg_CKT_OK) && (request_q[7-:8] == capcxl_key_transport_pkg_CKT_READ) ? rx_data : 512'b0);
								state <= 3'd5;
							end
						end
					3'd5:
						if (cpu_rsp_ready)
							state <= 3'd0;
					default:
						fail_closed;
				endcase
		end
endmodule
module capcxl_keyed_endpoint (
	clk,
	rst_n,
	quiesced,
	cfg_valid,
	cfg_ready,
	cfg_done,
	cfg_error,
	cfg_command,
	cfg_domain,
	cfg_base,
	cfg_extent,
	cfg_key,
	cfg_rights,
	domain,
	epoch,
	idle,
	fault,
	req_valid,
	req_ready,
	req_channel,
	req_header,
	req_data,
	rsp_valid,
	rsp_ready,
	rsp_channel,
	rsp_header,
	rsp_data,
	rsp_status,
	mem_valid,
	mem_ready,
	mem_address,
	mem_write,
	mem_wdata,
	mem_rsp_valid,
	mem_rsp_ready,
	mem_rdata,
	mem_error
);
	reg _sv2v_0;
	parameter signed [31:0] GRANTS = 16;
	parameter signed [31:0] HOSTS = 2;
	parameter signed [31:0] TIMEOUT_CYCLES = 65536;
	parameter signed [31:0] HW = $clog2(HOSTS);
	input wire clk;
	input wire rst_n;
	input wire quiesced;
	input wire cfg_valid;
	output wire cfg_ready;
	output reg cfg_done;
	output reg cfg_error;
	input wire [1:0] cfg_command;
	input wire [63:0] cfg_domain;
	input wire [63:0] cfg_base;
	input wire [63:0] cfg_extent;
	input wire [127:0] cfg_key;
	input wire [1:0] cfg_rights;
	output reg [63:0] domain;
	output reg [63:0] epoch;
	output wire idle;
	output reg fault;
	input wire req_valid;
	output wire req_ready;
	input wire [HW - 1:0] req_channel;
	input wire [511:0] req_header;
	input wire [511:0] req_data;
	output wire rsp_valid;
	input wire rsp_ready;
	output reg [HW - 1:0] rsp_channel;
	output reg [511:0] rsp_header;
	output reg [511:0] rsp_data;
	output reg [2:0] rsp_status;
	output wire mem_valid;
	input wire mem_ready;
	output wire [63:0] mem_address;
	output wire mem_write;
	output wire [511:0] mem_wdata;
	input wire mem_rsp_valid;
	output wire mem_rsp_ready;
	input wire [511:0] mem_rdata;
	input wire mem_error;
	reg [2:0] state;
	reg [GRANTS - 1:0] used;
	reg [GRANTS - 1:0] live;
	reg [127:0] keys [0:GRANTS - 1];
	reg [63:0] bases [0:GRANTS - 1];
	reg [63:0] extents [0:GRANTS - 1];
	reg [1:0] rights [0:GRANTS - 1];
	reg [63:0] last_txn [0:HOSTS - 1];
	wire [391:0] incoming;
	reg [391:0] request_q;
	reg [511:0] data_q;
	reg signed [31:0] match_index;
	reg signed [31:0] free_index;
	reg signed [31:0] cfg_index;
	reg seen_key;
	wire check_ready;
	wire check_rsp;
	wire check_fault;
	wire [3:0] check_reason;
	wire [63:0] checked_address;
	reg [$clog2(TIMEOUT_CYCLES + 1) - 1:0] timer;
	wire [64:0] cfg_top;
	reg drain_mem;
	function automatic [391:0] capcxl_key_transport_pkg_ckt_decode;
		input reg [511:0] h;
		reg [391:0] r;
		begin
			r[7-:8] = h[39:32];
			r[263-:64] = h[127:64];
			r[327-:64] = h[191:128];
			r[199-:128] = h[319:192];
			r[71-:64] = h[383:320];
			r[391-:64] = h[447:384];
			capcxl_key_transport_pkg_ckt_decode = r;
		end
	endfunction
	assign incoming = capcxl_key_transport_pkg_ckt_decode(req_header);
	assign cfg_top = {1'b0, cfg_base} + {1'b0, cfg_extent};
	always @(*) begin
		if (_sv2v_0)
			;
		match_index = -1;
		free_index = -1;
		cfg_index = -1;
		seen_key = 0;
		begin : sv2v_autoblock_1
			reg signed [31:0] i;
			for (i = 0; i < GRANTS; i = i + 1)
				begin
					if (live[i] && (keys[i] == request_q[199-:128]))
						match_index = i;
					if (!used[i] && (free_index == -1))
						free_index = i;
					if (used[i] && (keys[i] == cfg_key)) begin
						seen_key = 1;
						if (live[i])
							cfg_index = i;
					end
				end
		end
	end
	assign idle = state == 3'd0;
	assign cfg_ready = ((rst_n && quiesced) && idle) && !fault;
	assign req_ready = (((rst_n && idle) && !cfg_valid) && !fault) && (domain != 0);
	assign rsp_valid = state == 3'd5;
	assign mem_valid = (state == 3'd3) || drain_mem;
	assign mem_address = request_q[71-:64];
	localparam [7:0] capcxl_key_transport_pkg_CKT_WRITE = 3;
	assign mem_write = request_q[7-:8] == capcxl_key_transport_pkg_CKT_WRITE;
	assign mem_wdata = data_q;
	assign mem_rsp_ready = (state == 3'd4) || fault;
	localparam [7:0] capcxl_key_transport_pkg_CKT_READ = 1;
	capcxl_cheri_check u_checker(
		.clk(clk),
		.rst_n(rst_n),
		.req_valid(state == 3'd1),
		.req_ready(check_ready),
		.req_addr(request_q[71-:64]),
		.req_bytes(32'd64),
		.req_access((request_q[7-:8] == capcxl_key_transport_pkg_CKT_READ ? 3'b001 : 3'b010)),
		.cap_tag(match_index >= 0),
		.cap_sealed(1'b0),
		.cap_base((match_index >= 0 ? bases[match_index] : 64'b0000000000000000000000000000000000000000000000000000000000000000)),
		.cap_top((match_index >= 0 ? {1'b0, bases[match_index]} + {1'b0, extents[match_index]} : 65'b00000000000000000000000000000000000000000000000000000000000000000)),
		.cap_perms((match_index >= 0 ? {1'b0, rights[match_index]} : 3'b000)),
		.cap_epoch(request_q[295:264]),
		.current_epoch(epoch[31:0]),
		.rsp_valid(check_rsp),
		.rsp_ready((state == 3'd2) || fault),
		.rsp_addr(checked_address),
		.rsp_fault(check_fault),
		.rsp_reason(check_reason)
	);
	localparam [2:0] capcxl_key_transport_pkg_CKT_PROTOCOL = 2;
	task automatic lock_fault;
		begin
			fault <= 1;
			rsp_status <= capcxl_key_transport_pkg_CKT_PROTOCOL;
			rsp_data <= 0;
			state <= 3'd5;
			if ((state == 3'd3) && !mem_ready)
				drain_mem <= 1;
		end
	endtask
	localparam [2:0] capcxl_key_transport_pkg_CKT_BACKEND = 3;
	localparam [2:0] capcxl_key_transport_pkg_CKT_DENIED = 1;
	localparam [1:0] capcxl_key_transport_pkg_CKT_INIT = 0;
	localparam [1:0] capcxl_key_transport_pkg_CKT_MINT = 1;
	localparam [2:0] capcxl_key_transport_pkg_CKT_OK = 0;
	localparam [1:0] capcxl_key_transport_pkg_CKT_REVOKE = 2;
	localparam [31:0] capcxl_key_transport_pkg_CKT_MAGIC = 32'h31544b43;
	function automatic capcxl_key_transport_pkg_ckt_well_formed;
		input reg [511:0] h;
		reg [391:0] r;
		begin
			r = capcxl_key_transport_pkg_ckt_decode(h);
			capcxl_key_transport_pkg_ckt_well_formed = ((((((((((h[31:0] == capcxl_key_transport_pkg_CKT_MAGIC) && (h[47:40] == 0)) && (h[63:48] == 64)) && (h[511:448] == 0)) && (r[263-:64] != 0)) && (r[327-:64] != 0)) && (r[391-:64] != 0)) && (r[199-:128] != 0)) && (r[71:60] == 0)) && (r[13:8] == 0)) && ((r[7-:8] == capcxl_key_transport_pkg_CKT_READ) || (r[7-:8] == capcxl_key_transport_pkg_CKT_WRITE));
		end
	endfunction
	function automatic signed [$clog2(TIMEOUT_CYCLES + 1) - 1:0] sv2v_cast_590F0_signed;
		input reg signed [$clog2(TIMEOUT_CYCLES + 1) - 1:0] inp;
		sv2v_cast_590F0_signed = inp;
	endfunction
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			state <= 3'd0;
			used <= 0;
			live <= 0;
			domain <= 0;
			epoch <= 0;
			fault <= 0;
			cfg_done <= 0;
			cfg_error <= 0;
			request_q <= 1'sb0;
			data_q <= 0;
			timer <= 0;
			drain_mem <= 0;
			rsp_channel <= 0;
			rsp_header <= 0;
			rsp_data <= 0;
			rsp_status <= capcxl_key_transport_pkg_CKT_OK;
			begin : sv2v_autoblock_2
				reg signed [31:0] i;
				for (i = 0; i < HOSTS; i = i + 1)
					last_txn[i] <= 0;
			end
			begin : sv2v_autoblock_3
				reg signed [31:0] i;
				for (i = 0; i < GRANTS; i = i + 1)
					begin
						keys[i] <= 0;
						bases[i] <= 0;
						extents[i] <= 0;
						rights[i] <= 0;
					end
			end
		end
		else begin
			if (drain_mem && mem_ready)
				drain_mem <= 0;
			cfg_done <= 0;
			if (cfg_valid && cfg_ready) begin
				cfg_done <= 1;
				cfg_error <= 1;
				case (cfg_command)
					capcxl_key_transport_pkg_CKT_INIT:
						if ((domain == 0) && (cfg_domain != 0)) begin
							domain <= cfg_domain;
							epoch <= 1;
							cfg_error <= 0;
						end
					capcxl_key_transport_pkg_CKT_MINT:
						if ((((((((((domain != 0) && (cfg_key != 0)) && !seen_key) && (free_index >= 0)) && (cfg_rights != 0)) && (cfg_extent != 0)) && (cfg_base[5:0] == 0)) && (cfg_extent[5:0] == 0)) && (cfg_base[63:52] == 0)) && (cfg_top <= 65'h00010000000000000)) begin
							used[free_index] <= 1;
							live[free_index] <= 1;
							keys[free_index] <= cfg_key;
							bases[free_index] <= cfg_base;
							extents[free_index] <= cfg_extent;
							rights[free_index] <= cfg_rights;
							cfg_error <= 0;
						end
					capcxl_key_transport_pkg_CKT_REVOKE:
						if ((domain != 0) && (cfg_index >= 0)) begin
							if (epoch == 64'hffffffffffffffff)
								fault <= 1;
							else begin
								live[cfg_index] <= 0;
								epoch <= epoch + 1'b1;
								cfg_error <= 0;
							end
						end
					default: cfg_error <= 1;
				endcase
			end
			if ((state != 3'd0) && (state != 3'd5)) begin
				if (timer == sv2v_cast_590F0_signed(TIMEOUT_CYCLES - 1))
					lock_fault;
				else
					timer <= timer + 1'b1;
			end
			if (((state == 3'd0) || (state == 3'd5)) || (timer != sv2v_cast_590F0_signed(TIMEOUT_CYCLES - 1)))
				case (state)
					3'd0: begin
						timer <= 0;
						if (req_valid && req_ready) begin
							request_q <= incoming;
							data_q <= req_data;
							rsp_header <= req_header;
							rsp_channel <= req_channel;
							rsp_data <= 0;
							rsp_status <= capcxl_key_transport_pkg_CKT_PROTOCOL;
							state <= 3'd5;
							if (((((capcxl_key_transport_pkg_ckt_well_formed(req_header) && (sv2v_cast_32_signed(req_channel) < HOSTS)) && (incoming[391-:64] == domain)) && (incoming[327-:64] == epoch)) && (incoming[263-:64] > last_txn[req_channel])) && ((incoming[7-:8] == capcxl_key_transport_pkg_CKT_WRITE) || (req_data == 0))) begin
								last_txn[req_channel] <= incoming[263-:64];
								state <= 3'd1;
							end
						end
					end
					3'd1:
						if (check_ready)
							state <= 3'd2;
					3'd2:
						if (check_rsp) begin
							timer <= 0;
							if (check_fault) begin
								rsp_status <= capcxl_key_transport_pkg_CKT_DENIED;
								state <= 3'd5;
							end
							else if (checked_address != request_q[71-:64])
								lock_fault;
							else
								state <= 3'd3;
						end
					3'd3:
						if (mem_ready) begin
							timer <= 0;
							state <= 3'd4;
						end
					3'd4:
						if (mem_rsp_valid) begin
							rsp_status <= (mem_error ? capcxl_key_transport_pkg_CKT_BACKEND : capcxl_key_transport_pkg_CKT_OK);
							rsp_data <= (!mem_error && (request_q[7-:8] == capcxl_key_transport_pkg_CKT_READ) ? mem_rdata : 512'b0);
							state <= 3'd5;
						end
					3'd5:
						if (rsp_ready)
							state <= 3'd0;
					default:
						lock_fault;
				endcase
		end
	initial _sv2v_0 = 0;
endmodule
module capcxl_keyed_transport (
	clk,
	rst_n,
	freeze,
	backend_fault,
	quiesced,
	fault,
	cfg_valid,
	cfg_ready,
	cfg_done,
	cfg_error,
	cfg_command,
	cfg_domain,
	cfg_base,
	cfg_extent,
	cfg_key,
	cfg_rights,
	domain,
	epoch,
	cpu_valid,
	cpu_ready,
	cpu_id,
	cpu_va,
	cpu_key,
	cpu_write,
	cpu_lam_u57,
	cpu_wdata,
	cpu_rsp_valid,
	cpu_rsp_ready,
	cpu_rsp_id,
	cpu_status,
	cpu_rdata,
	xlate_valid,
	xlate_ready,
	xlate_va,
	xlate_id,
	xlate_write,
	xlate_rsp_valid,
	xlate_rsp_ready,
	xlate_rsp_id,
	xlate_pa,
	xlate_error,
	mem_valid,
	mem_ready,
	mem_address,
	mem_write,
	mem_wdata,
	mem_rsp_valid,
	mem_rsp_ready,
	mem_rdata,
	mem_error
);
	reg _sv2v_0;
	parameter signed [31:0] GRANTS = 16;
	parameter signed [31:0] TIMEOUT_CYCLES = 65536;
	input wire clk;
	input wire rst_n;
	input wire freeze;
	input wire backend_fault;
	output wire quiesced;
	output wire fault;
	input wire cfg_valid;
	output wire cfg_ready;
	output wire cfg_done;
	output wire cfg_error;
	input wire [1:0] cfg_command;
	input wire [63:0] cfg_domain;
	input wire [63:0] cfg_base;
	input wire [63:0] cfg_extent;
	input wire [127:0] cfg_key;
	input wire [1:0] cfg_rights;
	output wire [63:0] domain;
	output wire [63:0] epoch;
	input wire [1:0] cpu_valid;
	output wire [1:0] cpu_ready;
	input wire [31:0] cpu_id;
	input wire [127:0] cpu_va;
	input wire [255:0] cpu_key;
	input wire [1:0] cpu_write;
	input wire [1:0] cpu_lam_u57;
	input wire [1023:0] cpu_wdata;
	output wire [1:0] cpu_rsp_valid;
	input wire [1:0] cpu_rsp_ready;
	output wire [31:0] cpu_rsp_id;
	output wire [5:0] cpu_status;
	output wire [1023:0] cpu_rdata;
	output wire [1:0] xlate_valid;
	input wire [1:0] xlate_ready;
	output wire [127:0] xlate_va;
	output wire [127:0] xlate_id;
	output wire [1:0] xlate_write;
	input wire [1:0] xlate_rsp_valid;
	output wire [1:0] xlate_rsp_ready;
	input wire [127:0] xlate_rsp_id;
	input wire [127:0] xlate_pa;
	input wire [1:0] xlate_error;
	output wire mem_valid;
	input wire mem_ready;
	output wire [63:0] mem_address;
	output wire mem_write;
	output wire [511:0] mem_wdata;
	input wire mem_rsp_valid;
	output wire mem_rsp_ready;
	input wire [511:0] mem_rdata;
	input wire mem_error;
	wire [1:0] host_ack;
	wire [1:0] host_idle;
	wire [1:0] host_fault;
	wire [1:0] host_cfg_ready;
	wire [1:0] sync_epoch;
	wire [127:0] host_domain;
	wire [127:0] host_epoch;
	wire [1:0] tx_valid;
	reg [1:0] tx_ready;
	reg [1:0] rx_valid;
	wire [1:0] rx_ready;
	wire [1023:0] tx_header;
	wire [1023:0] tx_data;
	wire dev_req_ready;
	wire dev_rsp_valid;
	reg dev_rsp_ready;
	wire dev_rsp_channel;
	wire [511:0] dev_rsp_header;
	wire [511:0] dev_rsp_data;
	wire [2:0] dev_rsp_status;
	wire dev_idle;
	wire dev_fault;
	wire dev_cfg_ready;
	reg selected;
	reg selection_valid;
	reg next_host;
	assign fault = (|host_fault || dev_fault) || backend_fault;
	assign quiesced = ((((freeze && &host_ack) && dev_idle) && !selection_valid) && !(|sync_epoch)) && !fault;
	assign cfg_ready = dev_cfg_ready && quiesced;
	genvar _gv_h_1;
	generate
		for (_gv_h_1 = 0; _gv_h_1 < 2; _gv_h_1 = _gv_h_1 + 1) begin : hosts
			localparam h = _gv_h_1;
			assign sync_epoch[h] = (host_domain[h * 64+:64] != domain) || (host_epoch[h * 64+:64] != epoch);
			capcxl_keyed_host #(.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) host(
				.clk(clk),
				.rst_n(rst_n),
				.freeze((freeze || sync_epoch[h]) || fault),
				.fence_ack(host_ack[h]),
				.idle(host_idle[h]),
				.fault(host_fault[h]),
				.cfg_valid(sync_epoch[h] && (domain != 0)),
				.cfg_ready(host_cfg_ready[h]),
				.cfg_domain(domain),
				.cfg_epoch(epoch),
				.domain(host_domain[h * 64+:64]),
				.epoch(host_epoch[h * 64+:64]),
				.cpu_valid(cpu_valid[h]),
				.cpu_ready(cpu_ready[h]),
				.cpu_id(cpu_id[h * 16+:16]),
				.cpu_va(cpu_va[h * 64+:64]),
				.cpu_key(cpu_key[h * 128+:128]),
				.cpu_write(cpu_write[h]),
				.cpu_lam_u57(cpu_lam_u57[h]),
				.cpu_wdata(cpu_wdata[h * 512+:512]),
				.cpu_rsp_valid(cpu_rsp_valid[h]),
				.cpu_rsp_ready(cpu_rsp_ready[h]),
				.cpu_rsp_id(cpu_rsp_id[h * 16+:16]),
				.cpu_status(cpu_status[h * 3+:3]),
				.cpu_rdata(cpu_rdata[h * 512+:512]),
				.xlate_valid(xlate_valid[h]),
				.xlate_ready(xlate_ready[h]),
				.xlate_va(xlate_va[h * 64+:64]),
				.xlate_id(xlate_id[h * 64+:64]),
				.xlate_write(xlate_write[h]),
				.xlate_rsp_valid(xlate_rsp_valid[h]),
				.xlate_rsp_ready(xlate_rsp_ready[h]),
				.xlate_rsp_id(xlate_rsp_id[h * 64+:64]),
				.xlate_pa(xlate_pa[h * 64+:64]),
				.xlate_error(xlate_error[h]),
				.tx_valid(tx_valid[h]),
				.tx_ready(tx_ready[h]),
				.tx_header(tx_header[h * 512+:512]),
				.tx_data(tx_data[h * 512+:512]),
				.rx_valid(rx_valid[h]),
				.rx_ready(rx_ready[h]),
				.rx_header(dev_rsp_header),
				.rx_data(dev_rsp_data),
				.rx_status(dev_rsp_status)
			);
		end
	endgenerate
	always @(*) begin
		if (_sv2v_0)
			;
		tx_ready = 0;
		rx_valid = 0;
		if (selection_valid)
			tx_ready[selected] = dev_req_ready;
		if (dev_rsp_valid)
			rx_valid[dev_rsp_channel] = 1;
		dev_rsp_ready = rx_ready[dev_rsp_channel];
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			selected <= 0;
			selection_valid <= 0;
			next_host <= 0;
		end
		else if (selection_valid) begin
			if (tx_valid[selected] && dev_req_ready) begin
				selection_valid <= 0;
				next_host <= !selected;
			end
		end
		else if (tx_valid[next_host]) begin
			selected <= next_host;
			selection_valid <= 1;
		end
		else if (tx_valid[!next_host]) begin
			selected <= !next_host;
			selection_valid <= 1;
		end
	capcxl_keyed_endpoint #(
		.GRANTS(GRANTS),
		.TIMEOUT_CYCLES(TIMEOUT_CYCLES)
	) endpoint(
		.clk(clk),
		.rst_n(rst_n),
		.quiesced(quiesced),
		.cfg_valid(cfg_valid && quiesced),
		.cfg_ready(dev_cfg_ready),
		.cfg_done(cfg_done),
		.cfg_error(cfg_error),
		.cfg_command(cfg_command),
		.cfg_domain(cfg_domain),
		.cfg_base(cfg_base),
		.cfg_extent(cfg_extent),
		.cfg_key(cfg_key),
		.cfg_rights(cfg_rights),
		.domain(domain),
		.epoch(epoch),
		.idle(dev_idle),
		.fault(dev_fault),
		.req_valid(selection_valid && tx_valid[selected]),
		.req_ready(dev_req_ready),
		.req_channel(selected),
		.req_header(tx_header[selected * 512+:512]),
		.req_data(tx_data[selected * 512+:512]),
		.rsp_valid(dev_rsp_valid),
		.rsp_ready(dev_rsp_ready),
		.rsp_channel(dev_rsp_channel),
		.rsp_header(dev_rsp_header),
		.rsp_data(dev_rsp_data),
		.rsp_status(dev_rsp_status),
		.mem_valid(mem_valid),
		.mem_ready(mem_ready),
		.mem_address(mem_address),
		.mem_write(mem_write),
		.mem_wdata(mem_wdata),
		.mem_rsp_valid(mem_rsp_valid),
		.mem_rsp_ready(mem_rsp_ready),
		.mem_rdata(mem_rdata),
		.mem_error(mem_error)
	);
	initial _sv2v_0 = 0;
endmodule
