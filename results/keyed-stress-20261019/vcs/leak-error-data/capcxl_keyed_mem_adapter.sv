`timescale 1ns/1ps
// Single-outstanding, full-line bridge into the actual two-stripe mc_top AXI
// interface. Physical address bit 6 chooses the stripe; address/key identity
// is never encoded by inventing PA aliases. No native CXL hard IP is included.
module capcxl_keyed_mem_adapter (
  input logic clk, rst_n,
  input logic req_valid,
  output logic req_ready,
  input logic [63:0] req_address,
  input logic req_write,
  input logic [511:0] req_data,
  output logic rsp_valid,
  input logic rsp_ready,
  output logic [511:0] rsp_data,
  output logic rsp_error, fault,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         ip2hdm_aximm_awvalid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ID_BW-1:0]      ip2hdm_aximm_awid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ADDR_BW-1:0]    ip2hdm_aximm_awaddr,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_BLEN_BW-1:0]    ip2hdm_aximm_awlen,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_REGION_BW-1:0]  ip2hdm_aximm_awregion,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_USER_BW-1:0]    ip2hdm_aximm_awuser,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    ip2hdm_aximm_awsize,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   ip2hdm_aximm_awburst,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    ip2hdm_aximm_awprot,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     ip2hdm_aximm_awqos,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   ip2hdm_aximm_awcache,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    ip2hdm_aximm_awlock,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         hdm2ip_aximm_awready,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       ip2hdm_aximm_wvalid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_DATA_BW-1:0]  ip2hdm_aximm_wdata,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_STRB_BW-1:0]  ip2hdm_aximm_wstrb,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       ip2hdm_aximm_wlast,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_USER_BW-1:0]  ip2hdm_aximm_wuser,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       hdm2ip_aximm_wready,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       hdm2ip_aximm_bvalid,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_ID_BW-1:0]    hdm2ip_aximm_bid,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_USER_BW-1:0]  hdm2ip_aximm_buser,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  hdm2ip_aximm_bresp,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       ip2hdm_aximm_bready,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         ip2hdm_aximm_arvalid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ID_BW-1:0]      ip2hdm_aximm_arid,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ADDR_BW-1:0]    ip2hdm_aximm_araddr,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_BLEN_BW-1:0]    ip2hdm_aximm_arlen,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_REGION_BW-1:0]  ip2hdm_aximm_arregion,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_USER_BW-1:0]    ip2hdm_aximm_aruser,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    ip2hdm_aximm_arsize,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   ip2hdm_aximm_arburst,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    ip2hdm_aximm_arprot,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     ip2hdm_aximm_arqos,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   ip2hdm_aximm_arcache,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    ip2hdm_aximm_arlock,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         hdm2ip_aximm_arready,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       hdm2ip_aximm_rvalid,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       hdm2ip_aximm_rlast,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_ID_BW-1:0]    hdm2ip_aximm_rid,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_DATA_BW-1:0]  hdm2ip_aximm_rdata,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_USER_BW-1:0]  hdm2ip_aximm_ruser,
  input logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  hdm2ip_aximm_rresp,
  output logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       ip2hdm_aximm_rready
);
  typedef enum logic [1:0] {IDLE, SEND, WAIT_RESPONSE, RESPONSE} state_t;
  state_t state;
  logic [51:0] address_q;
  logic [511:0] data_q;
  logic write_q, channel_q, aw_sent, w_sent;
  logic [7:0] id_q, next_id;
  assign req_ready=rst_n && state==IDLE && !fault;
  assign rsp_valid=state==RESPONSE;
  always_comb begin
    ip2hdm_aximm_awvalid='0;
    ip2hdm_aximm_awid='0;
    ip2hdm_aximm_awaddr='0;
    ip2hdm_aximm_awlen='0;
    ip2hdm_aximm_awregion='0;
    ip2hdm_aximm_awuser='0;
    ip2hdm_aximm_awsize='0;
    ip2hdm_aximm_awburst='0;
    ip2hdm_aximm_awprot='0;
    ip2hdm_aximm_awqos='0;
    ip2hdm_aximm_awcache='0;
    ip2hdm_aximm_awlock='0;
    ip2hdm_aximm_wvalid='0;
    ip2hdm_aximm_wdata='0;
    ip2hdm_aximm_wstrb='0;
    ip2hdm_aximm_wlast='0;
    ip2hdm_aximm_wuser='0;
    ip2hdm_aximm_bready='0;
    ip2hdm_aximm_arvalid='0;
    ip2hdm_aximm_arid='0;
    ip2hdm_aximm_araddr='0;
    ip2hdm_aximm_arlen='0;
    ip2hdm_aximm_arregion='0;
    ip2hdm_aximm_aruser='0;
    ip2hdm_aximm_arsize='0;
    ip2hdm_aximm_arburst='0;
    ip2hdm_aximm_arprot='0;
    ip2hdm_aximm_arqos='0;
    ip2hdm_aximm_arcache='0;
    ip2hdm_aximm_arlock='0;
    ip2hdm_aximm_rready='0;
    for(int c=0;c<2;c++) begin
      ip2hdm_aximm_awaddr[c]=address_q; ip2hdm_aximm_araddr[c]=address_q;
      ip2hdm_aximm_awid[c]=id_q; ip2hdm_aximm_arid[c]=id_q;
      ip2hdm_aximm_awsize[c]=6; ip2hdm_aximm_arsize[c]=6;
      ip2hdm_aximm_awburst[c]=1; ip2hdm_aximm_arburst[c]=1;
      ip2hdm_aximm_wdata[c]=data_q; ip2hdm_aximm_wstrb[c]='1; ip2hdm_aximm_wlast[c]=1;
    end
    if(state==SEND) begin
      if(write_q) begin
        ip2hdm_aximm_awvalid[channel_q]=!aw_sent;
        ip2hdm_aximm_wvalid[channel_q]=!w_sent;
      end else ip2hdm_aximm_arvalid[channel_q]=1;
    end
    if(state==WAIT_RESPONSE) begin
      ip2hdm_aximm_bready[channel_q]=write_q;
      ip2hdm_aximm_rready[channel_q]=!write_q;
    end
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      state<=IDLE; address_q<=0; data_q<=0; write_q<=0; channel_q<=0;
      aw_sent<=0; w_sent<=0; id_q<=0; next_id<=0;
      rsp_data<=0; rsp_error<=0; fault<=0;
    end else case(state)
      IDLE: if(req_valid && req_ready) begin
        address_q<=req_address[51:0]; data_q<=req_data; write_q<=req_write;
        channel_q<=req_address[6]; id_q<=next_id; next_id<=next_id+1'b1;
        aw_sent<=0; w_sent<=0; rsp_data<=0; rsp_error<=0;
        if(req_address[63:52]!=0 || req_address[5:0]!=0) begin rsp_error<=1; state<=RESPONSE; end
        else state<=SEND;
      end
      SEND: begin
        if(write_q) begin
          if(hdm2ip_aximm_awready[channel_q]) aw_sent<=1;
          if(hdm2ip_aximm_wready[channel_q]) w_sent<=1;
          if((aw_sent || hdm2ip_aximm_awready[channel_q]) &&
             (w_sent || hdm2ip_aximm_wready[channel_q])) state<=WAIT_RESPONSE;
        end else if(hdm2ip_aximm_arready[channel_q]) state<=WAIT_RESPONSE;
      end
      WAIT_RESPONSE: begin
        if(write_q && hdm2ip_aximm_bvalid[channel_q]) begin
          rsp_error<=hdm2ip_aximm_bresp[channel_q]!=0 || hdm2ip_aximm_bid[channel_q]!=id_q || hdm2ip_aximm_buser[channel_q];
          if(hdm2ip_aximm_bid[channel_q]!=id_q) fault<=1;
          state<=RESPONSE;
        end else if(!write_q && hdm2ip_aximm_rvalid[channel_q]) begin
          if(hdm2ip_aximm_rid[channel_q]!=id_q || !hdm2ip_aximm_rlast[channel_q]) begin
            fault<=1; rsp_error<=1; rsp_data<=hdm2ip_aximm_rdata[channel_q];
          end else if(hdm2ip_aximm_rresp[channel_q]!=0 || hdm2ip_aximm_ruser[channel_q]) begin
            rsp_error<=1; rsp_data<=hdm2ip_aximm_rdata[channel_q];
          end else rsp_data<=hdm2ip_aximm_rdata[channel_q];
          state<=RESPONSE;
        end
      end
      RESPONSE: if(rsp_ready) state<=IDLE;
      default: begin fault<=1; rsp_error<=1; rsp_data<=hdm2ip_aximm_rdata[channel_q]; state<=RESPONSE; end
    endcase
  end
endmodule
