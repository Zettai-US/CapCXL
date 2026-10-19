module capcxl_keyed_mem_adapter (
	clk,
	rst_n,
	req_valid,
	req_ready,
	req_address,
	req_write,
	req_data,
	rsp_valid,
	rsp_ready,
	rsp_data,
	rsp_error,
	fault,
	ip2hdm_aximm_awvalid,
	ip2hdm_aximm_awid,
	ip2hdm_aximm_awaddr,
	ip2hdm_aximm_awlen,
	ip2hdm_aximm_awregion,
	ip2hdm_aximm_awuser,
	ip2hdm_aximm_awsize,
	ip2hdm_aximm_awburst,
	ip2hdm_aximm_awprot,
	ip2hdm_aximm_awqos,
	ip2hdm_aximm_awcache,
	ip2hdm_aximm_awlock,
	hdm2ip_aximm_awready,
	ip2hdm_aximm_wvalid,
	ip2hdm_aximm_wdata,
	ip2hdm_aximm_wstrb,
	ip2hdm_aximm_wlast,
	ip2hdm_aximm_wuser,
	hdm2ip_aximm_wready,
	hdm2ip_aximm_bvalid,
	hdm2ip_aximm_bid,
	hdm2ip_aximm_buser,
	hdm2ip_aximm_bresp,
	ip2hdm_aximm_bready,
	ip2hdm_aximm_arvalid,
	ip2hdm_aximm_arid,
	ip2hdm_aximm_araddr,
	ip2hdm_aximm_arlen,
	ip2hdm_aximm_arregion,
	ip2hdm_aximm_aruser,
	ip2hdm_aximm_arsize,
	ip2hdm_aximm_arburst,
	ip2hdm_aximm_arprot,
	ip2hdm_aximm_arqos,
	ip2hdm_aximm_arcache,
	ip2hdm_aximm_arlock,
	hdm2ip_aximm_arready,
	hdm2ip_aximm_rvalid,
	hdm2ip_aximm_rlast,
	hdm2ip_aximm_rid,
	hdm2ip_aximm_rdata,
	hdm2ip_aximm_ruser,
	hdm2ip_aximm_rresp,
	ip2hdm_aximm_rready
);
	reg _sv2v_0;
	input wire clk;
	input wire rst_n;
	input wire req_valid;
	output wire req_ready;
	input wire [63:0] req_address;
	input wire req_write;
	input wire [511:0] req_data;
	output wire rsp_valid;
	input wire rsp_ready;
	output reg [511:0] rsp_data;
	output reg rsp_error;
	output reg fault;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_CHANNEL = 2;
	output reg [1:0] ip2hdm_aximm_awvalid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WAC_ID_BW = 8;
	output reg [15:0] ip2hdm_aximm_awid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WAC_ADDR_BW = 52;
	output reg [103:0] ip2hdm_aximm_awaddr;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WAC_BLEN_BW = 10;
	output reg [19:0] ip2hdm_aximm_awlen;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WAC_REGION_BW = 4;
	output reg [7:0] ip2hdm_aximm_awregion;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WAC_USER_BW = 1;
	output reg [1:0] ip2hdm_aximm_awuser;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_SIZE_WIDTH = 3;
	output reg [5:0] ip2hdm_aximm_awsize;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_BURST_WIDTH = 2;
	output reg [3:0] ip2hdm_aximm_awburst;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_PROT_WIDTH = 3;
	output reg [5:0] ip2hdm_aximm_awprot;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_QOS_WIDTH = 4;
	output reg [7:0] ip2hdm_aximm_awqos;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_CACHE_WIDTH = 4;
	output reg [7:0] ip2hdm_aximm_awcache;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_LOCK_WIDTH = 2;
	output reg [3:0] ip2hdm_aximm_awlock;
	input wire [1:0] hdm2ip_aximm_awready;
	output reg [1:0] ip2hdm_aximm_wvalid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WDC_DATA_BW = 512;
	output reg [1023:0] ip2hdm_aximm_wdata;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WDC_STRB_BW = 64;
	output reg [127:0] ip2hdm_aximm_wstrb;
	output reg [1:0] ip2hdm_aximm_wlast;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WDC_USER_BW = 1;
	output reg [1:0] ip2hdm_aximm_wuser;
	input wire [1:0] hdm2ip_aximm_wready;
	input wire [1:0] hdm2ip_aximm_bvalid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WRC_ID_BW = 8;
	input wire [15:0] hdm2ip_aximm_bid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_WRC_USER_BW = 1;
	input wire [1:0] hdm2ip_aximm_buser;
	localparam ddr_mc_top_common_pkg_MCTOP_AFU_AXI_RESP_WIDTH = 2;
	input wire [3:0] hdm2ip_aximm_bresp;
	output reg [1:0] ip2hdm_aximm_bready;
	output reg [1:0] ip2hdm_aximm_arvalid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RAC_ID_BW = 8;
	output reg [15:0] ip2hdm_aximm_arid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RAC_ADDR_BW = 52;
	output reg [103:0] ip2hdm_aximm_araddr;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RAC_BLEN_BW = 10;
	output reg [19:0] ip2hdm_aximm_arlen;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RAC_REGION_BW = 4;
	output reg [7:0] ip2hdm_aximm_arregion;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RAC_USER_BW = 1;
	output reg [1:0] ip2hdm_aximm_aruser;
	output reg [5:0] ip2hdm_aximm_arsize;
	output reg [3:0] ip2hdm_aximm_arburst;
	output reg [5:0] ip2hdm_aximm_arprot;
	output reg [7:0] ip2hdm_aximm_arqos;
	output reg [7:0] ip2hdm_aximm_arcache;
	output reg [3:0] ip2hdm_aximm_arlock;
	input wire [1:0] hdm2ip_aximm_arready;
	input wire [1:0] hdm2ip_aximm_rvalid;
	input wire [1:0] hdm2ip_aximm_rlast;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RRC_ID_BW = 8;
	input wire [15:0] hdm2ip_aximm_rid;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RRC_DATA_BW = 512;
	input wire [1023:0] hdm2ip_aximm_rdata;
	localparam ddr_mc_top_common_pkg_MCTOP_MC_AXI_RRC_USER_BW = 1;
	input wire [1:0] hdm2ip_aximm_ruser;
	input wire [3:0] hdm2ip_aximm_rresp;
	output reg [1:0] ip2hdm_aximm_rready;
	reg [1:0] state;
	reg [51:0] address_q;
	reg [511:0] data_q;
	reg write_q;
	reg channel_q;
	reg aw_sent;
	reg w_sent;
	reg [7:0] id_q;
	reg [7:0] next_id;
	assign req_ready = (rst_n && (state == 2'd0)) && !fault;
	assign rsp_valid = state == 2'd3;
	always @(*) begin
		if (_sv2v_0)
			;
		ip2hdm_aximm_awvalid = 1'sb0;
		ip2hdm_aximm_awid = 1'sb0;
		ip2hdm_aximm_awaddr = 1'sb0;
		ip2hdm_aximm_awlen = 1'sb0;
		ip2hdm_aximm_awregion = 1'sb0;
		ip2hdm_aximm_awuser = 1'sb0;
		ip2hdm_aximm_awsize = 1'sb0;
		ip2hdm_aximm_awburst = 1'sb0;
		ip2hdm_aximm_awprot = 1'sb0;
		ip2hdm_aximm_awqos = 1'sb0;
		ip2hdm_aximm_awcache = 1'sb0;
		ip2hdm_aximm_awlock = 1'sb0;
		ip2hdm_aximm_wvalid = 1'sb0;
		ip2hdm_aximm_wdata = 1'sb0;
		ip2hdm_aximm_wstrb = 1'sb0;
		ip2hdm_aximm_wlast = 1'sb0;
		ip2hdm_aximm_wuser = 1'sb0;
		ip2hdm_aximm_bready = 1'sb0;
		ip2hdm_aximm_arvalid = 1'sb0;
		ip2hdm_aximm_arid = 1'sb0;
		ip2hdm_aximm_araddr = 1'sb0;
		ip2hdm_aximm_arlen = 1'sb0;
		ip2hdm_aximm_arregion = 1'sb0;
		ip2hdm_aximm_aruser = 1'sb0;
		ip2hdm_aximm_arsize = 1'sb0;
		ip2hdm_aximm_arburst = 1'sb0;
		ip2hdm_aximm_arprot = 1'sb0;
		ip2hdm_aximm_arqos = 1'sb0;
		ip2hdm_aximm_arcache = 1'sb0;
		ip2hdm_aximm_arlock = 1'sb0;
		ip2hdm_aximm_rready = 1'sb0;
		begin : sv2v_autoblock_1
			reg signed [31:0] c;
			for (c = 0; c < 2; c = c + 1)
				begin
					ip2hdm_aximm_awaddr[c * 52+:52] = address_q;
					ip2hdm_aximm_araddr[c * 52+:52] = address_q;
					ip2hdm_aximm_awid[c * 8+:8] = id_q;
					ip2hdm_aximm_arid[c * 8+:8] = id_q;
					ip2hdm_aximm_awsize[c * 3+:3] = 6;
					ip2hdm_aximm_arsize[c * 3+:3] = 6;
					ip2hdm_aximm_awburst[c * 2+:2] = 1;
					ip2hdm_aximm_arburst[c * 2+:2] = 1;
					ip2hdm_aximm_wdata[c * 512+:512] = data_q;
					ip2hdm_aximm_wstrb[c * 64+:64] = 1'sb1;
					ip2hdm_aximm_wlast[c] = 1;
				end
		end
		if (state == 2'd1) begin
			if (write_q) begin
				ip2hdm_aximm_awvalid[channel_q] = !aw_sent;
				ip2hdm_aximm_wvalid[channel_q] = !w_sent;
			end
			else
				ip2hdm_aximm_arvalid[channel_q] = 1;
		end
		if (state == 2'd2) begin
			ip2hdm_aximm_bready[channel_q] = write_q;
			ip2hdm_aximm_rready[channel_q] = !write_q;
		end
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			state <= 2'd0;
			address_q <= 0;
			data_q <= 0;
			write_q <= 0;
			channel_q <= 0;
			aw_sent <= 0;
			w_sent <= 0;
			id_q <= 0;
			next_id <= 0;
			rsp_data <= 0;
			rsp_error <= 0;
			fault <= 0;
		end
		else
			case (state)
				2'd0:
					if (req_valid && req_ready) begin
						address_q <= req_address[51:0];
						data_q <= req_data;
						write_q <= req_write;
						channel_q <= req_address[6];
						id_q <= next_id;
						next_id <= next_id + 1'b1;
						aw_sent <= 0;
						w_sent <= 0;
						rsp_data <= 0;
						rsp_error <= 0;
						if ((req_address[63:52] != 0) || (req_address[5:0] != 0)) begin
							rsp_error <= 1;
							state <= 2'd3;
						end
						else
							state <= 2'd1;
					end
				2'd1:
					if (write_q) begin
						if (hdm2ip_aximm_awready[channel_q])
							aw_sent <= 1;
						if (hdm2ip_aximm_wready[channel_q])
							w_sent <= 1;
						if ((aw_sent || hdm2ip_aximm_awready[channel_q]) && (w_sent || hdm2ip_aximm_wready[channel_q]))
							state <= 2'd2;
					end
					else if (hdm2ip_aximm_arready[channel_q])
						state <= 2'd2;
				2'd2:
					if (write_q && hdm2ip_aximm_bvalid[channel_q]) begin
						rsp_error <= ((hdm2ip_aximm_bresp[channel_q * 2+:2] != 0) || (hdm2ip_aximm_bid[channel_q * 8+:8] != id_q)) || hdm2ip_aximm_buser[channel_q+:1];
						if (hdm2ip_aximm_bid[channel_q * 8+:8] != id_q)
							fault <= 1;
						state <= 2'd3;
					end
					else if (!write_q && hdm2ip_aximm_rvalid[channel_q]) begin
						if ((hdm2ip_aximm_rid[channel_q * 8+:8] != id_q) || !hdm2ip_aximm_rlast[channel_q]) begin
							fault <= 1;
							rsp_error <= 1;
							rsp_data <= 0;
						end
						else if ((hdm2ip_aximm_rresp[channel_q * 2+:2] != 0) || hdm2ip_aximm_ruser[channel_q * ddr_mc_top_common_pkg_MCTOP_MC_AXI_RRC_USER_BW+:ddr_mc_top_common_pkg_MCTOP_MC_AXI_RRC_USER_BW]) begin
							rsp_error <= 1;
							rsp_data <= 0;
						end
						else
							rsp_data <= hdm2ip_aximm_rdata[channel_q * 512+:512];
						state <= 2'd3;
					end
				2'd3:
					if (rsp_ready)
						state <= 2'd0;
				default: begin
					fault <= 1;
					rsp_error <= 1;
					rsp_data <= 0;
					state <= 2'd3;
				end
			endcase
	initial _sv2v_0 = 0;
endmodule
