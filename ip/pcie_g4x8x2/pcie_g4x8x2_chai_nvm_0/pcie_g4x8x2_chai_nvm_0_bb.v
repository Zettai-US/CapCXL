module pcie_g4x8x2_chai_nvm_0 #(
		parameter NTC_DMA_AW  = 32,
		parameter NTC_DMA_BW  = 32,
		parameter NTC_DMA_CW  = 5,
		parameter NTC_DMA_DW  = 256,
		parameter NTC_MMIO_AW = 64,
		parameter NTC_MMIO_BW = 4,
		parameter NTC_MMIO_CW = 1,
		parameter NTC_MMIO_DW = 32
	) (
		input  wire [15:0]                        cfg_avmm_address,           //          cfg_avmm.address
		input  wire                               cfg_avmm_write,             //                  .write
		input  wire                               cfg_avmm_read,              //                  .read
		input  wire [31:0]                        cfg_avmm_writedata,         //                  .writedata
		input  wire [3:0]                         cfg_avmm_byteenable,        //                  .byteenable
		output wire                               cfg_avmm_waitrequest,       //                  .waitrequest
		output wire [31:0]                        cfg_avmm_readdata,          //                  .readdata
		output wire                               cfg_avmm_readdatavalid,     //                  .readdatavalid
		input  wire [13:0]                        m2b_avmm_address,           //          m2b_avmm.address
		input  wire                               m2b_avmm_write,             //                  .write
		input  wire                               m2b_avmm_read,              //                  .read
		input  wire [31:0]                        m2b_avmm_writedata,         //                  .writedata
		input  wire [3:0]                         m2b_avmm_byteenable,        //                  .byteenable
		output wire                               m2b_avmm_waitrequest,       //                  .waitrequest
		output wire [31:0]                        m2b_avmm_readdata,          //                  .readdata
		output wire                               m2b_avmm_readdatavalid,     //                  .readdatavalid
		input  wire [(((NTC_DMA_AW-1)-0)+1)-1:0]  ssdinit_avmm_address,       //      ssdinit_avmm.address
		input  wire                               ssdinit_avmm_write,         //                  .write
		input  wire                               ssdinit_avmm_read,          //                  .read
		input  wire [(((NTC_DMA_DW-1)-0)+1)-1:0]  ssdinit_avmm_writedata,     //                  .writedata
		input  wire [(((NTC_DMA_BW-1)-0)+1)-1:0]  ssdinit_avmm_byteenable,    //                  .byteenable
		input  wire [(((NTC_DMA_CW-1)-0)+1)-1:0]  ssdinit_avmm_burstcount,    //                  .burstcount
		output wire                               ssdinit_avmm_waitrequest,   //                  .waitrequest
		output wire [(((NTC_DMA_DW-1)-0)+1)-1:0]  ssdinit_avmm_readdata,      //                  .readdata
		output wire                               ssdinit_avmm_readdatavalid, //                  .readdatavalid
		output wire                               mcdat_waitrequest,          //             mcdat.waitrequest
		output wire [511:0]                       mcdat_readdata,             //                  .readdata
		output wire                               mcdat_readdatavalid,        //                  .readdatavalid
		input  wire [511:0]                       mcdat_writedata,            //                  .writedata
		input  wire [25:0]                        mcdat_address,              //                  .address
		input  wire [63:0]                        mcdat_byteenable,           //                  .byteenable
		input  wire                               mcdat_read,                 //                  .read
		input  wire                               mcdat_write,                //                  .write
		input  wire                               csr_clk,                    //         clock_csr.clk
		input  wire                               core_clk_250m,              //        clock_pcie.clk
		input  wire                               core_clk_200m,              //          clock_mc.clk
		output wire [63:0]                        ntcinit_avmm_address,       //           ntcinit.address
		output wire                               ntcinit_avmm_write,         //                  .write
		output wire                               ntcinit_avmm_read,          //                  .read
		output wire [31:0]                        ntcinit_avmm_writedata,     //                  .writedata
		output wire [(((NTC_MMIO_BW-1)-0)+1)-1:0] ntcinit_avmm_byteenable,    //                  .byteenable
		output wire [(((NTC_MMIO_CW-1)-0)+1)-1:0] ntcinit_avmm_burstcount,    //                  .burstcount
		input  wire                               ntcinit_avmm_waitrequest,   //                  .waitrequest
		input  wire [31:0]                        ntcinit_avmm_readdata,      //                  .readdata
		input  wire                               ntcinit_avmm_readdatavalid, //                  .readdatavalid
		input  wire                               aximm_awvalid,              // altera_axi4_slave.awvalid
		input  wire [7:0]                         aximm_awid,                 //                  .awid
		input  wire [30:0]                        aximm_awaddr,               //                  .awaddr
		input  wire [7:0]                         aximm_awlen,                //                  .awlen
		input  wire [3:0]                         aximm_awregion,             //                  .awregion
		input  wire                               aximm_awuser,               //                  .awuser
		input  wire [2:0]                         aximm_awsize,               //                  .awsize
		input  wire [1:0]                         aximm_awburst,              //                  .awburst
		input  wire [2:0]                         aximm_awprot,               //                  .awprot
		input  wire [3:0]                         aximm_awqos,                //                  .awqos
		input  wire [3:0]                         aximm_awcache,              //                  .awcache
		input  wire                               aximm_awlock,               //                  .awlock
		output wire                               aximm_awready,              //                  .awready
		input  wire                               aximm_wvalid,               //                  .wvalid
		input  wire [511:0]                       aximm_wdata,                //                  .wdata
		input  wire [63:0]                        aximm_wstrb,                //                  .wstrb
		input  wire                               aximm_wlast,                //                  .wlast
		input  wire                               aximm_wuser,                //                  .wuser
		output wire                               aximm_wready,               //                  .wready
		output wire                               aximm_bvalid,               //                  .bvalid
		output wire [7:0]                         aximm_bid,                  //                  .bid
		output wire                               aximm_buser,                //                  .buser
		output wire [1:0]                         aximm_bresp,                //                  .bresp
		input  wire                               aximm_bready,               //                  .bready
		input  wire                               aximm_arvalid,              //                  .arvalid
		input  wire [7:0]                         aximm_arid,                 //                  .arid
		input  wire [30:0]                        aximm_araddr,               //                  .araddr
		input  wire [7:0]                         aximm_arlen,                //                  .arlen
		input  wire [3:0]                         aximm_arregion,             //                  .arregion
		input  wire                               aximm_aruser,               //                  .aruser
		input  wire [2:0]                         aximm_arsize,               //                  .arsize
		input  wire [1:0]                         aximm_arburst,              //                  .arburst
		input  wire [2:0]                         aximm_arprot,               //                  .arprot
		input  wire [3:0]                         aximm_arqos,                //                  .arqos
		input  wire [3:0]                         aximm_arcache,              //                  .arcache
		input  wire                               aximm_arlock,               //                  .arlock
		output wire                               aximm_arready,              //                  .arready
		output wire                               aximm_rvalid,               //                  .rvalid
		output wire                               aximm_rlast,                //                  .rlast
		output wire [7:0]                         aximm_rid,                  //                  .rid
		output wire [511:0]                       aximm_rdata,                //                  .rdata
		output wire                               aximm_ruser,                //                  .ruser
		output wire [1:0]                         aximm_rresp,                //                  .rresp
		input  wire                               aximm_rready,               //                  .rready
		input  wire                               cxl_clk,                    //         clock_cxl.clk
		input  wire                               cxl_rst_n,                  //         reset_cxl.reset_n
		input  wire                               csr_rst_n,                  //         reset_csr.reset_n
		input  wire                               core_200m_rst_n,            //          reset_mc.reset_n
		input  wire                               core_250m_rst_n             //        reset_pcie.reset_n
	);
endmodule

