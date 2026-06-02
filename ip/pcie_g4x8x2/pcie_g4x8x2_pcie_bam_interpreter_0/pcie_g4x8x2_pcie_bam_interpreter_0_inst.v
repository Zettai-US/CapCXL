	pcie_g4x8x2_pcie_bam_interpreter_0 u0 (
		.clk_i               (_connected_to_clk_i_),               //   input,    width = 1,            clock.clk
		.reset_i             (_connected_to_reset_i_),             //   input,    width = 1,            reset.reset
		.bam_read_i          (_connected_to_bam_read_i_),          //   input,    width = 1,   AVMM_BAM_Slave.read
		.bam_write_i         (_connected_to_bam_write_i_),         //   input,    width = 1,                 .write
		.bam_address_i       (_connected_to_bam_address_i_),       //   input,   width = 41,                 .address
		.bam_burstcount_i    (_connected_to_bam_burstcount_i_),    //   input,    width = 4,                 .burstcount
		.bam_byteenable_i    (_connected_to_bam_byteenable_i_),    //   input,   width = 64,                 .byteenable
		.bam_writedata_i     (_connected_to_bam_writedata_i_),     //   input,  width = 512,                 .writedata
		.bam_waitrequest_o   (_connected_to_bam_waitrequest_o_),   //  output,    width = 1,                 .waitrequest
		.bam_readdata_o      (_connected_to_bam_readdata_o_),      //  output,  width = 512,                 .readdata
		.bam_readdatavalid_o (_connected_to_bam_readdatavalid_o_), //  output,    width = 1,                 .readdatavalid
		.bam_response_o      (_connected_to_bam_response_o_),      //  output,    width = 2,                 .response
		.bam_vfactive_o      (_connected_to_bam_vfactive_o_),      //  output,    width = 1, AVMM_BAM_Conduit.vfenable
		.bam_pfnum_o         (_connected_to_bam_pfnum_o_),         //  output,    width = 1,                 .pfnum
		.bam_vfnum_o         (_connected_to_bam_vfnum_o_),         //  output,    width = 1,                 .vfnum
		.bam_read_o          (_connected_to_bam_read_o_),          //  output,    width = 1,  AVMM_BAM_Master.read
		.bam_write_o         (_connected_to_bam_write_o_),         //  output,    width = 1,                 .write
		.bam_address_o       (_connected_to_bam_address_o_),       //  output,   width = 38,                 .address
		.bam_burstcount_o    (_connected_to_bam_burstcount_o_),    //  output,    width = 4,                 .burstcount
		.bam_byteenable_o    (_connected_to_bam_byteenable_o_),    //  output,   width = 64,                 .byteenable
		.bam_writedata_o     (_connected_to_bam_writedata_o_),     //  output,  width = 512,                 .writedata
		.bam_waitrequest_i   (_connected_to_bam_waitrequest_i_),   //   input,    width = 1,                 .waitrequest
		.bam_readdata_i      (_connected_to_bam_readdata_i_),      //   input,  width = 512,                 .readdata
		.bam_readdatavalid_i (_connected_to_bam_readdatavalid_i_)  //   input,    width = 1,                 .readdatavalid
	);

