module pcie_g4x8x2_pcie_bam_interpreter_1 (
		input  wire         clk_i,               //            clock.clk
		input  wire         reset_i,             //            reset.reset
		input  wire         bam_read_i,          //   AVMM_BAM_Slave.read
		input  wire         bam_write_i,         //                 .write
		input  wire [39:0]  bam_address_i,       //                 .address
		input  wire [3:0]   bam_burstcount_i,    //                 .burstcount
		input  wire [31:0]  bam_byteenable_i,    //                 .byteenable
		input  wire [255:0] bam_writedata_i,     //                 .writedata
		output wire         bam_waitrequest_o,   //                 .waitrequest
		output wire [255:0] bam_readdata_o,      //                 .readdata
		output wire         bam_readdatavalid_o, //                 .readdatavalid
		output wire [1:0]   bam_response_o,      //                 .response
		output wire         bam_vfactive_o,      // AVMM_BAM_Conduit.vfenable
		output wire         bam_pfnum_o,         //                 .pfnum
		output wire         bam_vfnum_o,         //                 .vfnum
		output wire         bam_read_o,          //  AVMM_BAM_Master.read
		output wire         bam_write_o,         //                 .write
		output wire [33:0]  bam_address_o,       //                 .address
		output wire [3:0]   bam_burstcount_o,    //                 .burstcount
		output wire [31:0]  bam_byteenable_o,    //                 .byteenable
		output wire [255:0] bam_writedata_o,     //                 .writedata
		input  wire         bam_waitrequest_i,   //                 .waitrequest
		input  wire [255:0] bam_readdata_i,      //                 .readdata
		input  wire         bam_readdatavalid_i, //                 .readdatavalid
		input  wire         bas_read_i,          //   AVMM_BAS_Slave.read
		input  wire         bas_write_i,         //                 .write
		input  wire [63:0]  bas_address_i,       //                 .address
		input  wire [3:0]   bas_burstcount_i,    //                 .burstcount
		input  wire [31:0]  bas_byteenable_i,    //                 .byteenable
		input  wire [255:0] bas_writedata_i,     //                 .writedata
		output wire         bas_waitrequest_o,   //                 .waitrequest
		output wire [255:0] bas_readdata_o,      //                 .readdata
		output wire         bas_readdatavalid_o, //                 .readdatavalid
		output wire [1:0]   bas_response_o,      //                 .response
		output wire         bas_vfactive_o,      // AVMM_BAS_Conduit.vfenable
		output wire [2:0]   bas_pfnum_o,         //                 .pfnum
		output wire [10:0]  bas_vfnum_o,         //                 .vfnum
		output wire         bas_read_o,          //  AVMM_BAS_Master.read
		output wire         bas_write_o,         //                 .write
		output wire [63:0]  bas_address_o,       //                 .address
		output wire [3:0]   bas_burstcount_o,    //                 .burstcount
		output wire [31:0]  bas_byteenable_o,    //                 .byteenable
		output wire [255:0] bas_writedata_o,     //                 .writedata
		input  wire         bas_waitrequest_i,   //                 .waitrequest
		input  wire [255:0] bas_readdata_i,      //                 .readdata
		input  wire         bas_readdatavalid_i  //                 .readdatavalid
	);
endmodule

