logic object_hold, object_idle;
logic [15:0] object_csr_address;
logic object_csr_read, object_csr_write, object_csr_readdatavalid;
logic [63:0] object_csr_writedata, object_csr_readdata;
logic [7:0] object_csr_byteenable;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         object_mc_ip2hdm_aximm_awvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ID_BW-1:0]      object_mc_ip2hdm_aximm_awid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ADDR_BW-1:0]    object_mc_ip2hdm_aximm_awaddr;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_BLEN_BW-1:0]    object_mc_ip2hdm_aximm_awlen;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_REGION_BW-1:0]  object_mc_ip2hdm_aximm_awregion;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_USER_BW-1:0]    object_mc_ip2hdm_aximm_awuser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    object_mc_ip2hdm_aximm_awsize;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   object_mc_ip2hdm_aximm_awburst;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    object_mc_ip2hdm_aximm_awprot;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     object_mc_ip2hdm_aximm_awqos;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   object_mc_ip2hdm_aximm_awcache;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    object_mc_ip2hdm_aximm_awlock;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         object_mc_hdm2ip_aximm_awready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_ip2hdm_aximm_wvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_DATA_BW-1:0]  object_mc_ip2hdm_aximm_wdata;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_STRB_BW-1:0]  object_mc_ip2hdm_aximm_wstrb;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_ip2hdm_aximm_wlast;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_USER_BW-1:0]  object_mc_ip2hdm_aximm_wuser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_hdm2ip_aximm_wready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_hdm2ip_aximm_bvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_ID_BW-1:0]    object_mc_hdm2ip_aximm_bid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_USER_BW-1:0]  object_mc_hdm2ip_aximm_buser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  object_mc_hdm2ip_aximm_bresp;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_ip2hdm_aximm_bready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         object_mc_ip2hdm_aximm_arvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ID_BW-1:0]      object_mc_ip2hdm_aximm_arid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ADDR_BW-1:0]    object_mc_ip2hdm_aximm_araddr;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_BLEN_BW-1:0]    object_mc_ip2hdm_aximm_arlen;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_REGION_BW-1:0]  object_mc_ip2hdm_aximm_arregion;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_USER_BW-1:0]    object_mc_ip2hdm_aximm_aruser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    object_mc_ip2hdm_aximm_arsize;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   object_mc_ip2hdm_aximm_arburst;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    object_mc_ip2hdm_aximm_arprot;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     object_mc_ip2hdm_aximm_arqos;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   object_mc_ip2hdm_aximm_arcache;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    object_mc_ip2hdm_aximm_arlock;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         object_mc_hdm2ip_aximm_arready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_hdm2ip_aximm_rvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_hdm2ip_aximm_rlast;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_ID_BW-1:0]    object_mc_hdm2ip_aximm_rid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_DATA_BW-1:0]  object_mc_hdm2ip_aximm_rdata;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_USER_BW-1:0]  object_mc_hdm2ip_aximm_ruser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  object_mc_hdm2ip_aximm_rresp;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       object_mc_ip2hdm_aximm_rready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         dut_ip2hdm_aximm_awvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ID_BW-1:0]      dut_ip2hdm_aximm_awid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_ADDR_BW-1:0]    dut_ip2hdm_aximm_awaddr;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_BLEN_BW-1:0]    dut_ip2hdm_aximm_awlen;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_REGION_BW-1:0]  dut_ip2hdm_aximm_awregion;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WAC_USER_BW-1:0]    dut_ip2hdm_aximm_awuser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    dut_ip2hdm_aximm_awsize;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   dut_ip2hdm_aximm_awburst;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    dut_ip2hdm_aximm_awprot;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     dut_ip2hdm_aximm_awqos;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   dut_ip2hdm_aximm_awcache;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    dut_ip2hdm_aximm_awlock;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         dut_hdm2ip_aximm_awready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_ip2hdm_aximm_wvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_DATA_BW-1:0]  dut_ip2hdm_aximm_wdata;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_STRB_BW-1:0]  dut_ip2hdm_aximm_wstrb;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_ip2hdm_aximm_wlast;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WDC_USER_BW-1:0]  dut_ip2hdm_aximm_wuser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_hdm2ip_aximm_wready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_hdm2ip_aximm_bvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_ID_BW-1:0]    dut_hdm2ip_aximm_bid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_WRC_USER_BW-1:0]  dut_hdm2ip_aximm_buser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  dut_hdm2ip_aximm_bresp;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_ip2hdm_aximm_bready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         dut_ip2hdm_aximm_arvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ID_BW-1:0]      dut_ip2hdm_aximm_arid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_ADDR_BW-1:0]    dut_ip2hdm_aximm_araddr;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_BLEN_BW-1:0]    dut_ip2hdm_aximm_arlen;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_REGION_BW-1:0]  dut_ip2hdm_aximm_arregion;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RAC_USER_BW-1:0]    dut_ip2hdm_aximm_aruser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_SIZE_WIDTH-1:0]    dut_ip2hdm_aximm_arsize;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_BURST_WIDTH-1:0]   dut_ip2hdm_aximm_arburst;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_PROT_WIDTH-1:0]    dut_ip2hdm_aximm_arprot;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_QOS_WIDTH-1:0]     dut_ip2hdm_aximm_arqos;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_CACHE_WIDTH-1:0]   dut_ip2hdm_aximm_arcache;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_LOCK_WIDTH-1:0]    dut_ip2hdm_aximm_arlock;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                         dut_hdm2ip_aximm_arready;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_hdm2ip_aximm_rvalid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_hdm2ip_aximm_rlast;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_ID_BW-1:0]    dut_hdm2ip_aximm_rid;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_DATA_BW-1:0]  dut_hdm2ip_aximm_rdata;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_MC_AXI_RRC_USER_BW-1:0]  dut_hdm2ip_aximm_ruser;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0][ddr_mc_top_common_pkg::MCTOP_AFU_AXI_RESP_WIDTH-1:0]  dut_hdm2ip_aximm_rresp;
logic [ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL-1:0]                                                       dut_ip2hdm_aximm_rready;
mc_top #(.REG_ON_REQFIFO_INPUT_EN(1)) dut (.ip2hdm_aximm_awvalid(object_mc_ip2hdm_aximm_awvalid), .ip2hdm_aximm_awid(object_mc_ip2hdm_aximm_awid), .ip2hdm_aximm_awaddr(object_mc_ip2hdm_aximm_awaddr), .ip2hdm_aximm_awlen(object_mc_ip2hdm_aximm_awlen), .ip2hdm_aximm_awregion(object_mc_ip2hdm_aximm_awregion), .ip2hdm_aximm_awuser(object_mc_ip2hdm_aximm_awuser), .ip2hdm_aximm_awsize(object_mc_ip2hdm_aximm_awsize), .ip2hdm_aximm_awburst(object_mc_ip2hdm_aximm_awburst), .ip2hdm_aximm_awprot(object_mc_ip2hdm_aximm_awprot), .ip2hdm_aximm_awqos(object_mc_ip2hdm_aximm_awqos), .ip2hdm_aximm_awcache(object_mc_ip2hdm_aximm_awcache), .ip2hdm_aximm_awlock(object_mc_ip2hdm_aximm_awlock), .hdm2ip_aximm_awready(object_mc_hdm2ip_aximm_awready), .ip2hdm_aximm_wvalid(object_mc_ip2hdm_aximm_wvalid), .ip2hdm_aximm_wdata(object_mc_ip2hdm_aximm_wdata), .ip2hdm_aximm_wstrb(object_mc_ip2hdm_aximm_wstrb), .ip2hdm_aximm_wlast(object_mc_ip2hdm_aximm_wlast), .ip2hdm_aximm_wuser(object_mc_ip2hdm_aximm_wuser), .hdm2ip_aximm_wready(object_mc_hdm2ip_aximm_wready), .hdm2ip_aximm_bvalid(object_mc_hdm2ip_aximm_bvalid), .hdm2ip_aximm_bid(object_mc_hdm2ip_aximm_bid), .hdm2ip_aximm_buser(object_mc_hdm2ip_aximm_buser), .hdm2ip_aximm_bresp(object_mc_hdm2ip_aximm_bresp), .ip2hdm_aximm_bready(object_mc_ip2hdm_aximm_bready), .ip2hdm_aximm_arvalid(object_mc_ip2hdm_aximm_arvalid), .ip2hdm_aximm_arid(object_mc_ip2hdm_aximm_arid), .ip2hdm_aximm_araddr(object_mc_ip2hdm_aximm_araddr), .ip2hdm_aximm_arlen(object_mc_ip2hdm_aximm_arlen), .ip2hdm_aximm_arregion(object_mc_ip2hdm_aximm_arregion), .ip2hdm_aximm_aruser(object_mc_ip2hdm_aximm_aruser), .ip2hdm_aximm_arsize(object_mc_ip2hdm_aximm_arsize), .ip2hdm_aximm_arburst(object_mc_ip2hdm_aximm_arburst), .ip2hdm_aximm_arprot(object_mc_ip2hdm_aximm_arprot), .ip2hdm_aximm_arqos(object_mc_ip2hdm_aximm_arqos), .ip2hdm_aximm_arcache(object_mc_ip2hdm_aximm_arcache), .ip2hdm_aximm_arlock(object_mc_ip2hdm_aximm_arlock), .hdm2ip_aximm_arready(object_mc_hdm2ip_aximm_arready), .hdm2ip_aximm_rvalid(object_mc_hdm2ip_aximm_rvalid), .hdm2ip_aximm_rlast(object_mc_hdm2ip_aximm_rlast), .hdm2ip_aximm_rid(object_mc_hdm2ip_aximm_rid), .hdm2ip_aximm_rdata(object_mc_hdm2ip_aximm_rdata), .hdm2ip_aximm_ruser(object_mc_hdm2ip_aximm_ruser), .hdm2ip_aximm_rresp(object_mc_hdm2ip_aximm_rresp), .ip2hdm_aximm_rready(object_mc_ip2hdm_aximm_rready), .*);
logic [15:0] routed_sat_address;
logic routed_sat_read, routed_sat_write, routed_sat_readdatavalid, routed_sat_waitrequest;
logic [63:0] routed_sat_writedata, routed_sat_readdata;
capcxl_cafu_avmm_router #(.NATIVE_MEMORY(1), .OBJECT_DIRECTORY(1), .MAPPING_WINDOWS(1), .MEMORY_BYTES(64'd34359738368)) csr_router (
 .memory_ready(mc_sr_status_ipclk[0] == 5'b11110 && mc_sr_status_ipclk[1] == 5'b11110),
 .memory_idle((&memory_idle) && object_idle), .memory_pause(memory_pause), .memory_hdm_enable(memory_hdm_enable),
 .memory_base(memory_base), .memory_size(memory_size), .memory_cap(memory_cap),
 .clk(ipclk), .rst_n(ipresetn), .cafu2ip_csr0_cfg_if(), .ip2cafu_csr0_cfg_if(7'b0),
 .ip_address((native_cfg_write || native_cfg_read) ? native_cfg_address : {6'h1c, sat_cfg_address}), .ip_read(native_cfg_read), .ip_write(sat_cfg_write || native_cfg_write),
 .ip_writedata(native_cfg_write ? native_cfg_writedata : sat_cfg_writedata), .ip_byteenable(native_cfg_write ? native_cfg_be : 8'hff),
 .ip_waitrequest(), .ip_readdata(native_cfg_readdata), .ip_readdatavalid(native_cfg_readdatavalid),
 .ceu_address(object_csr_address), .ceu_read(object_csr_read), .ceu_write(object_csr_write), .ceu_writedata(object_csr_writedata), .ceu_byteenable(object_csr_byteenable),
 .ceu_readdata(object_csr_readdata), .ceu_readdatavalid(object_csr_readdatavalid), .ceu_waitrequest(1'b0),
 .sat_address(routed_sat_address), .sat_read(routed_sat_read),
 .sat_write(routed_sat_write), .sat_writedata(routed_sat_writedata),
 .sat_readdata(routed_sat_readdata), .sat_readdatavalid(routed_sat_readdatavalid),
 .sat_waitrequest(routed_sat_waitrequest));
capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1), .MEMORY_POLICY(1), .MC_READ_DEPTH(1), .SAT_LOOKUP_CACHE_ENTRIES(0)) sat0 (.clk(ipclk),
.rst_n(ipresetn),
.host_id(16'd1),
.sat_cfg_address(routed_sat_address),
.sat_cfg_write(routed_sat_write),
.sat_cfg_read(routed_sat_read),
.sat_cfg_writedata(routed_sat_writedata),
.sat_cfg_readdata(),
.sat_cfg_readdatavalid(),
.sat_cfg_waitrequest(),
.violation_irq(),
.ip_awvalid(ip2hdm_aximm_awvalid[0]),
.mc_awvalid(dut_ip2hdm_aximm_awvalid[0]),
.ip_awid(ip2hdm_aximm_awid[0]),
.mc_awid(dut_ip2hdm_aximm_awid[0]),
.ip_awaddr(ip2hdm_aximm_awaddr[0]),
.mc_awaddr(dut_ip2hdm_aximm_awaddr[0]),
.ip_awlen(ip2hdm_aximm_awlen[0]),
.mc_awlen(dut_ip2hdm_aximm_awlen[0]),
.ip_awregion(ip2hdm_aximm_awregion[0]),
.mc_awregion(dut_ip2hdm_aximm_awregion[0]),
.ip_awuser(ip2hdm_aximm_awuser[0]),
.mc_awuser(dut_ip2hdm_aximm_awuser[0]),
.ip_awsize(ip2hdm_aximm_awsize[0]),
.mc_awsize(dut_ip2hdm_aximm_awsize[0]),
.ip_awburst(ip2hdm_aximm_awburst[0]),
.mc_awburst(dut_ip2hdm_aximm_awburst[0]),
.ip_awprot(ip2hdm_aximm_awprot[0]),
.mc_awprot(dut_ip2hdm_aximm_awprot[0]),
.ip_awqos(ip2hdm_aximm_awqos[0]),
.mc_awqos(dut_ip2hdm_aximm_awqos[0]),
.ip_awcache(ip2hdm_aximm_awcache[0]),
.mc_awcache(dut_ip2hdm_aximm_awcache[0]),
.ip_awlock(ip2hdm_aximm_awlock[0]),
.mc_awlock(dut_ip2hdm_aximm_awlock[0]),
.ip_awready(hdm2ip_aximm_awready[0]),
.mc_awready(dut_hdm2ip_aximm_awready[0]),
.ip_wvalid(ip2hdm_aximm_wvalid[0]),
.mc_wvalid(dut_ip2hdm_aximm_wvalid[0]),
.ip_wdata(ip2hdm_aximm_wdata[0]),
.mc_wdata(dut_ip2hdm_aximm_wdata[0]),
.ip_wstrb(ip2hdm_aximm_wstrb[0]),
.mc_wstrb(dut_ip2hdm_aximm_wstrb[0]),
.ip_wlast(ip2hdm_aximm_wlast[0]),
.mc_wlast(dut_ip2hdm_aximm_wlast[0]),
.ip_wuser(ip2hdm_aximm_wuser[0]),
.mc_wuser(dut_ip2hdm_aximm_wuser[0]),
.ip_wready(hdm2ip_aximm_wready[0]),
.mc_wready(dut_hdm2ip_aximm_wready[0]),
.ip_bvalid(hdm2ip_aximm_bvalid[0]),
.mc_bvalid(dut_hdm2ip_aximm_bvalid[0]),
.ip_bid(hdm2ip_aximm_bid[0]),
.mc_bid(dut_hdm2ip_aximm_bid[0]),
.ip_buser(hdm2ip_aximm_buser[0]),
.mc_buser(dut_hdm2ip_aximm_buser[0]),
.ip_bresp(hdm2ip_aximm_bresp[0]),
.mc_bresp(dut_hdm2ip_aximm_bresp[0]),
.ip_bready(ip2hdm_aximm_bready[0]),
.mc_bready(dut_ip2hdm_aximm_bready[0]),
.ip_arvalid(ip2hdm_aximm_arvalid[0]),
.mc_arvalid(dut_ip2hdm_aximm_arvalid[0]),
.ip_arid(ip2hdm_aximm_arid[0]),
.mc_arid(dut_ip2hdm_aximm_arid[0]),
.ip_araddr(ip2hdm_aximm_araddr[0]),
.mc_araddr(dut_ip2hdm_aximm_araddr[0]),
.ip_arlen(ip2hdm_aximm_arlen[0]),
.mc_arlen(dut_ip2hdm_aximm_arlen[0]),
.ip_arregion(ip2hdm_aximm_arregion[0]),
.mc_arregion(dut_ip2hdm_aximm_arregion[0]),
.ip_aruser(ip2hdm_aximm_aruser[0]),
.mc_aruser(dut_ip2hdm_aximm_aruser[0]),
.ip_arsize(ip2hdm_aximm_arsize[0]),
.mc_arsize(dut_ip2hdm_aximm_arsize[0]),
.ip_arburst(ip2hdm_aximm_arburst[0]),
.mc_arburst(dut_ip2hdm_aximm_arburst[0]),
.ip_arprot(ip2hdm_aximm_arprot[0]),
.mc_arprot(dut_ip2hdm_aximm_arprot[0]),
.ip_arqos(ip2hdm_aximm_arqos[0]),
.mc_arqos(dut_ip2hdm_aximm_arqos[0]),
.ip_arcache(ip2hdm_aximm_arcache[0]),
.mc_arcache(dut_ip2hdm_aximm_arcache[0]),
.ip_arlock(ip2hdm_aximm_arlock[0]),
.mc_arlock(dut_ip2hdm_aximm_arlock[0]),
.ip_arready(hdm2ip_aximm_arready[0]),
.mc_arready(dut_hdm2ip_aximm_arready[0]),
.ip_rvalid(hdm2ip_aximm_rvalid[0]),
.mc_rvalid(dut_hdm2ip_aximm_rvalid[0]),
.ip_rlast(hdm2ip_aximm_rlast[0]),
.mc_rlast(dut_hdm2ip_aximm_rlast[0]),
.ip_rid(hdm2ip_aximm_rid[0]),
.mc_rid(dut_hdm2ip_aximm_rid[0]),
.ip_rdata(hdm2ip_aximm_rdata[0]),
.mc_rdata(dut_hdm2ip_aximm_rdata[0]),
.ip_ruser(hdm2ip_aximm_ruser[0]),
.mc_ruser(dut_hdm2ip_aximm_ruser[0]),
.ip_rresp(hdm2ip_aximm_rresp[0]),
.mc_rresp(dut_hdm2ip_aximm_rresp[0]),
.ip_rready(ip2hdm_aximm_rready[0]),
.mc_rready(dut_ip2hdm_aximm_rready[0]),
.memory_pause(memory_pause || object_hold),
.memory_hdm_enable,
.memory_base,
.memory_size,
.memory_cap,
.memory_idle(memory_idle[0]));
capcxl_sat_interceptor #(.MC_SINGLE_BEAT(1), .MEMORY_POLICY(1), .MC_READ_DEPTH(1), .SAT_LOOKUP_CACHE_ENTRIES(0)) sat1 (.clk(ipclk),
.rst_n(ipresetn),
.host_id(16'd1),
.sat_cfg_address(routed_sat_address),
.sat_cfg_write(routed_sat_write),
.sat_cfg_read(routed_sat_read),
.sat_cfg_writedata(routed_sat_writedata),
.sat_cfg_readdata(routed_sat_readdata),
.sat_cfg_readdatavalid(routed_sat_readdatavalid),
.sat_cfg_waitrequest(routed_sat_waitrequest),
.violation_irq(sat_violation),
.ip_awvalid(ip2hdm_aximm_awvalid[1]),
.mc_awvalid(dut_ip2hdm_aximm_awvalid[1]),
.ip_awid(ip2hdm_aximm_awid[1]),
.mc_awid(dut_ip2hdm_aximm_awid[1]),
.ip_awaddr(ip2hdm_aximm_awaddr[1]),
.mc_awaddr(dut_ip2hdm_aximm_awaddr[1]),
.ip_awlen(ip2hdm_aximm_awlen[1]),
.mc_awlen(dut_ip2hdm_aximm_awlen[1]),
.ip_awregion(ip2hdm_aximm_awregion[1]),
.mc_awregion(dut_ip2hdm_aximm_awregion[1]),
.ip_awuser(ip2hdm_aximm_awuser[1]),
.mc_awuser(dut_ip2hdm_aximm_awuser[1]),
.ip_awsize(ip2hdm_aximm_awsize[1]),
.mc_awsize(dut_ip2hdm_aximm_awsize[1]),
.ip_awburst(ip2hdm_aximm_awburst[1]),
.mc_awburst(dut_ip2hdm_aximm_awburst[1]),
.ip_awprot(ip2hdm_aximm_awprot[1]),
.mc_awprot(dut_ip2hdm_aximm_awprot[1]),
.ip_awqos(ip2hdm_aximm_awqos[1]),
.mc_awqos(dut_ip2hdm_aximm_awqos[1]),
.ip_awcache(ip2hdm_aximm_awcache[1]),
.mc_awcache(dut_ip2hdm_aximm_awcache[1]),
.ip_awlock(ip2hdm_aximm_awlock[1]),
.mc_awlock(dut_ip2hdm_aximm_awlock[1]),
.ip_awready(hdm2ip_aximm_awready[1]),
.mc_awready(dut_hdm2ip_aximm_awready[1]),
.ip_wvalid(ip2hdm_aximm_wvalid[1]),
.mc_wvalid(dut_ip2hdm_aximm_wvalid[1]),
.ip_wdata(ip2hdm_aximm_wdata[1]),
.mc_wdata(dut_ip2hdm_aximm_wdata[1]),
.ip_wstrb(ip2hdm_aximm_wstrb[1]),
.mc_wstrb(dut_ip2hdm_aximm_wstrb[1]),
.ip_wlast(ip2hdm_aximm_wlast[1]),
.mc_wlast(dut_ip2hdm_aximm_wlast[1]),
.ip_wuser(ip2hdm_aximm_wuser[1]),
.mc_wuser(dut_ip2hdm_aximm_wuser[1]),
.ip_wready(hdm2ip_aximm_wready[1]),
.mc_wready(dut_hdm2ip_aximm_wready[1]),
.ip_bvalid(hdm2ip_aximm_bvalid[1]),
.mc_bvalid(dut_hdm2ip_aximm_bvalid[1]),
.ip_bid(hdm2ip_aximm_bid[1]),
.mc_bid(dut_hdm2ip_aximm_bid[1]),
.ip_buser(hdm2ip_aximm_buser[1]),
.mc_buser(dut_hdm2ip_aximm_buser[1]),
.ip_bresp(hdm2ip_aximm_bresp[1]),
.mc_bresp(dut_hdm2ip_aximm_bresp[1]),
.ip_bready(ip2hdm_aximm_bready[1]),
.mc_bready(dut_ip2hdm_aximm_bready[1]),
.ip_arvalid(ip2hdm_aximm_arvalid[1]),
.mc_arvalid(dut_ip2hdm_aximm_arvalid[1]),
.ip_arid(ip2hdm_aximm_arid[1]),
.mc_arid(dut_ip2hdm_aximm_arid[1]),
.ip_araddr(ip2hdm_aximm_araddr[1]),
.mc_araddr(dut_ip2hdm_aximm_araddr[1]),
.ip_arlen(ip2hdm_aximm_arlen[1]),
.mc_arlen(dut_ip2hdm_aximm_arlen[1]),
.ip_arregion(ip2hdm_aximm_arregion[1]),
.mc_arregion(dut_ip2hdm_aximm_arregion[1]),
.ip_aruser(ip2hdm_aximm_aruser[1]),
.mc_aruser(dut_ip2hdm_aximm_aruser[1]),
.ip_arsize(ip2hdm_aximm_arsize[1]),
.mc_arsize(dut_ip2hdm_aximm_arsize[1]),
.ip_arburst(ip2hdm_aximm_arburst[1]),
.mc_arburst(dut_ip2hdm_aximm_arburst[1]),
.ip_arprot(ip2hdm_aximm_arprot[1]),
.mc_arprot(dut_ip2hdm_aximm_arprot[1]),
.ip_arqos(ip2hdm_aximm_arqos[1]),
.mc_arqos(dut_ip2hdm_aximm_arqos[1]),
.ip_arcache(ip2hdm_aximm_arcache[1]),
.mc_arcache(dut_ip2hdm_aximm_arcache[1]),
.ip_arlock(ip2hdm_aximm_arlock[1]),
.mc_arlock(dut_ip2hdm_aximm_arlock[1]),
.ip_arready(hdm2ip_aximm_arready[1]),
.mc_arready(dut_hdm2ip_aximm_arready[1]),
.ip_rvalid(hdm2ip_aximm_rvalid[1]),
.mc_rvalid(dut_hdm2ip_aximm_rvalid[1]),
.ip_rlast(hdm2ip_aximm_rlast[1]),
.mc_rlast(dut_hdm2ip_aximm_rlast[1]),
.ip_rid(hdm2ip_aximm_rid[1]),
.mc_rid(dut_hdm2ip_aximm_rid[1]),
.ip_rdata(hdm2ip_aximm_rdata[1]),
.mc_rdata(dut_hdm2ip_aximm_rdata[1]),
.ip_ruser(hdm2ip_aximm_ruser[1]),
.mc_ruser(dut_hdm2ip_aximm_ruser[1]),
.ip_rresp(hdm2ip_aximm_rresp[1]),
.mc_rresp(dut_hdm2ip_aximm_rresp[1]),
.ip_rready(ip2hdm_aximm_rready[1]),
.mc_rready(dut_ip2hdm_aximm_rready[1]),
.memory_pause(memory_pause || object_hold),
.memory_hdm_enable,
.memory_base,
.memory_size,
.memory_cap,
.memory_idle(memory_idle[1]));

capcxl_object_pair #(.MAPPING_WINDOWS(1), .PAYLOAD_BYTES(TEST_PAYLOAD), .CACHE_LINES(2), .RETIRED_PAGE(52'h20000)) objects (
 .clk(ipclk), .rst_n(ipresetn), .memory_pause, .upstream_idle(&memory_idle), .host_id(16'd1),
 .admission_hold(object_hold), .idle(object_idle),
 .csr_address(object_csr_address[8:0]), .csr_read(object_csr_read), .csr_write(object_csr_write),
 .csr_writedata(object_csr_writedata), .csr_byteenable(object_csr_byteenable),
 .csr_readdata(object_csr_readdata), .csr_readdatavalid(object_csr_readdatavalid),
 .s_awvalid(dut_ip2hdm_aximm_awvalid),
 .m_awvalid(object_mc_ip2hdm_aximm_awvalid),
 .s_awid(dut_ip2hdm_aximm_awid),
 .m_awid(object_mc_ip2hdm_aximm_awid),
 .s_awaddr(dut_ip2hdm_aximm_awaddr),
 .m_awaddr(object_mc_ip2hdm_aximm_awaddr),
 .s_awlen(dut_ip2hdm_aximm_awlen),
 .m_awlen(object_mc_ip2hdm_aximm_awlen),
 .s_awregion(dut_ip2hdm_aximm_awregion),
 .m_awregion(object_mc_ip2hdm_aximm_awregion),
 .s_awuser(dut_ip2hdm_aximm_awuser),
 .m_awuser(object_mc_ip2hdm_aximm_awuser),
 .s_awsize(dut_ip2hdm_aximm_awsize),
 .m_awsize(object_mc_ip2hdm_aximm_awsize),
 .s_awburst(dut_ip2hdm_aximm_awburst),
 .m_awburst(object_mc_ip2hdm_aximm_awburst),
 .s_awprot(dut_ip2hdm_aximm_awprot),
 .m_awprot(object_mc_ip2hdm_aximm_awprot),
 .s_awqos(dut_ip2hdm_aximm_awqos),
 .m_awqos(object_mc_ip2hdm_aximm_awqos),
 .s_awcache(dut_ip2hdm_aximm_awcache),
 .m_awcache(object_mc_ip2hdm_aximm_awcache),
 .s_awlock(dut_ip2hdm_aximm_awlock),
 .m_awlock(object_mc_ip2hdm_aximm_awlock),
 .s_awready(dut_hdm2ip_aximm_awready),
 .m_awready(object_mc_hdm2ip_aximm_awready),
 .s_wvalid(dut_ip2hdm_aximm_wvalid),
 .m_wvalid(object_mc_ip2hdm_aximm_wvalid),
 .s_wdata(dut_ip2hdm_aximm_wdata),
 .m_wdata(object_mc_ip2hdm_aximm_wdata),
 .s_wstrb(dut_ip2hdm_aximm_wstrb),
 .m_wstrb(object_mc_ip2hdm_aximm_wstrb),
 .s_wlast(dut_ip2hdm_aximm_wlast),
 .m_wlast(object_mc_ip2hdm_aximm_wlast),
 .s_wuser(dut_ip2hdm_aximm_wuser),
 .m_wuser(object_mc_ip2hdm_aximm_wuser),
 .s_wready(dut_hdm2ip_aximm_wready),
 .m_wready(object_mc_hdm2ip_aximm_wready),
 .s_bvalid(dut_hdm2ip_aximm_bvalid),
 .m_bvalid(object_mc_hdm2ip_aximm_bvalid),
 .s_bid(dut_hdm2ip_aximm_bid),
 .m_bid(object_mc_hdm2ip_aximm_bid),
 .s_buser(dut_hdm2ip_aximm_buser),
 .m_buser(object_mc_hdm2ip_aximm_buser),
 .s_bresp(dut_hdm2ip_aximm_bresp),
 .m_bresp(object_mc_hdm2ip_aximm_bresp),
 .s_bready(dut_ip2hdm_aximm_bready),
 .m_bready(object_mc_ip2hdm_aximm_bready),
 .s_arvalid(dut_ip2hdm_aximm_arvalid),
 .m_arvalid(object_mc_ip2hdm_aximm_arvalid),
 .s_arid(dut_ip2hdm_aximm_arid),
 .m_arid(object_mc_ip2hdm_aximm_arid),
 .s_araddr(dut_ip2hdm_aximm_araddr),
 .m_araddr(object_mc_ip2hdm_aximm_araddr),
 .s_arlen(dut_ip2hdm_aximm_arlen),
 .m_arlen(object_mc_ip2hdm_aximm_arlen),
 .s_arregion(dut_ip2hdm_aximm_arregion),
 .m_arregion(object_mc_ip2hdm_aximm_arregion),
 .s_aruser(dut_ip2hdm_aximm_aruser),
 .m_aruser(object_mc_ip2hdm_aximm_aruser),
 .s_arsize(dut_ip2hdm_aximm_arsize),
 .m_arsize(object_mc_ip2hdm_aximm_arsize),
 .s_arburst(dut_ip2hdm_aximm_arburst),
 .m_arburst(object_mc_ip2hdm_aximm_arburst),
 .s_arprot(dut_ip2hdm_aximm_arprot),
 .m_arprot(object_mc_ip2hdm_aximm_arprot),
 .s_arqos(dut_ip2hdm_aximm_arqos),
 .m_arqos(object_mc_ip2hdm_aximm_arqos),
 .s_arcache(dut_ip2hdm_aximm_arcache),
 .m_arcache(object_mc_ip2hdm_aximm_arcache),
 .s_arlock(dut_ip2hdm_aximm_arlock),
 .m_arlock(object_mc_ip2hdm_aximm_arlock),
 .s_arready(dut_hdm2ip_aximm_arready),
 .m_arready(object_mc_hdm2ip_aximm_arready),
 .s_rvalid(dut_hdm2ip_aximm_rvalid),
 .m_rvalid(object_mc_hdm2ip_aximm_rvalid),
 .s_rlast(dut_hdm2ip_aximm_rlast),
 .m_rlast(object_mc_hdm2ip_aximm_rlast),
 .s_rid(dut_hdm2ip_aximm_rid),
 .m_rid(object_mc_hdm2ip_aximm_rid),
 .s_rdata(dut_hdm2ip_aximm_rdata),
 .m_rdata(object_mc_hdm2ip_aximm_rdata),
 .s_ruser(dut_hdm2ip_aximm_ruser),
 .m_ruser(object_mc_hdm2ip_aximm_ruser),
 .s_rresp(dut_hdm2ip_aximm_rresp),
 .m_rresp(object_mc_hdm2ip_aximm_rresp),
 .s_rready(dut_ip2hdm_aximm_rready),
 .m_rready(object_mc_ip2hdm_aximm_rready)
);
