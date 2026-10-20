module capcxl_access_control (
	clk,
	rst_n,
	mem_req_valid,
	mem_req_addr,
	mem_req_end,
	mem_req_host_id,
	mem_req_type,
	mem_req_data,
	mem_req_ready,
	mem_out_valid,
	mem_out_addr,
	mem_out_type,
	mem_out_data,
	mem_out_ready,
	access_violation,
	violation_host_id,
	violation_addr,
	cfg_address,
	cfg_read,
	cfg_write,
	cfg_writedata,
	cfg_readdata,
	cfg_readdatavalid,
	cfg_waitrequest,
	violation_irq
);
	reg _sv2v_0;
	parameter [0:0] PIPELINE_COMPARE = 1'b0;
	parameter [0:0] PIPELINE_CFG_READ = 1'b0;
	parameter signed [31:0] LOOKUP_CACHE_ENTRIES = 0;
	input wire clk;
	input wire rst_n;
	input wire mem_req_valid;
	localparam signed [31:0] capcxl_pkg_PHYS_ADDR_WIDTH = 64;
	input wire [63:0] mem_req_addr;
	input wire [capcxl_pkg_PHYS_ADDR_WIDTH:0] mem_req_end;
	input wire [15:0] mem_req_host_id;
	input wire [2:0] mem_req_type;
	input wire [63:0] mem_req_data;
	output wire mem_req_ready;
	output wire mem_out_valid;
	output wire [63:0] mem_out_addr;
	output wire [2:0] mem_out_type;
	output wire [63:0] mem_out_data;
	input wire mem_out_ready;
	output wire access_violation;
	output wire [15:0] violation_host_id;
	output wire [63:0] violation_addr;
	input wire [15:0] cfg_address;
	input wire cfg_read;
	input wire cfg_write;
	input wire [63:0] cfg_writedata;
	output wire [63:0] cfg_readdata;
	output reg cfg_readdatavalid;
	output wire cfg_waitrequest;
	output wire violation_irq;
	localparam signed [31:0] capcxl_pkg_SAT_TABLE_DEPTH = 256;
	reg [15:0] sat_host_id [0:255];
	reg [15:0] sat_group_id [0:255];
	reg [63:0] sat_dcd_region_base [0:255];
	reg [63:0] sat_dcd_region_size [0:255];
	reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] sat_dcd_region_limit [0:255];
	reg [2:0] sat_permissions [0:255];
	reg sat_valid [0:255];
	localparam signed [31:0] SAT_BANK_SIZE = 16;
	localparam signed [31:0] SAT_BANK_COUNT = capcxl_pkg_SAT_TABLE_DEPTH / SAT_BANK_SIZE;
	reg [255:0] match_q;
	reg [255:0] allow_q;
	reg [SAT_BANK_COUNT - 1:0] bank_hit_q;
	reg [SAT_BANK_COUNT - 1:0] bank_allow_q;
	reg compare_valid_q;
	reg partial_valid_q;
	reg bank_valid_q;
	reg result_valid_q;
	reg result_hit_q;
	reg result_allow_q;
	reg [63:0] req_addr_q;
	reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] req_end_q;
	reg [15:0] req_host_id_q;
	reg [2:0] req_type_q;
	reg [63:0] req_data_q;
	localparam signed [31:0] COMPARE_HALF = 32;
	reg [7:0] partial_q [0:255];
	reg request_hi_gt_q;
	reg request_hi_eq_q;
	reg request_lo_gt_q;
	reg request_end_in_space_q;
	reg [255:0] partial_match;
	wire partial_range_valid = request_end_in_space_q && (request_hi_gt_q || (request_hi_eq_q && request_lo_gt_q));
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] i;
			for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
				partial_match[i] = ((partial_q[i][1] && partial_range_valid) && (partial_q[i][7] || (partial_q[i][6] && partial_q[i][5]))) && (partial_q[i][4] || (partial_q[i][3] && partial_q[i][2]));
		end
	end
	wire result_allowed = result_hit_q && result_allow_q;
	localparam [capcxl_pkg_PHYS_ADDR_WIDTH:0] ADDRESS_SPACE_END = {1'b1, {capcxl_pkg_PHYS_ADDR_WIDTH {1'b0}}};
	wire request_range_valid = (mem_req_end > {1'b0, mem_req_addr}) && (mem_req_end <= ADDRESS_SPACE_END);
	wire result_consumed = result_valid_q && (!result_allowed || mem_out_ready);
	assign mem_req_ready = ((!partial_valid_q && !compare_valid_q) && !bank_valid_q) && !result_valid_q;
	wire lookup_cache_hit;
	generate
		if (LOOKUP_CACHE_ENTRIES > 0) begin : g_lookup_cache
			localparam signed [31:0] INDEX_W = (LOOKUP_CACHE_ENTRIES > 1 ? $clog2(LOOKUP_CACHE_ENTRIES) : 1);
			initial assert ((LOOKUP_CACHE_ENTRIES <= 64) && ((LOOKUP_CACHE_ENTRIES & (LOOKUP_CACHE_ENTRIES - 1)) == 0)) ;
			(* ramstyle = "logic" *) reg [147:0] keys [0:LOOKUP_CACHE_ENTRIES - 1];
			reg [LOOKUP_CACHE_ENTRIES - 1:0] valid_q;
			wire [INDEX_W - 1:0] query_index = (LOOKUP_CACHE_ENTRIES == 1 ? {INDEX_W * 1 {1'sb0}} : mem_req_addr[6+:INDEX_W]);
			wire [INDEX_W - 1:0] fill_index = (LOOKUP_CACHE_ENTRIES == 1 ? {INDEX_W * 1 {1'sb0}} : req_addr_q[6+:INDEX_W]);
			reg [3:0] cfg_pending_q;
			wire changing_policy = cfg_write || |cfg_pending_q;
			reg fill_allowed_q;
			assign lookup_cache_hit = (!changing_policy && valid_q[query_index]) && (keys[query_index] == {mem_req_addr, mem_req_end, mem_req_host_id, mem_req_type});
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					valid_q <= 1'sb0;
					cfg_pending_q <= 1'sb0;
					fill_allowed_q <= 1'b0;
				end
				else begin
					cfg_pending_q <= {cfg_pending_q[2:0], cfg_write};
					if (mem_req_valid && mem_req_ready)
						fill_allowed_q <= !changing_policy;
					if (changing_policy) begin
						valid_q <= 1'sb0;
						fill_allowed_q <= 1'b0;
					end
					else if ((result_consumed && result_allowed) && fill_allowed_q) begin
						keys[fill_index] <= {req_addr_q, req_end_q, req_host_id_q, req_type_q};
						valid_q[fill_index] <= 1'b1;
					end
				end
		end
		else begin : g_no_lookup_cache
			assign lookup_cache_hit = 1'b0;
		end
	endgenerate
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			compare_valid_q <= 1'b0;
			partial_valid_q <= 1'b0;
			bank_valid_q <= 1'b0;
			result_valid_q <= 1'b0;
		end
		else begin
			partial_valid_q <= 1'b0;
			compare_valid_q <= partial_valid_q;
			bank_valid_q <= compare_valid_q;
			if (result_consumed)
				result_valid_q <= 1'b0;
			if (bank_valid_q)
				result_valid_q <= 1'b1;
			if (mem_req_valid && mem_req_ready) begin
				if (lookup_cache_hit)
					result_valid_q <= 1'b1;
				else if (PIPELINE_COMPARE)
					partial_valid_q <= 1'b1;
				else
					compare_valid_q <= 1'b1;
			end
		end
	always @(posedge clk) begin
		begin : sv2v_autoblock_2
			reg signed [31:0] bank;
			for (bank = 0; bank < SAT_BANK_COUNT; bank = bank + 1)
				begin
					bank_hit_q[bank] <= |match_q[bank * SAT_BANK_SIZE+:SAT_BANK_SIZE];
					bank_allow_q[bank] <= |allow_q[bank * SAT_BANK_SIZE+:SAT_BANK_SIZE];
				end
		end
		if (bank_valid_q) begin
			result_hit_q <= |bank_hit_q;
			result_allow_q <= |bank_allow_q;
		end
		if (mem_req_valid && mem_req_ready) begin
			if (lookup_cache_hit) begin
				result_hit_q <= 1'b1;
				result_allow_q <= 1'b1;
			end
			req_addr_q <= mem_req_addr;
			req_end_q <= mem_req_end;
			req_host_id_q <= mem_req_host_id;
			req_type_q <= mem_req_type;
			req_data_q <= mem_req_data;
		end
	end
	generate
		if (PIPELINE_COMPARE) begin : g_pipelined_compare
			always @(posedge clk) begin
				request_hi_gt_q <= mem_req_end[capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF] > {1'b0, mem_req_addr[63:COMPARE_HALF]};
				request_hi_eq_q <= mem_req_end[capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF] == {1'b0, mem_req_addr[63:COMPARE_HALF]};
				request_lo_gt_q <= mem_req_end[31:0] > mem_req_addr[31:0];
				request_end_in_space_q <= mem_req_end <= ADDRESS_SPACE_END;
				begin : sv2v_autoblock_3
					reg signed [31:0] i;
					for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
						begin
							partial_q[i][7] <= mem_req_addr[63:COMPARE_HALF] > sat_dcd_region_base[i][63:COMPARE_HALF];
							partial_q[i][6] <= mem_req_addr[63:COMPARE_HALF] == sat_dcd_region_base[i][63:COMPARE_HALF];
							partial_q[i][5] <= mem_req_addr[31:0] >= sat_dcd_region_base[i][31:0];
							partial_q[i][4] <= mem_req_end[capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF] < sat_dcd_region_limit[i][capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF];
							partial_q[i][3] <= mem_req_end[capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF] == sat_dcd_region_limit[i][capcxl_pkg_PHYS_ADDR_WIDTH:COMPARE_HALF];
							partial_q[i][2] <= mem_req_end[31:0] <= sat_dcd_region_limit[i][31:0];
							partial_q[i][1] <= (sat_valid[i] && ((sat_host_id[i] == mem_req_host_id) || (sat_host_id[i] == 16'hffff))) && (sat_dcd_region_limit[i] <= ADDRESS_SPACE_END);
							partial_q[i][0] <= (mem_req_type != 3'b000) && ((mem_req_type & sat_permissions[i]) == mem_req_type);
						end
				end
				begin : sv2v_autoblock_4
					reg signed [31:0] i;
					for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
						begin
							match_q[i] <= partial_match[i];
							allow_q[i] <= partial_match[i] && partial_q[i][0];
						end
				end
			end
		end
		else begin : g_direct_compare
			always @(posedge clk)
				if (mem_req_valid && mem_req_ready) begin : sv2v_autoblock_5
					reg signed [31:0] i;
					for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
						begin
							match_q[i] <= ((((sat_valid[i] && request_range_valid) && ((sat_host_id[i] == mem_req_host_id) || (sat_host_id[i] == 16'hffff))) && (mem_req_addr >= sat_dcd_region_base[i])) && (mem_req_end <= sat_dcd_region_limit[i])) && (sat_dcd_region_limit[i] <= ADDRESS_SPACE_END);
							allow_q[i] <= ((((((sat_valid[i] && request_range_valid) && ((sat_host_id[i] == mem_req_host_id) || (sat_host_id[i] == 16'hffff))) && (mem_req_addr >= sat_dcd_region_base[i])) && (mem_req_end <= sat_dcd_region_limit[i])) && (sat_dcd_region_limit[i] <= ADDRESS_SPACE_END)) && (mem_req_type != 3'b000)) && ((mem_req_type & sat_permissions[i]) == mem_req_type);
						end
				end
		end
	endgenerate
	assign mem_out_valid = result_valid_q && result_allowed;
	assign mem_out_addr = req_addr_q;
	assign mem_out_type = req_type_q;
	assign mem_out_data = req_data_q;
	assign access_violation = result_valid_q && !result_allowed;
	assign violation_host_id = req_host_id_q;
	assign violation_addr = req_addr_q;
	assign violation_irq = access_violation;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *) reg [255:0] cfg_meta_we_q;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *) reg [255:0] cfg_base_we_q;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *) reg [255:0] cfg_size_we_q;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *) reg [255:0] cfg_limit_base_we_q;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32; -name DONT_MERGE_REGISTER ON" *) reg [255:0] cfg_limit_size_we_q;
	assign cfg_waitrequest = 1'b0;
	localparam signed [31:0] CFG_READ_BANK_SIZE = 4;
	localparam signed [31:0] CFG_READ_BANK_COUNT = capcxl_pkg_SAT_TABLE_DEPTH / CFG_READ_BANK_SIZE;
	localparam signed [31:0] CFG_GROUP_COUNT = 4;
	localparam signed [31:0] CFG_BANKS_PER_GROUP = CFG_READ_BANK_COUNT / CFG_GROUP_COUNT;
	(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [15:0] cfg_local_address [0:CFG_READ_BANK_COUNT - 1];
	(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [63:0] cfg_local_data [0:CFG_READ_BANK_COUNT - 1];
	reg [CFG_READ_BANK_COUNT - 1:0] cfg_local_read;
	reg [CFG_READ_BANK_COUNT - 1:0] cfg_local_write;
	wire [CFG_READ_BANK_COUNT - 1:0] cfg_enable_reset_n;
	wire [CFG_READ_BANK_COUNT - 1:0] cfg_valid_reset_n;
	(* altera_attribute = "-name DONT_MERGE_REGISTER ON" *) reg [63:0] cfg_writedata_q [0:CFG_READ_BANK_COUNT - 1];
	generate
		if (PIPELINE_CFG_READ) begin : g_cfg_distribution
			(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [15:0] address_q [0:3];
			(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [63:0] data_q [0:3];
			(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [3:0] read_q;
			(* altera_attribute = "-name DONT_MERGE_REGISTER ON; -name ALLOW_REGISTER_RETIMING OFF" *) reg [3:0] write_q;
			(* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *) reg [3:0] group_reset_n;
			(* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *) reg [CFG_READ_BANK_COUNT - 1:0] bank_reset_n;
			always @(posedge clk) begin
				begin : sv2v_autoblock_6
					reg signed [31:0] group_index;
					for (group_index = 0; group_index < CFG_GROUP_COUNT; group_index = group_index + 1)
						begin
							address_q[group_index] <= cfg_address;
							data_q[group_index] <= cfg_writedata;
						end
				end
				begin : sv2v_autoblock_7
					reg signed [31:0] bank;
					for (bank = 0; bank < CFG_READ_BANK_COUNT; bank = bank + 1)
						begin
							cfg_local_address[bank] <= address_q[bank / CFG_BANKS_PER_GROUP];
							cfg_local_data[bank] <= data_q[bank / CFG_BANKS_PER_GROUP];
						end
				end
			end
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					read_q <= 1'sb0;
					write_q <= 1'sb0;
					group_reset_n <= 1'sb0;
				end
				else begin
					read_q <= {CFG_GROUP_COUNT {cfg_read}};
					write_q <= {CFG_GROUP_COUNT {cfg_write}};
					group_reset_n <= 1'sb1;
				end
			genvar _gv_bank_1;
			for (_gv_bank_1 = 0; _gv_bank_1 < CFG_READ_BANK_COUNT; _gv_bank_1 = _gv_bank_1 + 1) begin : g_bank
				localparam bank = _gv_bank_1;
				wire group_run_n = group_reset_n[bank / CFG_BANKS_PER_GROUP];
				always @(posedge clk or negedge group_run_n)
					if (!group_run_n) begin
						bank_reset_n[bank] <= 1'b0;
						cfg_local_read[bank] <= 1'b0;
						cfg_local_write[bank] <= 1'b0;
					end
					else begin
						bank_reset_n[bank] <= 1'b1;
						cfg_local_read[bank] <= read_q[bank / CFG_BANKS_PER_GROUP];
						cfg_local_write[bank] <= write_q[bank / CFG_BANKS_PER_GROUP];
					end
			end
			assign cfg_enable_reset_n = bank_reset_n;
			assign cfg_valid_reset_n = bank_reset_n;
		end
		else begin : g_cfg_direct
			(* altera_attribute = "-name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON" *) reg [CFG_READ_BANK_COUNT - 1:0] bank_reset_n;
			always @(posedge clk or negedge rst_n)
				if (!rst_n)
					bank_reset_n <= 1'sb0;
				else
					bank_reset_n <= 1'sb1;
			genvar _gv_bank_2;
			for (_gv_bank_2 = 0; _gv_bank_2 < CFG_READ_BANK_COUNT; _gv_bank_2 = _gv_bank_2 + 1) begin : g_bank
				localparam bank = _gv_bank_2;
				wire [16:1] sv2v_tmp_625AF;
				assign sv2v_tmp_625AF = cfg_address;
				always @(*) cfg_local_address[bank] = sv2v_tmp_625AF;
				wire [64:1] sv2v_tmp_32E13;
				assign sv2v_tmp_32E13 = cfg_writedata;
				always @(*) cfg_local_data[bank] = sv2v_tmp_32E13;
				wire [1:1] sv2v_tmp_25E25;
				assign sv2v_tmp_25E25 = cfg_read;
				always @(*) cfg_local_read[bank] = sv2v_tmp_25E25;
				wire [1:1] sv2v_tmp_6A64B;
				assign sv2v_tmp_6A64B = cfg_write;
				always @(*) cfg_local_write[bank] = sv2v_tmp_6A64B;
			end
			assign cfg_enable_reset_n = {CFG_READ_BANK_COUNT {rst_n}};
			assign cfg_valid_reset_n = bank_reset_n;
		end
	endgenerate
	reg [255:0] cfg_read_select;
	reg [255:0] cfg_read_meta_select;
	reg [255:0] cfg_read_base_select;
	reg [255:0] cfg_read_size_select;
	reg [63:0] cfg_read_bank_meta_d [0:CFG_READ_BANK_COUNT - 1];
	reg [63:0] cfg_read_bank_base_d [0:CFG_READ_BANK_COUNT - 1];
	reg [63:0] cfg_read_bank_size_d [0:CFG_READ_BANK_COUNT - 1];
	reg [63:0] cfg_read_bank_d [0:CFG_READ_BANK_COUNT - 1];
	reg [63:0] cfg_read_bank_q [0:CFG_READ_BANK_COUNT - 1];
	reg [CFG_READ_BANK_COUNT - 1:0] cfg_read_bank_select_d;
	reg [CFG_READ_BANK_COUNT - 1:0] cfg_read_bank_select_q;
	localparam signed [31:0] CFG_READ_GROUP_SIZE = 4;
	localparam signed [31:0] CFG_READ_GROUP_COUNT = CFG_READ_BANK_COUNT / CFG_READ_GROUP_SIZE;
	reg [63:0] cfg_read_group_d [0:CFG_READ_GROUP_COUNT - 1];
	reg [63:0] cfg_read_group_q [0:CFG_READ_GROUP_COUNT - 1];
	reg cfg_read_group_valid_q;
	localparam signed [31:0] CFG_READ_ROOT_SIZE = 4;
	localparam signed [31:0] CFG_READ_ROOT_COUNT = CFG_READ_GROUP_COUNT / CFG_READ_ROOT_SIZE;
	reg [63:0] cfg_read_root_d [0:CFG_READ_ROOT_COUNT - 1];
	reg [63:0] cfg_read_root_q [0:CFG_READ_ROOT_COUNT - 1];
	reg cfg_read_root_valid_q;
	reg [63:0] cfg_read_result;
	reg [63:0] cfg_readdata_q;
	reg cfg_read_bank_valid_q;
	function automatic signed [1:0] sv2v_cast_2_signed;
		input reg signed [1:0] inp;
		sv2v_cast_2_signed = inp;
	endfunction
	function automatic signed [10:0] sv2v_cast_11_signed;
		input reg signed [10:0] inp;
		sv2v_cast_11_signed = inp;
	endfunction
	function automatic signed [8:0] sv2v_cast_9_signed;
		input reg signed [8:0] inp;
		sv2v_cast_9_signed = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_8
			reg signed [31:0] i;
			for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
				begin
					cfg_read_select[i] = (PIPELINE_CFG_READ ? cfg_local_address[i / CFG_READ_BANK_SIZE][6:5] == sv2v_cast_2_signed(i % CFG_READ_BANK_SIZE) : cfg_local_address[i / CFG_READ_BANK_SIZE][15:5] == (11'h080 + sv2v_cast_11_signed(i)));
					cfg_read_meta_select[i] = cfg_read_select[i] && (cfg_local_address[i / CFG_READ_BANK_SIZE][4:3] == 2'd0);
					cfg_read_base_select[i] = cfg_read_select[i] && (cfg_local_address[i / CFG_READ_BANK_SIZE][4:3] == 2'd1);
					cfg_read_size_select[i] = cfg_read_select[i] && (cfg_local_address[i / CFG_READ_BANK_SIZE][4:3] == 2'd2);
				end
		end
		begin : sv2v_autoblock_9
			reg signed [31:0] bank;
			for (bank = 0; bank < CFG_READ_BANK_COUNT; bank = bank + 1)
				begin
					cfg_read_bank_select_d[bank] = cfg_local_address[bank][15:7] == (9'h020 + sv2v_cast_9_signed(bank));
					cfg_read_bank_meta_d[bank] = 1'sb0;
					cfg_read_bank_base_d[bank] = 1'sb0;
					cfg_read_bank_size_d[bank] = 1'sb0;
					begin : sv2v_autoblock_10
						reg signed [31:0] slot;
						for (slot = 0; slot < CFG_READ_BANK_SIZE; slot = slot + 1)
							begin
								cfg_read_bank_meta_d[bank] = cfg_read_bank_meta_d[bank] | ({64 {cfg_read_meta_select[(bank * CFG_READ_BANK_SIZE) + slot]}} & {sat_host_id[(bank * CFG_READ_BANK_SIZE) + slot], sat_group_id[(bank * CFG_READ_BANK_SIZE) + slot], sat_permissions[(bank * CFG_READ_BANK_SIZE) + slot], sat_valid[(bank * CFG_READ_BANK_SIZE) + slot], 28'b0000000000000000000000000000});
								cfg_read_bank_base_d[bank] = cfg_read_bank_base_d[bank] | ({64 {cfg_read_base_select[(bank * CFG_READ_BANK_SIZE) + slot]}} & sat_dcd_region_base[(bank * CFG_READ_BANK_SIZE) + slot]);
								cfg_read_bank_size_d[bank] = cfg_read_bank_size_d[bank] | ({64 {cfg_read_size_select[(bank * CFG_READ_BANK_SIZE) + slot]}} & sat_dcd_region_size[(bank * CFG_READ_BANK_SIZE) + slot]);
							end
					end
					cfg_read_bank_d[bank] = (cfg_read_bank_meta_d[bank] | cfg_read_bank_base_d[bank]) | cfg_read_bank_size_d[bank];
				end
		end
		begin : sv2v_autoblock_11
			reg signed [31:0] group_index;
			for (group_index = 0; group_index < CFG_READ_GROUP_COUNT; group_index = group_index + 1)
				begin
					cfg_read_group_d[group_index] = 1'sb0;
					begin : sv2v_autoblock_12
						reg signed [31:0] bank;
						for (bank = 0; bank < CFG_READ_GROUP_SIZE; bank = bank + 1)
							cfg_read_group_d[group_index] = cfg_read_group_d[group_index] | (cfg_read_bank_q[(group_index * CFG_READ_GROUP_SIZE) + bank] & {64 {cfg_read_bank_select_q[(group_index * CFG_READ_GROUP_SIZE) + bank]}});
					end
				end
		end
		begin : sv2v_autoblock_13
			reg signed [31:0] root;
			for (root = 0; root < CFG_READ_ROOT_COUNT; root = root + 1)
				begin
					cfg_read_root_d[root] = 1'sb0;
					begin : sv2v_autoblock_14
						reg signed [31:0] group_index;
						for (group_index = 0; group_index < CFG_READ_ROOT_SIZE; group_index = group_index + 1)
							cfg_read_root_d[root] = cfg_read_root_d[root] | cfg_read_group_q[(root * CFG_READ_ROOT_SIZE) + group_index];
					end
				end
		end
		cfg_read_result = 1'sb0;
		if (PIPELINE_CFG_READ) begin : sv2v_autoblock_15
			reg signed [31:0] root;
			for (root = 0; root < CFG_READ_ROOT_COUNT; root = root + 1)
				cfg_read_result = cfg_read_result | cfg_read_root_q[root];
		end
		else begin : sv2v_autoblock_16
			reg signed [31:0] bank;
			for (bank = 0; bank < CFG_READ_BANK_COUNT; bank = bank + 1)
				cfg_read_result = cfg_read_result | cfg_read_bank_q[bank];
		end
	end
	always @(posedge clk) begin
		cfg_read_bank_select_q <= cfg_read_bank_select_d;
		begin : sv2v_autoblock_17
			reg signed [31:0] bank;
			for (bank = 0; bank < CFG_READ_BANK_COUNT; bank = bank + 1)
				cfg_read_bank_q[bank] <= cfg_read_bank_d[bank];
		end
		begin : sv2v_autoblock_18
			reg signed [31:0] group_index;
			for (group_index = 0; group_index < CFG_READ_GROUP_COUNT; group_index = group_index + 1)
				cfg_read_group_q[group_index] <= cfg_read_group_d[group_index];
		end
		begin : sv2v_autoblock_19
			reg signed [31:0] root;
			for (root = 0; root < CFG_READ_ROOT_COUNT; root = root + 1)
				cfg_read_root_q[root] <= cfg_read_root_d[root];
		end
		cfg_readdata_q <= cfg_read_result;
	end
	assign cfg_readdata = (cfg_readdatavalid ? cfg_readdata_q : 64'b0000000000000000000000000000000000000000000000000000000000000000);
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			cfg_readdatavalid <= 1'b0;
			cfg_read_bank_valid_q <= 1'b0;
			cfg_read_group_valid_q <= 1'b0;
			cfg_read_root_valid_q <= 1'b0;
		end
		else begin
			cfg_read_bank_valid_q <= cfg_local_read[0];
			cfg_read_group_valid_q <= cfg_read_bank_valid_q;
			cfg_read_root_valid_q <= cfg_read_group_valid_q;
			cfg_readdatavalid <= (PIPELINE_CFG_READ ? cfg_read_root_valid_q : cfg_read_bank_valid_q);
		end
	genvar _gv_bank_3;
	generate
		for (_gv_bank_3 = 0; _gv_bank_3 < CFG_READ_BANK_COUNT; _gv_bank_3 = _gv_bank_3 + 1) begin : g_cfg_commit_bank
			localparam bank = _gv_bank_3;
			always @(posedge clk) cfg_writedata_q[bank] <= cfg_local_data[bank];
			genvar _gv_slot_1;
			for (_gv_slot_1 = 0; _gv_slot_1 < CFG_READ_BANK_SIZE; _gv_slot_1 = _gv_slot_1 + 1) begin : g_entry
				localparam slot = _gv_slot_1;
				localparam signed [31:0] ENTRY = (bank * CFG_READ_BANK_SIZE) + slot;
				wire selected = cfg_local_write[bank] && (cfg_local_address[bank][15:5] == (11'h080 + sv2v_cast_11_signed(ENTRY)));
				always @(posedge clk or negedge cfg_enable_reset_n[bank])
					if (!cfg_enable_reset_n[bank]) begin
						cfg_meta_we_q[ENTRY] <= 1'b0;
						cfg_base_we_q[ENTRY] <= 1'b0;
						cfg_size_we_q[ENTRY] <= 1'b0;
						cfg_limit_base_we_q[ENTRY] <= 1'b0;
						cfg_limit_size_we_q[ENTRY] <= 1'b0;
					end
					else begin
						cfg_meta_we_q[ENTRY] <= selected && (cfg_local_address[bank][4:3] == 2'd0);
						cfg_base_we_q[ENTRY] <= selected && (cfg_local_address[bank][4:3] == 2'd1);
						cfg_size_we_q[ENTRY] <= selected && (cfg_local_address[bank][4:3] == 2'd2);
						cfg_limit_base_we_q[ENTRY] <= selected && (cfg_local_address[bank][4:3] == 2'd1);
						cfg_limit_size_we_q[ENTRY] <= selected && (cfg_local_address[bank][4:3] == 2'd2);
					end
			end
			always @(posedge clk or negedge cfg_valid_reset_n[bank])
				if (!cfg_valid_reset_n[bank]) begin : sv2v_autoblock_20
					reg signed [31:0] slot;
					for (slot = 0; slot < CFG_READ_BANK_SIZE; slot = slot + 1)
						sat_valid[(bank * CFG_READ_BANK_SIZE) + slot] <= 1'b0;
				end
				else begin : sv2v_autoblock_21
					reg signed [31:0] slot;
					for (slot = 0; slot < CFG_READ_BANK_SIZE; slot = slot + 1)
						if (cfg_meta_we_q[(bank * CFG_READ_BANK_SIZE) + slot])
							sat_valid[(bank * CFG_READ_BANK_SIZE) + slot] <= cfg_writedata_q[bank][28];
				end
		end
	endgenerate
	always @(posedge clk) begin : sv2v_autoblock_22
		reg signed [31:0] i;
		for (i = 0; i < capcxl_pkg_SAT_TABLE_DEPTH; i = i + 1)
			begin
				if (cfg_meta_we_q[i]) begin
					sat_host_id[i] <= cfg_writedata_q[i / CFG_READ_BANK_SIZE][63:48];
					sat_group_id[i] <= cfg_writedata_q[i / CFG_READ_BANK_SIZE][47:32];
					sat_permissions[i] <= cfg_writedata_q[i / CFG_READ_BANK_SIZE][31:29];
				end
				if (cfg_base_we_q[i])
					sat_dcd_region_base[i] <= cfg_writedata_q[i / CFG_READ_BANK_SIZE];
				if (cfg_size_we_q[i])
					sat_dcd_region_size[i] <= cfg_writedata_q[i / CFG_READ_BANK_SIZE];
				if (cfg_limit_base_we_q[i])
					sat_dcd_region_limit[i] <= {1'b0, cfg_writedata_q[i / CFG_READ_BANK_SIZE]} + {1'b0, sat_dcd_region_size[i]};
				else if (cfg_limit_size_we_q[i])
					sat_dcd_region_limit[i] <= {1'b0, sat_dcd_region_base[i]} + {1'b0, cfg_writedata_q[i / CFG_READ_BANK_SIZE]};
			end
	end
	initial _sv2v_0 = 0;
endmodule
module capcxl_sat_interceptor (
	clk,
	rst_n,
	memory_pause,
	memory_hdm_enable,
	memory_base,
	memory_size,
	memory_cap,
	memory_idle,
	ip_awvalid,
	ip_awid,
	ip_awaddr,
	ip_awlen,
	ip_awregion,
	ip_awuser,
	ip_awsize,
	ip_awburst,
	ip_awprot,
	ip_awqos,
	ip_awcache,
	ip_awlock,
	ip_awready,
	ip_wvalid,
	ip_wdata,
	ip_wstrb,
	ip_wlast,
	ip_wuser,
	ip_wready,
	ip_bvalid,
	ip_bid,
	ip_buser,
	ip_bresp,
	ip_bready,
	ip_arvalid,
	ip_arid,
	ip_araddr,
	ip_arlen,
	ip_arregion,
	ip_aruser,
	ip_arsize,
	ip_arburst,
	ip_arprot,
	ip_arqos,
	ip_arcache,
	ip_arlock,
	ip_arready,
	ip_rvalid,
	ip_rlast,
	ip_rid,
	ip_rdata,
	ip_ruser,
	ip_rresp,
	ip_rready,
	mc_awvalid,
	mc_awid,
	mc_awaddr,
	mc_awlen,
	mc_awregion,
	mc_awuser,
	mc_awsize,
	mc_awburst,
	mc_awprot,
	mc_awqos,
	mc_awcache,
	mc_awlock,
	mc_awready,
	mc_wvalid,
	mc_wdata,
	mc_wstrb,
	mc_wlast,
	mc_wuser,
	mc_wready,
	mc_bvalid,
	mc_bid,
	mc_buser,
	mc_bresp,
	mc_bready,
	mc_arvalid,
	mc_arid,
	mc_araddr,
	mc_arlen,
	mc_arregion,
	mc_aruser,
	mc_arsize,
	mc_arburst,
	mc_arprot,
	mc_arqos,
	mc_arcache,
	mc_arlock,
	mc_arready,
	mc_rvalid,
	mc_rlast,
	mc_rid,
	mc_rdata,
	mc_ruser,
	mc_rresp,
	mc_rready,
	host_id,
	sat_cfg_address,
	sat_cfg_read,
	sat_cfg_write,
	sat_cfg_writedata,
	sat_cfg_readdata,
	sat_cfg_readdatavalid,
	sat_cfg_waitrequest,
	violation_irq
);
	reg _sv2v_0;
	parameter signed [31:0] AXI_ADDR_WIDTH = 52;
	parameter signed [31:0] AXI_ID_WIDTH = 8;
	parameter signed [31:0] AXI_LEN_WIDTH = 10;
	parameter signed [31:0] AXI_DATA_WIDTH = 512;
	parameter signed [31:0] AXI_STRB_WIDTH = 64;
	parameter [0:0] MC_SINGLE_BEAT = 1'b0;
	parameter [0:0] MEMORY_POLICY = 1'b0;
	parameter signed [31:0] MC_READ_DEPTH = 1;
	parameter signed [31:0] SAT_LOOKUP_CACHE_ENTRIES = 0;
	input wire clk;
	input wire rst_n;
	input wire memory_pause;
	input wire memory_hdm_enable;
	input wire [63:0] memory_base;
	input wire [63:0] memory_size;
	input wire [255:0] memory_cap;
	output wire memory_idle;
	input wire ip_awvalid;
	input wire [AXI_ID_WIDTH - 1:0] ip_awid;
	input wire [AXI_ADDR_WIDTH - 1:0] ip_awaddr;
	input wire [AXI_LEN_WIDTH - 1:0] ip_awlen;
	input wire [3:0] ip_awregion;
	input wire ip_awuser;
	input wire [2:0] ip_awsize;
	input wire [1:0] ip_awburst;
	input wire [2:0] ip_awprot;
	input wire [3:0] ip_awqos;
	input wire [3:0] ip_awcache;
	input wire [1:0] ip_awlock;
	output wire ip_awready;
	input wire ip_wvalid;
	input wire [AXI_DATA_WIDTH - 1:0] ip_wdata;
	input wire [AXI_STRB_WIDTH - 1:0] ip_wstrb;
	input wire ip_wlast;
	input wire ip_wuser;
	output wire ip_wready;
	output wire ip_bvalid;
	output wire [AXI_ID_WIDTH - 1:0] ip_bid;
	output wire ip_buser;
	output wire [1:0] ip_bresp;
	input wire ip_bready;
	input wire ip_arvalid;
	input wire [AXI_ID_WIDTH - 1:0] ip_arid;
	input wire [AXI_ADDR_WIDTH - 1:0] ip_araddr;
	input wire [AXI_LEN_WIDTH - 1:0] ip_arlen;
	input wire [3:0] ip_arregion;
	input wire ip_aruser;
	input wire [2:0] ip_arsize;
	input wire [1:0] ip_arburst;
	input wire [2:0] ip_arprot;
	input wire [3:0] ip_arqos;
	input wire [3:0] ip_arcache;
	input wire [1:0] ip_arlock;
	output wire ip_arready;
	output wire ip_rvalid;
	output wire ip_rlast;
	output wire [AXI_ID_WIDTH - 1:0] ip_rid;
	output wire [AXI_DATA_WIDTH - 1:0] ip_rdata;
	output wire ip_ruser;
	output wire [1:0] ip_rresp;
	input wire ip_rready;
	output wire mc_awvalid;
	output wire [AXI_ID_WIDTH - 1:0] mc_awid;
	output wire [AXI_ADDR_WIDTH - 1:0] mc_awaddr;
	output wire [AXI_LEN_WIDTH - 1:0] mc_awlen;
	output wire [3:0] mc_awregion;
	output wire mc_awuser;
	output wire [2:0] mc_awsize;
	output wire [1:0] mc_awburst;
	output wire [2:0] mc_awprot;
	output wire [3:0] mc_awqos;
	output wire [3:0] mc_awcache;
	output wire [1:0] mc_awlock;
	input wire mc_awready;
	output wire mc_wvalid;
	output wire [AXI_DATA_WIDTH - 1:0] mc_wdata;
	output wire [AXI_STRB_WIDTH - 1:0] mc_wstrb;
	output wire mc_wlast;
	output wire mc_wuser;
	input wire mc_wready;
	input wire mc_bvalid;
	input wire [AXI_ID_WIDTH - 1:0] mc_bid;
	input wire mc_buser;
	input wire [1:0] mc_bresp;
	output wire mc_bready;
	output wire mc_arvalid;
	output wire [AXI_ID_WIDTH - 1:0] mc_arid;
	output wire [AXI_ADDR_WIDTH - 1:0] mc_araddr;
	output wire [AXI_LEN_WIDTH - 1:0] mc_arlen;
	output wire [3:0] mc_arregion;
	output wire mc_aruser;
	output wire [2:0] mc_arsize;
	output wire [1:0] mc_arburst;
	output wire [2:0] mc_arprot;
	output wire [3:0] mc_arqos;
	output wire [3:0] mc_arcache;
	output wire [1:0] mc_arlock;
	input wire mc_arready;
	input wire mc_rvalid;
	input wire mc_rlast;
	input wire [AXI_ID_WIDTH - 1:0] mc_rid;
	input wire [AXI_DATA_WIDTH - 1:0] mc_rdata;
	input wire mc_ruser;
	input wire [1:0] mc_rresp;
	output wire mc_rready;
	input wire [15:0] host_id;
	input wire [15:0] sat_cfg_address;
	input wire sat_cfg_read;
	input wire sat_cfg_write;
	input wire [63:0] sat_cfg_writedata;
	output wire [63:0] sat_cfg_readdata;
	output wire sat_cfg_readdatavalid;
	output wire sat_cfg_waitrequest;
	output wire violation_irq;
	reg [3:0] aw_state;
	reg [3:0] ar_state;
	localparam [0:0] READ_PIPELINE = MC_SINGLE_BEAT && (MC_READ_DEPTH > 1);
	localparam signed [31:0] capcxl_pkg_PHYS_ADDR_WIDTH = 64;
	localparam [0:0] SPLIT_FOOTPRINT = ((((MC_SINGLE_BEAT && (AXI_STRB_WIDTH > 0)) && (AXI_STRB_WIDTH <= 4096)) && ((AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0)) && (AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH))) && (AXI_ADDR_WIDTH <= capcxl_pkg_PHYS_ADDR_WIDTH);
	localparam signed [31:0] READ_COUNT_W = $clog2(MC_READ_DEPTH + 1);
	reg [READ_COUNT_W - 1:0] board_reads_pending;
	wire local_read_retiring;
	initial assert ((((MC_READ_DEPTH >= 1) && (MC_READ_DEPTH <= 32)) && ((MC_READ_DEPTH & (MC_READ_DEPTH - 1)) == 0)) && ((MC_READ_DEPTH == 1) || MC_SINGLE_BEAT)) ;
	generate
		if (!READ_PIPELINE) begin : g_single_read_ownership
			wire [READ_COUNT_W:1] sv2v_tmp_C96B0;
			assign sv2v_tmp_C96B0 = 1'sb0;
			always @(*) board_reads_pending = sv2v_tmp_C96B0;
			assign local_read_retiring = ip_rvalid && ip_rready;
		end
	endgenerate
	reg mc_prefer_read;
	reg [AXI_ADDR_WIDTH - 1:0] aw_dpa_buf;
	reg [AXI_ADDR_WIDTH - 1:0] ar_dpa_buf;
	wire aw_retiring;
	wire ar_retiring;
	wire aw_available;
	wire ar_available;
	assign aw_retiring = ip_bvalid && ip_bready;
	assign ar_retiring = (ip_rvalid && ip_rready) && ip_rlast;
	assign aw_available = (aw_state == 4'd0) || (MC_SINGLE_BEAT && aw_retiring);
	assign ar_available = (ar_state == 4'd0) || ((MC_SINGLE_BEAT && !READ_PIPELINE) && ar_retiring);
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			mc_prefer_read <= 1'b0;
		else if (ip_awvalid && ip_awready)
			mc_prefer_read <= 1'b1;
		else if (ip_arvalid && ip_arready)
			mc_prefer_read <= 1'b0;
	reg [AXI_ID_WIDTH - 1:0] aw_id_buf;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_ADDR_WIDTH - 1:0] aw_addr_buf;
	reg [AXI_LEN_WIDTH - 1:0] aw_len_buf;
	reg [3:0] aw_region_buf;
	reg aw_user_buf;
	reg [2:0] aw_size_buf;
	reg [1:0] aw_burst_buf;
	reg [2:0] aw_prot_buf;
	reg [3:0] aw_qos_buf;
	reg [3:0] aw_cache_buf;
	reg [1:0] aw_lock_buf;
	reg [15:0] aw_host_buf;
	reg [AXI_LEN_WIDTH - 1:0] aw_remaining;
	reg mc_wbuffer_valid;
	reg [AXI_DATA_WIDTH - 1:0] mc_wdata_q;
	reg [AXI_STRB_WIDTH - 1:0] mc_wstrb_q;
	reg mc_wlast_q;
	reg mc_wuser_q;
	reg [AXI_ID_WIDTH - 1:0] ar_id_buf;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_ADDR_WIDTH - 1:0] ar_addr_buf;
	reg [AXI_LEN_WIDTH - 1:0] ar_len_buf;
	reg [3:0] ar_region_buf;
	reg ar_user_buf;
	reg [2:0] ar_size_buf;
	reg [1:0] ar_burst_buf;
	reg [2:0] ar_prot_buf;
	reg [3:0] ar_qos_buf;
	reg [3:0] ar_cache_buf;
	reg [1:0] ar_lock_buf;
	reg [15:0] ar_host_buf;
	reg [AXI_LEN_WIDTH - 1:0] ar_remaining;
	wire sat_arb_wr;
	reg sat_busy;
	reg sat_owner_wr;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg admission_pause_q;
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			admission_pause_q <= 1'b1;
		else
			admission_pause_q <= memory_pause;
	wire admission_pause = (MC_SINGLE_BEAT ? admission_pause_q : memory_pause);
	assign memory_idle = ((((aw_state == 4'd0) && (ar_state == 4'd0)) && !sat_busy) && (board_reads_pending == 0)) && ((!MEMORY_POLICY || !memory_pause) || admission_pause);
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [128:0] aw_footprint;
	(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [128:0] ar_footprint;
	function automatic [64:0] sv2v_cast_65;
		input reg [64:0] inp;
		sv2v_cast_65 = inp;
	endfunction
	function automatic signed [64:0] sv2v_cast_65_signed;
		input reg signed [64:0] inp;
		sv2v_cast_65_signed = inp;
	endfunction
	function automatic signed [2:0] sv2v_cast_3_signed;
		input reg signed [2:0] inp;
		sv2v_cast_3_signed = inp;
	endfunction
	function automatic [128:0] burst_footprint;
		input reg [AXI_ADDR_WIDTH - 1:0] addr;
		input reg [AXI_LEN_WIDTH - 1:0] len;
		input reg [2:0] size;
		input reg [1:0] burst;
		reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] first;
		reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] span;
		reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] limit;
		reg legal;
		begin
			first = sv2v_cast_65(addr);
			if (((((MC_SINGLE_BEAT && (AXI_STRB_WIDTH > 0)) && (AXI_STRB_WIDTH <= 4096)) && ((AXI_STRB_WIDTH & (AXI_STRB_WIDTH - 1)) == 0)) && (AXI_ADDR_WIDTH >= $clog2(AXI_STRB_WIDTH))) && (AXI_ADDR_WIDTH <= capcxl_pkg_PHYS_ADDR_WIDTH)) begin
				span = sv2v_cast_65_signed(AXI_STRB_WIDTH);
				limit = first + span;
				legal = (((len == 0) && (size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH)))) && ((first & sv2v_cast_65_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || (burst == 2'b00));
			end
			else begin
				span = (sv2v_cast_65(len) + 1'b1) << $clog2(AXI_STRB_WIDTH);
				limit = first + span;
				legal = ((((((size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH))) && ((first & sv2v_cast_65_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || ((burst == 2'b00) && (len == 0)))) && (!MC_SINGLE_BEAT || (len == 0))) && (limit > first)) && (limit <= (65'sd1 << AXI_ADDR_WIDTH))) && ((first >> 12) == ((limit - 1'b1) >> 12));
			end
			burst_footprint[128-:64] = first[63:0];
			burst_footprint[64-:65] = (legal ? limit : {65 {1'sb0}});
		end
	endfunction
	always @(posedge clk) begin
		if (aw_available) begin
			aw_id_buf <= ip_awid;
			aw_addr_buf <= ip_awaddr;
			aw_len_buf <= ip_awlen;
			aw_region_buf <= ip_awregion;
			aw_user_buf <= ip_awuser;
			aw_size_buf <= ip_awsize;
			aw_burst_buf <= ip_awburst;
			aw_prot_buf <= ip_awprot;
			aw_qos_buf <= ip_awqos;
			aw_cache_buf <= ip_awcache;
			aw_lock_buf <= ip_awlock;
			aw_host_buf <= host_id;
		end
		if (ar_available) begin
			ar_id_buf <= ip_arid;
			ar_addr_buf <= ip_araddr;
			ar_len_buf <= ip_arlen;
			ar_region_buf <= ip_arregion;
			ar_user_buf <= ip_aruser;
			ar_size_buf <= ip_arsize;
			ar_burst_buf <= ip_arburst;
			ar_prot_buf <= ip_arprot;
			ar_qos_buf <= ip_arqos;
			ar_cache_buf <= ip_arcache;
			ar_lock_buf <= ip_arlock;
			ar_host_buf <= host_id;
		end
	end
	function automatic [63:0] sv2v_cast_64;
		input reg [63:0] inp;
		sv2v_cast_64 = inp;
	endfunction
	function automatic signed [63:0] sv2v_cast_64_signed;
		input reg signed [63:0] inp;
		sv2v_cast_64_signed = inp;
	endfunction
	generate
		if (SPLIT_FOOTPRINT) begin : g_board_split_footprint
			localparam signed [31:0] HALF = 32;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [(97 + ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF))) + 0:0] aw_split;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [(97 + ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF))) + 0:0] ar_split;
			function automatic [(97 + ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF))) + 0:0] split_line;
				input reg [AXI_ADDR_WIDTH - 1:0] addr;
				input reg [AXI_LEN_WIDTH - 1:0] len;
				input reg [2:0] size;
				input reg [1:0] burst;
				reg [63:0] first;
				begin
					first = sv2v_cast_64(addr);
					split_line[capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))-:((97 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0)) >= (33 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 1)) ? ((capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))) - (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1))) + 1 : ((33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1)) - (capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)))) + 1)] = first;
					begin : sv2v_autoblock_1
						reg signed [32:0] sv2v_tmp_cast;
						sv2v_tmp_cast = AXI_STRB_WIDTH;
						split_line[33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)-:((33 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0)) >= (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 1) ? ((33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)) - (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1)) + 1 : ((((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1) - (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))) + 1)] = {1'b0, first[31:0]} + sv2v_tmp_cast;
					end
					split_line[((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0-:((((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0) >= 1 ? ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0 : 2 - (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))] = {1'b0, first[63:HALF]} + 1'b1;
					split_line[0] = (((len == 0) && (size == sv2v_cast_3_signed($clog2(AXI_STRB_WIDTH)))) && ((first & sv2v_cast_64_signed(AXI_STRB_WIDTH - 1)) == 0)) && ((burst == 2'b01) || (burst == 2'b00));
				end
			endfunction
			function automatic [128:0] finish_line;
				input reg [(97 + ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF))) + 0:0] part;
				begin
					finish_line[128-:64] = part[capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))-:((97 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0)) >= (33 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 1)) ? ((capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))) - (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1))) + 1 : ((33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 1)) - (capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)))) + 1)];
					finish_line[64-:65] = (!part[0] ? {65 {1'sb0}} : {(part[(33 + (((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0)) - (32'sd32 - 32'sd32)] ? part[((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0-:((((32'sd64 - 32'sd32) >= 0 ? (32'sd64 - 32'sd32) + 1 : -31) + 0) >= 1 ? ((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0 : 2 - (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))] : {1'b0, part[capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)):(capcxl_pkg_PHYS_ADDR_WIDTH + (33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0))) - 31]}), part[(33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)) - 1:(33 + (((capcxl_pkg_PHYS_ADDR_WIDTH - HALF) >= 0 ? (capcxl_pkg_PHYS_ADDR_WIDTH - HALF) + 1 : 1 - (capcxl_pkg_PHYS_ADDR_WIDTH - HALF)) + 0)) - HALF]});
				end
			endfunction
			always @(posedge clk) begin
				aw_split <= split_line(aw_addr_buf, aw_len_buf, aw_size_buf, aw_burst_buf);
				ar_split <= split_line(ar_addr_buf, ar_len_buf, ar_size_buf, ar_burst_buf);
				aw_footprint <= finish_line(aw_split);
				ar_footprint <= finish_line(ar_split);
			end
		end
		else if (MC_SINGLE_BEAT) begin : g_board_footprint
			always @(posedge clk) begin
				aw_footprint <= burst_footprint(aw_addr_buf, aw_len_buf, aw_size_buf, aw_burst_buf);
				ar_footprint <= burst_footprint(ar_addr_buf, ar_len_buf, ar_size_buf, ar_burst_buf);
			end
		end
		else begin : g_axi_footprint
			always @(posedge clk) begin
				if (aw_available)
					aw_footprint <= burst_footprint(ip_awaddr, ip_awlen, ip_awsize, ip_awburst);
				if (ar_available)
					ar_footprint <= burst_footprint(ip_araddr, ip_arlen, ip_arsize, ip_arburst);
			end
		end
	endgenerate
	function automatic [AXI_ADDR_WIDTH - 1:0] sv2v_cast_6D0DE;
		input reg [AXI_ADDR_WIDTH - 1:0] inp;
		sv2v_cast_6D0DE = inp;
	endfunction
	always @(posedge clk) begin
		aw_dpa_buf <= aw_addr_buf - sv2v_cast_6D0DE(memory_base);
		ar_dpa_buf <= ar_addr_buf - sv2v_cast_6D0DE(memory_base);
	end
	reg sat_req_valid;
	reg [63:0] sat_req_addr;
	reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] sat_req_end;
	reg [15:0] sat_req_host_id;
	reg [2:0] sat_req_type;
	reg [63:0] sat_req_data;
	wire sat_req_ready;
	wire sat_out_valid;
	wire [63:0] sat_out_addr;
	wire [2:0] sat_out_type;
	wire [63:0] sat_out_data;
	wire sat_out_ready;
	wire sat_violation;
	wire [15:0] sat_violation_host_id;
	wire [63:0] sat_violation_addr;
	wire raw_sat_out_valid;
	wire raw_sat_violation;
	wire raw_violation_irq;
	wire ceu_result_valid;
	wire ceu_fault;
	reg ceu_done;
	reg ceu_fault_q;
	reg hdm_fault_q;
	wire [64:0] hdm_limit;
	assign hdm_limit = {1'b0, memory_base} + {1'b0, memory_size};
	generate
		if (MEMORY_POLICY) begin : g_memory_ceu
			wire ceu_bypass = 1'b0;
			initial assert (MC_SINGLE_BEAT && (AXI_STRB_WIDTH == 64)) ;
			reg policy_req_q;
			reg [63:0] policy_addr_q;
			reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] policy_end_q;
			reg [2:0] policy_type_q;
			reg hdm_req_q;
			reg hdm_base_hi_lt_q;
			reg hdm_base_hi_eq_q;
			reg hdm_base_lo_lt_q;
			reg hdm_end_hi_gt_q;
			reg hdm_end_hi_eq_q;
			reg hdm_end_lo_gt_q;
			reg hdm_invalid_q;
			always @(posedge clk) begin
				policy_addr_q <= sat_req_addr;
				policy_end_q <= sat_req_end;
				policy_type_q <= sat_req_type;
				hdm_base_hi_lt_q <= policy_addr_q[63:32] < memory_base[63:32];
				hdm_base_hi_eq_q <= policy_addr_q[63:32] == memory_base[63:32];
				hdm_base_lo_lt_q <= policy_addr_q[31:0] < memory_base[31:0];
				hdm_end_hi_gt_q <= policy_end_q[64:32] > hdm_limit[64:32];
				hdm_end_hi_eq_q <= policy_end_q[64:32] == hdm_limit[64:32];
				hdm_end_lo_gt_q <= policy_end_q[31:0] > hdm_limit[31:0];
				hdm_invalid_q <= (((!memory_hdm_enable || (memory_size == 0)) || (memory_base[63:52] != 0)) || (hdm_limit > (65'd1 << 52))) || (policy_end_q == 0);
			end
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					policy_req_q <= 1'b0;
					hdm_req_q <= 1'b0;
				end
				else begin
					policy_req_q <= sat_req_valid && sat_req_ready;
					hdm_req_q <= policy_req_q;
				end
			capcxl_cheri_check #(.PIPELINE_BOUNDS(1'b1)) u_ceu(
				.clk(clk),
				.rst_n(rst_n),
				.req_valid(policy_req_q && !ceu_bypass),
				.req_ready(),
				.req_addr(policy_addr_q),
				.req_bytes(32'd64),
				.req_access(policy_type_q),
				.cap_base(memory_cap[63:0]),
				.cap_top(memory_cap[128:64]),
				.cap_epoch(memory_cap[160:129]),
				.current_epoch(memory_cap[192:161]),
				.cap_perms(memory_cap[195:193]),
				.cap_tag(memory_cap[196]),
				.cap_sealed(memory_cap[197]),
				.rsp_valid(ceu_result_valid),
				.rsp_ready(1'b1),
				.rsp_addr(),
				.rsp_fault(ceu_fault),
				.rsp_reason()
			);
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					ceu_done <= 0;
					ceu_fault_q <= 1;
					hdm_fault_q <= 1;
				end
				else begin
					if (sat_req_valid && sat_req_ready)
						ceu_done <= 0;
					if (hdm_req_q)
						hdm_fault_q <= (((hdm_invalid_q || hdm_base_hi_lt_q) || (hdm_base_hi_eq_q && hdm_base_lo_lt_q)) || hdm_end_hi_gt_q) || (hdm_end_hi_eq_q && hdm_end_lo_gt_q);
					if (ceu_result_valid) begin
						ceu_done <= 1;
						ceu_fault_q <= ceu_fault;
					end
					if (ceu_bypass && hdm_req_q) begin
						ceu_done <= 1;
						ceu_fault_q <= 0;
					end
				end
			assign sat_out_valid = ((raw_sat_out_valid && ceu_done) && !ceu_fault_q) && !hdm_fault_q;
			assign sat_violation = raw_sat_violation || ((raw_sat_out_valid && ceu_done) && (ceu_fault_q || hdm_fault_q));
			assign sat_out_ready = ceu_done;
			assign violation_irq = raw_violation_irq || sat_violation;
		end
		else begin : g_sat_only
			assign sat_out_valid = raw_sat_out_valid;
			assign sat_violation = raw_sat_violation;
			assign sat_out_ready = 1'b1;
			assign violation_irq = raw_violation_irq;
		end
	endgenerate
	wire lookup_valid;
	wire lookup_ready;
	wire [63:0] lookup_addr;
	wire [capcxl_pkg_PHYS_ADDR_WIDTH:0] lookup_end;
	wire [15:0] lookup_host;
	wire [2:0] lookup_type;
	wire [63:0] lookup_data;
	generate
		if (MC_SINGLE_BEAT) begin : g_board_lookup_input
			reg valid_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *) reg [63:0] addr_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *) reg [capcxl_pkg_PHYS_ADDR_WIDTH:0] end_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *) reg [15:0] host_q;
			reg [2:0] type_q;
			assign sat_req_ready = !valid_q;
			assign lookup_valid = valid_q;
			assign lookup_addr = addr_q;
			assign lookup_end = end_q;
			assign lookup_host = host_q;
			assign lookup_type = type_q;
			assign lookup_data = 1'sb0;
			always @(posedge clk)
				if (!valid_q) begin
					addr_q <= sat_req_addr;
					end_q <= sat_req_end;
					host_q <= sat_req_host_id;
					type_q <= sat_req_type;
				end
			always @(posedge clk or negedge rst_n)
				if (!rst_n)
					valid_q <= 0;
				else if (sat_req_valid && sat_req_ready)
					valid_q <= 1;
				else if (lookup_ready)
					valid_q <= 0;
		end
		else begin : g_direct_lookup_input
			assign lookup_valid = sat_req_valid;
			assign lookup_addr = sat_req_addr;
			assign lookup_end = sat_req_end;
			assign lookup_host = sat_req_host_id;
			assign lookup_type = sat_req_type;
			assign lookup_data = sat_req_data;
			assign sat_req_ready = lookup_ready;
		end
	endgenerate
	capcxl_access_control #(
		.PIPELINE_COMPARE(MC_SINGLE_BEAT),
		.PIPELINE_CFG_READ(MC_SINGLE_BEAT),
		.LOOKUP_CACHE_ENTRIES(SAT_LOOKUP_CACHE_ENTRIES)
	) u_sat(
		.clk(clk),
		.rst_n(rst_n),
		.mem_req_valid(lookup_valid),
		.mem_req_addr(lookup_addr),
		.mem_req_end(lookup_end),
		.mem_req_host_id(lookup_host),
		.mem_req_type(lookup_type),
		.mem_req_data(lookup_data),
		.mem_req_ready(lookup_ready),
		.mem_out_valid(raw_sat_out_valid),
		.mem_out_addr(sat_out_addr),
		.mem_out_type(sat_out_type),
		.mem_out_data(sat_out_data),
		.mem_out_ready(sat_out_ready),
		.access_violation(raw_sat_violation),
		.violation_host_id(sat_violation_host_id),
		.violation_addr(sat_violation_addr),
		.cfg_address(sat_cfg_address),
		.cfg_read(sat_cfg_read),
		.cfg_write(sat_cfg_write),
		.cfg_writedata(sat_cfg_writedata),
		.cfg_readdata(sat_cfg_readdata),
		.cfg_readdatavalid(sat_cfg_readdatavalid),
		.cfg_waitrequest(sat_cfg_waitrequest),
		.violation_irq(raw_violation_irq)
	);
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			aw_state <= 4'd0;
			aw_remaining <= 1'sb0;
		end
		else begin
			case (aw_state)
				4'd0:
					if (ip_awvalid && ip_awready)
						aw_state <= (MC_SINGLE_BEAT ? 4'd7 : 4'd1);
				4'd7: aw_state <= (SPLIT_FOOTPRINT ? 4'd8 : 4'd1);
				4'd8: aw_state <= 4'd1;
				4'd1:
					if (sat_busy && sat_owner_wr) begin
						if (sat_out_valid)
							aw_state <= 4'd2;
						else if (sat_violation)
							aw_state <= 4'd5;
					end
				4'd2:
					if (mc_awvalid && mc_awready)
						aw_state <= (MC_SINGLE_BEAT ? 4'd4 : 4'd3);
				4'd3, 4'd5:
					if (((MC_SINGLE_BEAT && (aw_state == 4'd5)) && mc_wbuffer_valid) || (ip_wvalid && ip_wready)) begin
						if (aw_remaining == 0)
							aw_state <= (aw_state == 4'd5 ? 4'd6 : 4'd4);
						else
							aw_remaining <= aw_remaining - 1'b1;
					end
				4'd4, 4'd6:
					if (aw_retiring) begin
						if ((MC_SINGLE_BEAT && ip_awvalid) && ip_awready)
							aw_state <= 4'd7;
						else
							aw_state <= 4'd0;
					end
				default: aw_state <= 4'd0;
			endcase
			if (ip_awvalid && ip_awready)
				aw_remaining <= ip_awlen;
		end
	assign ip_awready = (((rst_n && (!MEMORY_POLICY || !admission_pause)) && aw_available) && (!READ_PIPELINE || (board_reads_pending == 0))) && (!MC_SINGLE_BEAT || (ar_available && (!ip_arvalid || !mc_prefer_read)));
	assign mc_awvalid = (aw_state == 4'd2) && (!MC_SINGLE_BEAT || mc_wbuffer_valid);
	assign mc_awid = aw_id_buf;
	assign mc_awaddr = (MEMORY_POLICY ? aw_dpa_buf : aw_addr_buf);
	assign mc_awlen = aw_len_buf;
	assign mc_awregion = aw_region_buf;
	assign mc_awuser = aw_user_buf;
	assign mc_awsize = aw_size_buf;
	assign mc_awburst = aw_burst_buf;
	assign mc_awprot = aw_prot_buf;
	assign mc_awqos = aw_qos_buf;
	assign mc_awcache = aw_cache_buf;
	assign mc_awlock = aw_lock_buf;
	wire capture_mc_write = ((MC_SINGLE_BEAT && ip_wvalid) && ip_wready) && (aw_state != 4'd5);
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			mc_wbuffer_valid <= 1'b0;
		else begin
			if (aw_retiring)
				mc_wbuffer_valid <= 1'b0;
			if (aw_state == 4'd5)
				mc_wbuffer_valid <= 1'b0;
			if (ip_awvalid && ip_awready)
				mc_wbuffer_valid <= capture_mc_write;
			else if (capture_mc_write)
				mc_wbuffer_valid <= 1'b1;
		end
	always @(posedge clk)
		if (capture_mc_write) begin
			mc_wdata_q <= ip_wdata;
			mc_wstrb_q <= ip_wstrb;
			mc_wlast_q <= ip_wlast;
			mc_wuser_q <= ip_wuser;
		end
	assign mc_wvalid = (MC_SINGLE_BEAT ? (aw_state == 4'd2) && mc_wbuffer_valid : ip_wvalid && (aw_state == 4'd3));
	assign mc_wdata = (MC_SINGLE_BEAT ? mc_wdata_q : ip_wdata);
	assign mc_wstrb = (MC_SINGLE_BEAT ? mc_wstrb_q : ip_wstrb);
	assign mc_wlast = (MC_SINGLE_BEAT ? mc_wlast_q : ip_wlast);
	assign mc_wuser = (MC_SINGLE_BEAT ? mc_wuser_q : ip_wuser);
	assign ip_wready = rst_n && (MC_SINGLE_BEAT ? (((aw_state == 4'd5) && !mc_wbuffer_valid) || (!mc_wbuffer_valid && ((((aw_state == 4'd7) || (aw_state == 4'd8)) || (aw_state == 4'd1)) || (aw_state == 4'd2)))) || (ip_awvalid && ip_awready) : (aw_state == 4'd5) || (mc_wready && (aw_state == 4'd3)));
	generate
		if (!MC_SINGLE_BEAT) begin : g_axi_b_response
			assign ip_bvalid = (aw_state == 4'd6) || ((aw_state == 4'd4) && mc_bvalid);
			assign ip_bid = (aw_state == 4'd6 ? aw_id_buf : mc_bid);
			assign ip_buser = (aw_state == 4'd6 ? 1'b0 : mc_buser);
			assign ip_bresp = (aw_state == 4'd6 ? 2'b10 : mc_bresp);
			assign mc_bready = (aw_state == 4'd4) && ip_bready;
		end
	endgenerate
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			ar_state <= 4'd0;
			ar_remaining <= 1'sb0;
		end
		else begin
			case (ar_state)
				4'd0:
					if (ip_arvalid && ip_arready)
						ar_state <= (MC_SINGLE_BEAT ? 4'd7 : 4'd1);
				4'd7: ar_state <= (SPLIT_FOOTPRINT ? 4'd8 : 4'd1);
				4'd8: ar_state <= 4'd1;
				4'd1:
					if (sat_busy && !sat_owner_wr) begin
						if (sat_out_valid)
							ar_state <= 4'd2;
						else if (sat_violation)
							ar_state <= 4'd6;
					end
				4'd2:
					if (mc_arready)
						ar_state <= (READ_PIPELINE ? 4'd0 : 4'd3);
				4'd3:
					if (ar_retiring) begin
						if (((MC_SINGLE_BEAT && !READ_PIPELINE) && ip_arvalid) && ip_arready)
							ar_state <= 4'd7;
						else
							ar_state <= 4'd0;
					end
				4'd6:
					if (local_read_retiring) begin
						if (ar_remaining == 0) begin
							if (((MC_SINGLE_BEAT && !READ_PIPELINE) && ip_arvalid) && ip_arready)
								ar_state <= 4'd7;
							else
								ar_state <= 4'd0;
						end
						else
							ar_remaining <= ar_remaining - 1'b1;
					end
				default: ar_state <= 4'd0;
			endcase
			if (ip_arvalid && ip_arready)
				ar_remaining <= ip_arlen;
		end
	function automatic signed [READ_COUNT_W - 1:0] sv2v_cast_E6B1F_signed;
		input reg signed [READ_COUNT_W - 1:0] inp;
		sv2v_cast_E6B1F_signed = inp;
	endfunction
	assign ip_arready = (((rst_n && (!MEMORY_POLICY || !admission_pause)) && ar_available) && (!READ_PIPELINE || (board_reads_pending < sv2v_cast_E6B1F_signed(MC_READ_DEPTH)))) && (!MC_SINGLE_BEAT || (aw_available && (!ip_awvalid || mc_prefer_read)));
	assign mc_arvalid = ar_state == 4'd2;
	assign mc_arid = ar_id_buf;
	assign mc_araddr = (MEMORY_POLICY ? ar_dpa_buf : ar_addr_buf);
	assign mc_arlen = ar_len_buf;
	assign mc_arregion = ar_region_buf;
	assign mc_aruser = ar_user_buf;
	assign mc_arsize = ar_size_buf;
	assign mc_arburst = ar_burst_buf;
	assign mc_arprot = ar_prot_buf;
	assign mc_arqos = ar_qos_buf;
	assign mc_arcache = ar_cache_buf;
	assign mc_arlock = ar_lock_buf;
	generate
		if (!MC_SINGLE_BEAT) begin : g_axi_r_response
			assign ip_rvalid = (ar_state == 4'd6) || ((ar_state == 4'd3) && mc_rvalid);
			assign ip_rlast = (ar_state == 4'd6 ? ar_remaining == 0 : mc_rlast);
			assign ip_rid = (ar_state == 4'd6 ? ar_id_buf : mc_rid);
			assign ip_rdata = (ar_state == 4'd6 ? {AXI_DATA_WIDTH {1'sb0}} : mc_rdata);
			assign ip_ruser = (ar_state == 4'd6 ? 1'b0 : mc_ruser);
			assign ip_rresp = (ar_state == 4'd6 ? 2'b10 : mc_rresp);
			assign mc_rready = (ar_state == 4'd3) && ip_rready;
		end
		if (MC_SINGLE_BEAT && !READ_PIPELINE) begin : g_board_response
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg b_credit_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_credit_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg b_valid_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_valid_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_ID_WIDTH - 1:0] b_id_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_ID_WIDTH - 1:0] r_id_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_DATA_WIDTH - 1:0] r_data_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg b_user_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_user_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_last_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [1:0] b_resp_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [1:0] r_resp_q;
			wire b_take = mc_bvalid && b_credit_q;
			wire r_take = mc_rvalid && r_credit_q;
			wire b_error = (aw_state == 4'd6) && !b_valid_q;
			wire r_error = (ar_state == 4'd6) && !r_valid_q;
			assign mc_bready = b_credit_q;
			assign mc_rready = r_credit_q;
			assign ip_bvalid = b_valid_q;
			assign ip_bid = b_id_q;
			assign ip_buser = b_user_q;
			assign ip_bresp = b_resp_q;
			assign ip_rvalid = r_valid_q;
			assign ip_rdata = r_data_q;
			assign ip_rid = r_id_q;
			assign ip_ruser = r_user_q;
			assign ip_rresp = r_resp_q;
			assign ip_rlast = r_last_q;
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					b_credit_q <= 1'b0;
					r_credit_q <= 1'b0;
					b_valid_q <= 1'b0;
					r_valid_q <= 1'b0;
				end
				else begin
					if (mc_awvalid && mc_awready)
						b_credit_q <= 1'b1;
					else if (b_take)
						b_credit_q <= 1'b0;
					if (mc_arvalid && mc_arready)
						r_credit_q <= 1'b1;
					else if (r_take)
						r_credit_q <= 1'b0;
					if (b_take || b_error)
						b_valid_q <= 1'b1;
					else if (aw_retiring)
						b_valid_q <= 1'b0;
					if (r_take || r_error)
						r_valid_q <= 1'b1;
					else if (ip_rvalid && ip_rready)
						r_valid_q <= 1'b0;
				end
			always @(posedge clk) begin
				if (!b_valid_q) begin
					b_id_q <= (b_error ? aw_id_buf : mc_bid);
					b_user_q <= (b_error ? 1'b0 : mc_buser);
					b_resp_q <= (b_error ? 2'b10 : mc_bresp);
				end
				if (!r_valid_q) begin
					r_id_q <= (r_error ? ar_id_buf : mc_rid);
					r_data_q <= (r_error ? {AXI_DATA_WIDTH {1'sb0}} : mc_rdata);
					r_user_q <= (r_error ? 1'b0 : mc_ruser);
					r_resp_q <= (r_error ? 2'b10 : mc_rresp);
					r_last_q <= (r_error ? ar_remaining == 0 : mc_rlast);
				end
			end
		end
		if (READ_PIPELINE) begin : g_board_read_pipeline
			localparam signed [31:0] PTR_W = $clog2(MC_READ_DEPTH);
			reg [PTR_W - 1:0] issue_ptr;
			reg [PTR_W - 1:0] receive_ptr;
			reg [AXI_ID_WIDTH - 1:0] issued_id [0:MC_READ_DEPTH - 1];
			reg [READ_COUNT_W - 1:0] receive_credits;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_valid_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg r_fault_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg b_valid_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg b_credit_q;
			(* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF" *) reg [AXI_DATA_WIDTH - 1:0] r_data_q;
			reg [AXI_ID_WIDTH - 1:0] r_id_q;
			reg [AXI_ID_WIDTH - 1:0] b_id_q;
			reg [1:0] r_resp_q;
			reg [1:0] b_resp_q;
			reg r_user_q;
			reg r_last_q;
			reg b_user_q;
			wire issue = mc_arvalid && mc_arready;
			wire take = mc_rvalid && mc_rready;
			wire retire = (ip_rvalid && ip_rready) && !r_fault_q;
			wire fault = ((ar_state == 4'd6) && (board_reads_pending == 0)) && !r_valid_q;
			wire b_take = mc_bvalid && b_credit_q;
			wire b_error = (aw_state == 4'd6) && !b_valid_q;
			assign mc_rready = (rst_n && (receive_credits != 0)) && !r_valid_q;
			assign ip_rvalid = r_valid_q;
			assign ip_rdata = r_data_q;
			assign ip_rid = r_id_q;
			assign ip_rresp = r_resp_q;
			assign ip_ruser = r_user_q;
			assign ip_rlast = r_last_q;
			assign local_read_retiring = (ip_rvalid && ip_rready) && r_fault_q;
			assign mc_bready = b_credit_q;
			assign ip_bvalid = b_valid_q;
			assign ip_bid = b_id_q;
			assign ip_buser = b_user_q;
			assign ip_bresp = b_resp_q;
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					issue_ptr <= 1'sb0;
					receive_ptr <= 1'sb0;
					receive_credits <= 1'sb0;
					board_reads_pending <= 1'sb0;
					r_valid_q <= 0;
					r_fault_q <= 0;
					b_valid_q <= 0;
					b_credit_q <= 0;
				end
				else begin
					case ({issue, take})
						2'b10: receive_credits <= receive_credits + 1'b1;
						2'b01: receive_credits <= receive_credits - 1'b1;
						default:
							;
					endcase
					case ({issue, retire})
						2'b10: board_reads_pending <= board_reads_pending + 1'b1;
						2'b01: board_reads_pending <= board_reads_pending - 1'b1;
						default:
							;
					endcase
					if (issue)
						issue_ptr <= issue_ptr + 1'b1;
					if (take)
						receive_ptr <= receive_ptr + 1'b1;
					if (take || fault) begin
						r_valid_q <= 1;
						r_fault_q <= fault;
					end
					else if (ip_rvalid && ip_rready)
						r_valid_q <= 0;
					if (mc_awvalid && mc_awready)
						b_credit_q <= 1;
					else if (b_take)
						b_credit_q <= 0;
					if (b_take || b_error)
						b_valid_q <= 1;
					else if (aw_retiring)
						b_valid_q <= 0;
				end
			always @(posedge clk) begin
				if (issue)
					issued_id[issue_ptr] <= ar_id_buf;
				if (!r_valid_q) begin
					r_id_q <= (fault ? ar_id_buf : issued_id[receive_ptr]);
					r_data_q <= ((fault || (mc_rid != issued_id[receive_ptr])) || !mc_rlast ? {AXI_DATA_WIDTH {1'sb0}} : mc_rdata);
					r_resp_q <= ((fault || (mc_rid != issued_id[receive_ptr])) || !mc_rlast ? 2'b10 : mc_rresp);
					r_user_q <= (fault ? 1'b0 : mc_ruser);
					r_last_q <= (fault ? ar_remaining == 0 : 1'b1);
				end
				if (!b_valid_q) begin
					b_id_q <= (b_error ? aw_id_buf : mc_bid);
					b_user_q <= (b_error ? 1'b0 : mc_buser);
					b_resp_q <= (b_error ? 2'b10 : mc_bresp);
				end
			end
			always @(posedge clk)
				if (rst_n) begin
					assert (board_reads_pending <= sv2v_cast_E6B1F_signed(MC_READ_DEPTH)) ;
					assert (receive_credits <= board_reads_pending) ;
					assert (!take || (receive_credits != 0)) ;
					assert (!retire || (board_reads_pending != 0)) ;
					assert (!mc_awvalid || (board_reads_pending == 0)) ;
					assert (!memory_idle || ((receive_credits == 0) && !r_valid_q)) ;
				end
		end
	endgenerate
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			sat_busy <= 1'b0;
			sat_owner_wr <= 1'b0;
		end
		else if (sat_req_valid && sat_req_ready) begin
			sat_busy <= 1'b1;
			sat_owner_wr <= sat_arb_wr;
		end
		else if (sat_busy && (sat_out_valid || sat_violation))
			sat_busy <= 1'b0;
	assign sat_arb_wr = aw_state == 4'd1;
	always @(*) begin
		if (_sv2v_0)
			;
		sat_req_valid = !sat_busy && (sat_arb_wr || (ar_state == 4'd1));
		sat_req_addr = (sat_arb_wr ? aw_footprint[128-:64] : ar_footprint[128-:64]);
		sat_req_end = (sat_arb_wr ? aw_footprint[64-:65] : ar_footprint[64-:65]);
		sat_req_host_id = (sat_arb_wr ? aw_host_buf : ar_host_buf);
		sat_req_type = (sat_arb_wr ? 3'b010 : 3'b001);
		sat_req_data = 1'sb0;
	end
	reg f_initialized = 1'b0;
	reg f_read_bypassed;
	reg f_write_bypassed;
	reg f_read_allowed;
	reg f_write_allowed;
	always @(posedge clk) begin
		f_initialized <= 1'b1;
		if (!f_initialized)
			assume (!rst_n) ;
		if (!rst_n) begin
			f_read_bypassed <= 1'b0;
			f_write_bypassed <= 1'b0;
			f_read_allowed <= 1'b0;
			f_write_allowed <= 1'b0;
		end
		else begin
			if (ip_awvalid && ip_awready)
				f_write_allowed <= 1'b0;
			if (ip_arvalid && ip_arready)
				f_read_allowed <= 1'b0;
			if (sat_busy && sat_out_valid) begin
				if (sat_owner_wr)
					f_write_allowed <= 1'b1;
				else
					f_read_allowed <= 1'b1;
			end
			assert (!mc_awvalid || f_write_allowed) ;
			assert (!mc_arvalid || f_read_allowed) ;
			assert (!(((aw_state == 4'd2) || (aw_state == 4'd3)) || (aw_state == 4'd4)) || f_write_allowed) ;
			assert (!((ar_state == 4'd2) || (ar_state == 4'd3)) || f_read_allowed) ;
			if (MC_SINGLE_BEAT) begin
				assert (!f_read_bypassed || mc_prefer_read) ;
				assert (!f_write_bypassed || !mc_prefer_read) ;
				assert (!(((ip_awvalid && ip_awready) && ip_arvalid) && ip_arready)) ;
				assert ((aw_state == 4'd0) || (ar_state == 4'd0)) ;
				assert (!mc_awvalid || (mc_wbuffer_valid && mc_wvalid)) ;
				assert ((!ip_awready || (aw_state == 4'd0)) || aw_retiring) ;
				assert ((!ip_arready || (ar_state == 4'd0)) || ar_retiring) ;
				assert ((!ip_awready || (ar_state == 4'd0)) || ar_retiring) ;
				assert ((!ip_arready || (aw_state == 4'd0)) || aw_retiring) ;
				if ((aw_available && ar_available) && (!READ_PIPELINE || (board_reads_pending == 0)))
					assert ((!(ip_awvalid || ip_arvalid) || (ip_awvalid && ip_awready)) || (ip_arvalid && ip_arready)) ;
				if (!ip_arvalid || ip_arready)
					f_read_bypassed <= 1'b0;
				else if (ip_awvalid && ip_awready) begin
					assert (!f_read_bypassed) ;
					f_read_bypassed <= 1'b1;
				end
				if (!ip_awvalid || ip_awready)
					f_write_bypassed <= 1'b0;
				else if (ip_arvalid && ip_arready) begin
					assert (!f_write_bypassed) ;
					f_write_bypassed <= 1'b1;
				end
			end
		end
	end
	always @(posedge clk)
		if (rst_n && MC_SINGLE_BEAT) begin
			assert (((!(ip_awvalid && ip_awready) || (aw_state == 4'd0)) || (aw_state == 4'd4)) || (aw_state == 4'd6)) ;
			assert (((!(ip_arvalid && ip_arready) || (ar_state == 4'd0)) || (ar_state == 4'd3)) || (ar_state == 4'd6)) ;
			assert (!mc_bready || (aw_state == 4'd4)) ;
			assert (!mc_rready || (ar_state == 4'd3)) ;
			assert ((!ip_bvalid || (aw_state == 4'd4)) || (aw_state == 4'd6)) ;
			assert ((!ip_rvalid || (ar_state == 4'd3)) || (ar_state == 4'd6)) ;
			assert (!(mc_bready && ip_bvalid)) ;
			assert (!(mc_rready && ip_rvalid)) ;
			assert (!(ip_rvalid && (ar_state == 4'd6)) || (ip_rlast == (ar_remaining == 0))) ;
		end
	initial _sv2v_0 = 0;
endmodule