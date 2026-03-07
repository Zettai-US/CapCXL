	pcie_g4x8x2_chai_nvm_0 #(
		.NTC_DMA_AW  (INTEGER_VALUE_FOR_NTC_DMA_AW),
		.NTC_DMA_BW  (INTEGER_VALUE_FOR_NTC_DMA_BW),
		.NTC_DMA_CW  (INTEGER_VALUE_FOR_NTC_DMA_CW),
		.NTC_DMA_DW  (INTEGER_VALUE_FOR_NTC_DMA_DW),
		.NTC_MMIO_AW (INTEGER_VALUE_FOR_NTC_MMIO_AW),
		.NTC_MMIO_BW (INTEGER_VALUE_FOR_NTC_MMIO_BW),
		.NTC_MMIO_CW (INTEGER_VALUE_FOR_NTC_MMIO_CW),
		.NTC_MMIO_DW (INTEGER_VALUE_FOR_NTC_MMIO_DW)
	) u0 (
		.cfg_avmm_address           (_connected_to_cfg_avmm_address_),           //   input,                       width = 16,          cfg_avmm.address
		.cfg_avmm_write             (_connected_to_cfg_avmm_write_),             //   input,                        width = 1,                  .write
		.cfg_avmm_read              (_connected_to_cfg_avmm_read_),              //   input,                        width = 1,                  .read
		.cfg_avmm_writedata         (_connected_to_cfg_avmm_writedata_),         //   input,                       width = 32,                  .writedata
		.cfg_avmm_byteenable        (_connected_to_cfg_avmm_byteenable_),        //   input,                        width = 4,                  .byteenable
		.cfg_avmm_waitrequest       (_connected_to_cfg_avmm_waitrequest_),       //  output,                        width = 1,                  .waitrequest
		.cfg_avmm_readdata          (_connected_to_cfg_avmm_readdata_),          //  output,                       width = 32,                  .readdata
		.cfg_avmm_readdatavalid     (_connected_to_cfg_avmm_readdatavalid_),     //  output,                        width = 1,                  .readdatavalid
		.m2b_avmm_address           (_connected_to_m2b_avmm_address_),           //   input,                       width = 14,          m2b_avmm.address
		.m2b_avmm_write             (_connected_to_m2b_avmm_write_),             //   input,                        width = 1,                  .write
		.m2b_avmm_read              (_connected_to_m2b_avmm_read_),              //   input,                        width = 1,                  .read
		.m2b_avmm_writedata         (_connected_to_m2b_avmm_writedata_),         //   input,                       width = 32,                  .writedata
		.m2b_avmm_byteenable        (_connected_to_m2b_avmm_byteenable_),        //   input,                        width = 4,                  .byteenable
		.m2b_avmm_waitrequest       (_connected_to_m2b_avmm_waitrequest_),       //  output,                        width = 1,                  .waitrequest
		.m2b_avmm_readdata          (_connected_to_m2b_avmm_readdata_),          //  output,                       width = 32,                  .readdata
		.m2b_avmm_readdatavalid     (_connected_to_m2b_avmm_readdatavalid_),     //  output,                        width = 1,                  .readdatavalid
		.ssdinit_avmm_address       (_connected_to_ssdinit_avmm_address_),       //   input,   width = (((NTC_DMA_AW-1)-0)+1),      ssdinit_avmm.address
		.ssdinit_avmm_write         (_connected_to_ssdinit_avmm_write_),         //   input,                        width = 1,                  .write
		.ssdinit_avmm_read          (_connected_to_ssdinit_avmm_read_),          //   input,                        width = 1,                  .read
		.ssdinit_avmm_writedata     (_connected_to_ssdinit_avmm_writedata_),     //   input,   width = (((NTC_DMA_DW-1)-0)+1),                  .writedata
		.ssdinit_avmm_byteenable    (_connected_to_ssdinit_avmm_byteenable_),    //   input,   width = (((NTC_DMA_BW-1)-0)+1),                  .byteenable
		.ssdinit_avmm_burstcount    (_connected_to_ssdinit_avmm_burstcount_),    //   input,   width = (((NTC_DMA_CW-1)-0)+1),                  .burstcount
		.ssdinit_avmm_waitrequest   (_connected_to_ssdinit_avmm_waitrequest_),   //  output,                        width = 1,                  .waitrequest
		.ssdinit_avmm_readdata      (_connected_to_ssdinit_avmm_readdata_),      //  output,   width = (((NTC_DMA_DW-1)-0)+1),                  .readdata
		.ssdinit_avmm_readdatavalid (_connected_to_ssdinit_avmm_readdatavalid_), //  output,                        width = 1,                  .readdatavalid
		.mcdat_waitrequest          (_connected_to_mcdat_waitrequest_),          //  output,                        width = 1,             mcdat.waitrequest
		.mcdat_readdata             (_connected_to_mcdat_readdata_),             //  output,                      width = 512,                  .readdata
		.mcdat_readdatavalid        (_connected_to_mcdat_readdatavalid_),        //  output,                        width = 1,                  .readdatavalid
		.mcdat_writedata            (_connected_to_mcdat_writedata_),            //   input,                      width = 512,                  .writedata
		.mcdat_address              (_connected_to_mcdat_address_),              //   input,                       width = 26,                  .address
		.mcdat_byteenable           (_connected_to_mcdat_byteenable_),           //   input,                       width = 64,                  .byteenable
		.mcdat_read                 (_connected_to_mcdat_read_),                 //   input,                        width = 1,                  .read
		.mcdat_write                (_connected_to_mcdat_write_),                //   input,                        width = 1,                  .write
		.csr_clk                    (_connected_to_csr_clk_),                    //   input,                        width = 1,         clock_csr.clk
		.core_clk_250m              (_connected_to_core_clk_250m_),              //   input,                        width = 1,        clock_pcie.clk
		.core_clk_200m              (_connected_to_core_clk_200m_),              //   input,                        width = 1,          clock_mc.clk
		.ntcinit_avmm_address       (_connected_to_ntcinit_avmm_address_),       //  output,                       width = 64,           ntcinit.address
		.ntcinit_avmm_write         (_connected_to_ntcinit_avmm_write_),         //  output,                        width = 1,                  .write
		.ntcinit_avmm_read          (_connected_to_ntcinit_avmm_read_),          //  output,                        width = 1,                  .read
		.ntcinit_avmm_writedata     (_connected_to_ntcinit_avmm_writedata_),     //  output,                       width = 32,                  .writedata
		.ntcinit_avmm_byteenable    (_connected_to_ntcinit_avmm_byteenable_),    //  output,  width = (((NTC_MMIO_BW-1)-0)+1),                  .byteenable
		.ntcinit_avmm_burstcount    (_connected_to_ntcinit_avmm_burstcount_),    //  output,  width = (((NTC_MMIO_CW-1)-0)+1),                  .burstcount
		.ntcinit_avmm_waitrequest   (_connected_to_ntcinit_avmm_waitrequest_),   //   input,                        width = 1,                  .waitrequest
		.ntcinit_avmm_readdata      (_connected_to_ntcinit_avmm_readdata_),      //   input,                       width = 32,                  .readdata
		.ntcinit_avmm_readdatavalid (_connected_to_ntcinit_avmm_readdatavalid_), //   input,                        width = 1,                  .readdatavalid
		.aximm_awvalid              (_connected_to_aximm_awvalid_),              //   input,                        width = 1, altera_axi4_slave.awvalid
		.aximm_awid                 (_connected_to_aximm_awid_),                 //   input,                        width = 8,                  .awid
		.aximm_awaddr               (_connected_to_aximm_awaddr_),               //   input,                       width = 31,                  .awaddr
		.aximm_awlen                (_connected_to_aximm_awlen_),                //   input,                        width = 8,                  .awlen
		.aximm_awregion             (_connected_to_aximm_awregion_),             //   input,                        width = 4,                  .awregion
		.aximm_awuser               (_connected_to_aximm_awuser_),               //   input,                        width = 1,                  .awuser
		.aximm_awsize               (_connected_to_aximm_awsize_),               //   input,                        width = 3,                  .awsize
		.aximm_awburst              (_connected_to_aximm_awburst_),              //   input,                        width = 2,                  .awburst
		.aximm_awprot               (_connected_to_aximm_awprot_),               //   input,                        width = 3,                  .awprot
		.aximm_awqos                (_connected_to_aximm_awqos_),                //   input,                        width = 4,                  .awqos
		.aximm_awcache              (_connected_to_aximm_awcache_),              //   input,                        width = 4,                  .awcache
		.aximm_awlock               (_connected_to_aximm_awlock_),               //   input,                        width = 1,                  .awlock
		.aximm_awready              (_connected_to_aximm_awready_),              //  output,                        width = 1,                  .awready
		.aximm_wvalid               (_connected_to_aximm_wvalid_),               //   input,                        width = 1,                  .wvalid
		.aximm_wdata                (_connected_to_aximm_wdata_),                //   input,                      width = 512,                  .wdata
		.aximm_wstrb                (_connected_to_aximm_wstrb_),                //   input,                       width = 64,                  .wstrb
		.aximm_wlast                (_connected_to_aximm_wlast_),                //   input,                        width = 1,                  .wlast
		.aximm_wuser                (_connected_to_aximm_wuser_),                //   input,                        width = 1,                  .wuser
		.aximm_wready               (_connected_to_aximm_wready_),               //  output,                        width = 1,                  .wready
		.aximm_bvalid               (_connected_to_aximm_bvalid_),               //  output,                        width = 1,                  .bvalid
		.aximm_bid                  (_connected_to_aximm_bid_),                  //  output,                        width = 8,                  .bid
		.aximm_buser                (_connected_to_aximm_buser_),                //  output,                        width = 1,                  .buser
		.aximm_bresp                (_connected_to_aximm_bresp_),                //  output,                        width = 2,                  .bresp
		.aximm_bready               (_connected_to_aximm_bready_),               //   input,                        width = 1,                  .bready
		.aximm_arvalid              (_connected_to_aximm_arvalid_),              //   input,                        width = 1,                  .arvalid
		.aximm_arid                 (_connected_to_aximm_arid_),                 //   input,                        width = 8,                  .arid
		.aximm_araddr               (_connected_to_aximm_araddr_),               //   input,                       width = 31,                  .araddr
		.aximm_arlen                (_connected_to_aximm_arlen_),                //   input,                        width = 8,                  .arlen
		.aximm_arregion             (_connected_to_aximm_arregion_),             //   input,                        width = 4,                  .arregion
		.aximm_aruser               (_connected_to_aximm_aruser_),               //   input,                        width = 1,                  .aruser
		.aximm_arsize               (_connected_to_aximm_arsize_),               //   input,                        width = 3,                  .arsize
		.aximm_arburst              (_connected_to_aximm_arburst_),              //   input,                        width = 2,                  .arburst
		.aximm_arprot               (_connected_to_aximm_arprot_),               //   input,                        width = 3,                  .arprot
		.aximm_arqos                (_connected_to_aximm_arqos_),                //   input,                        width = 4,                  .arqos
		.aximm_arcache              (_connected_to_aximm_arcache_),              //   input,                        width = 4,                  .arcache
		.aximm_arlock               (_connected_to_aximm_arlock_),               //   input,                        width = 1,                  .arlock
		.aximm_arready              (_connected_to_aximm_arready_),              //  output,                        width = 1,                  .arready
		.aximm_rvalid               (_connected_to_aximm_rvalid_),               //  output,                        width = 1,                  .rvalid
		.aximm_rlast                (_connected_to_aximm_rlast_),                //  output,                        width = 1,                  .rlast
		.aximm_rid                  (_connected_to_aximm_rid_),                  //  output,                        width = 8,                  .rid
		.aximm_rdata                (_connected_to_aximm_rdata_),                //  output,                      width = 512,                  .rdata
		.aximm_ruser                (_connected_to_aximm_ruser_),                //  output,                        width = 1,                  .ruser
		.aximm_rresp                (_connected_to_aximm_rresp_),                //  output,                        width = 2,                  .rresp
		.aximm_rready               (_connected_to_aximm_rready_),               //   input,                        width = 1,                  .rready
		.cxl_clk                    (_connected_to_cxl_clk_),                    //   input,                        width = 1,         clock_cxl.clk
		.cxl_rst_n                  (_connected_to_cxl_rst_n_),                  //   input,                        width = 1,         reset_cxl.reset_n
		.csr_rst_n                  (_connected_to_csr_rst_n_),                  //   input,                        width = 1,         reset_csr.reset_n
		.core_200m_rst_n            (_connected_to_core_200m_rst_n_),            //   input,                        width = 1,          reset_mc.reset_n
		.core_250m_rst_n            (_connected_to_core_250m_rst_n_)             //   input,                        width = 1,        reset_pcie.reset_n
	);

