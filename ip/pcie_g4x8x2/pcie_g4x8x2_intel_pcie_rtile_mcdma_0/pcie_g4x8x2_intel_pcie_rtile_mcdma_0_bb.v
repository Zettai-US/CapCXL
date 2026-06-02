module pcie_g4x8x2_intel_pcie_rtile_mcdma_0 (
		output wire         app_clk,                      //                app_clk.clk,                     Check User Guide for details
		output wire         app_rst_n,                    //      app_nreset_status.reset_n,                 Check User Guide for details
		input  wire         bas_vfactive_i,               //         p0_bas_conduit.vfenable,                Check User Guide for details
		input  wire [2:0]   bas_pfnum_i,                  //                       .pfnum,                   Check User Guide for details
		input  wire [10:0]  bas_vfnum_i,                  //                       .vfnum,                   Check User Guide for details
		output wire         bas_waitrequest_o,            //           p0_bas_slave.waitrequest,             Check User Guide for details
		input  wire [63:0]  bas_address_i,                //                       .address,                 Check User Guide for details
		input  wire [63:0]  bas_byteenable_i,             //                       .byteenable,              Check User Guide for details
		input  wire         bas_read_i,                   //                       .read,                    Check User Guide for details
		output wire [511:0] bas_readdata_o,               //                       .readdata,                Check User Guide for details
		output wire         bas_readdatavalid_o,          //                       .readdatavalid,           Check User Guide for details
		input  wire         bas_write_i,                  //                       .write,                   Check User Guide for details
		input  wire [511:0] bas_writedata_i,              //                       .writedata,               Check User Guide for details
		input  wire [3:0]   bas_burstcount_i,             //                       .burstcount,              Check User Guide for details
		output wire [1:0]   bas_response_o,               //                       .response,                Check User Guide for details
		input  wire         bam_waitrequest_i,            //          p0_bam_master.waitrequest,             Check User Guide for details
		output wire [40:0]  bam_address_o,                //                       .address,                 Check User Guide for details
		output wire [63:0]  bam_byteenable_o,             //                       .byteenable,              Check User Guide for details
		output wire         bam_read_o,                   //                       .read,                    Check User Guide for details
		input  wire [511:0] bam_readdata_i,               //                       .readdata,                Check User Guide for details
		input  wire         bam_readdatavalid_i,          //                       .readdatavalid,           Check User Guide for details
		output wire         bam_write_o,                  //                       .write,                   Check User Guide for details
		output wire [511:0] bam_writedata_o,              //                       .writedata,               Check User Guide for details
		output wire [3:0]   bam_burstcount_o,             //                       .burstcount,              Check User Guide for details
		output wire         p0_app_slow_reset_status_n,   // p0_slow_reset_status_n.reset_n,                 Check User Guide for details
		output wire         p0_link_up_o,                 //          p0_hip_status.link_up,                 Check User Guide for details
		output wire         p0_dl_up_o,                   //                       .dl_up,                   Check User Guide for details
		output wire         p0_surprise_down_err_o,       //                       .surprise_down_err,       Check User Guide for details
		output wire         p0_dl_timer_update_o,         //                       .dl_timer_update,         Check User Guide for details
		output wire [5:0]   p0_ltssm_state_delay_o,       //                       .ltssm_state_delay,       Check User Guide for details
		output wire         p0_ltssm_st_hipfifo_ovrflw_o, //                       .ltssm_st_hipfifo_ovrflw, Check User Guide for details
		input  wire         p0_app_xfer_pending_i,        //          p0_power_mgnt.app_xfer_pending,        Check User Guide for details
		input  wire         refclk0,                      //                refclk0.clk,                     Check User Guide for details
		input  wire         refclk1,                      //                refclk1.clk,                     Check User Guide for details
		input  wire         ninit_done,                   //             ninit_done.reset,                   Its a Init_done signal should be connected to Reset release IP
		output wire         app_slow_clk,                 //           app_slow_clk.clk,                     Check User Guide for details
		input  wire         rx_n_in0,                     //             hip_serial.rx_n_in0,                Check User Guide for details
		input  wire         rx_n_in1,                     //                       .rx_n_in1,                Check User Guide for details
		input  wire         rx_n_in2,                     //                       .rx_n_in2,                Check User Guide for details
		input  wire         rx_n_in3,                     //                       .rx_n_in3,                Check User Guide for details
		input  wire         rx_n_in4,                     //                       .rx_n_in4,                Check User Guide for details
		input  wire         rx_n_in5,                     //                       .rx_n_in5,                Check User Guide for details
		input  wire         rx_n_in6,                     //                       .rx_n_in6,                Check User Guide for details
		input  wire         rx_n_in7,                     //                       .rx_n_in7,                Check User Guide for details
		input  wire         rx_n_in8,                     //                       .rx_n_in8,                Check User Guide for details
		input  wire         rx_n_in9,                     //                       .rx_n_in9,                Check User Guide for details
		input  wire         rx_n_in10,                    //                       .rx_n_in10,               Check User Guide for details
		input  wire         rx_n_in11,                    //                       .rx_n_in11,               Check User Guide for details
		input  wire         rx_n_in12,                    //                       .rx_n_in12,               Check User Guide for details
		input  wire         rx_n_in13,                    //                       .rx_n_in13,               Check User Guide for details
		input  wire         rx_n_in14,                    //                       .rx_n_in14,               Check User Guide for details
		input  wire         rx_n_in15,                    //                       .rx_n_in15,               Check User Guide for details
		input  wire         rx_p_in0,                     //                       .rx_p_in0,                Check User Guide for details
		input  wire         rx_p_in1,                     //                       .rx_p_in1,                Check User Guide for details
		input  wire         rx_p_in2,                     //                       .rx_p_in2,                Check User Guide for details
		input  wire         rx_p_in3,                     //                       .rx_p_in3,                Check User Guide for details
		input  wire         rx_p_in4,                     //                       .rx_p_in4,                Check User Guide for details
		input  wire         rx_p_in5,                     //                       .rx_p_in5,                Check User Guide for details
		input  wire         rx_p_in6,                     //                       .rx_p_in6,                Check User Guide for details
		input  wire         rx_p_in7,                     //                       .rx_p_in7,                Check User Guide for details
		input  wire         rx_p_in8,                     //                       .rx_p_in8,                Check User Guide for details
		input  wire         rx_p_in9,                     //                       .rx_p_in9,                Check User Guide for details
		input  wire         rx_p_in10,                    //                       .rx_p_in10,               Check User Guide for details
		input  wire         rx_p_in11,                    //                       .rx_p_in11,               Check User Guide for details
		input  wire         rx_p_in12,                    //                       .rx_p_in12,               Check User Guide for details
		input  wire         rx_p_in13,                    //                       .rx_p_in13,               Check User Guide for details
		input  wire         rx_p_in14,                    //                       .rx_p_in14,               Check User Guide for details
		input  wire         rx_p_in15,                    //                       .rx_p_in15,               Check User Guide for details
		output wire         tx_n_out0,                    //                       .tx_n_out0,               Check User Guide for details
		output wire         tx_n_out1,                    //                       .tx_n_out1,               Check User Guide for details
		output wire         tx_n_out2,                    //                       .tx_n_out2,               Check User Guide for details
		output wire         tx_n_out3,                    //                       .tx_n_out3,               Check User Guide for details
		output wire         tx_n_out4,                    //                       .tx_n_out4,               Check User Guide for details
		output wire         tx_n_out5,                    //                       .tx_n_out5,               Check User Guide for details
		output wire         tx_n_out6,                    //                       .tx_n_out6,               Check User Guide for details
		output wire         tx_n_out7,                    //                       .tx_n_out7,               Check User Guide for details
		output wire         tx_n_out8,                    //                       .tx_n_out8,               Check User Guide for details
		output wire         tx_n_out9,                    //                       .tx_n_out9,               Check User Guide for details
		output wire         tx_n_out10,                   //                       .tx_n_out10,              Check User Guide for details
		output wire         tx_n_out11,                   //                       .tx_n_out11,              Check User Guide for details
		output wire         tx_n_out12,                   //                       .tx_n_out12,              Check User Guide for details
		output wire         tx_n_out13,                   //                       .tx_n_out13,              Check User Guide for details
		output wire         tx_n_out14,                   //                       .tx_n_out14,              Check User Guide for details
		output wire         tx_n_out15,                   //                       .tx_n_out15,              Check User Guide for details
		output wire         tx_p_out0,                    //                       .tx_p_out0,               Check User Guide for details
		output wire         tx_p_out1,                    //                       .tx_p_out1,               Check User Guide for details
		output wire         tx_p_out2,                    //                       .tx_p_out2,               Check User Guide for details
		output wire         tx_p_out3,                    //                       .tx_p_out3,               Check User Guide for details
		output wire         tx_p_out4,                    //                       .tx_p_out4,               Check User Guide for details
		output wire         tx_p_out5,                    //                       .tx_p_out5,               Check User Guide for details
		output wire         tx_p_out6,                    //                       .tx_p_out6,               Check User Guide for details
		output wire         tx_p_out7,                    //                       .tx_p_out7,               Check User Guide for details
		output wire         tx_p_out8,                    //                       .tx_p_out8,               Check User Guide for details
		output wire         tx_p_out9,                    //                       .tx_p_out9,               Check User Guide for details
		output wire         tx_p_out10,                   //                       .tx_p_out10,              Check User Guide for details
		output wire         tx_p_out11,                   //                       .tx_p_out11,              Check User Guide for details
		output wire         tx_p_out12,                   //                       .tx_p_out12,              Check User Guide for details
		output wire         tx_p_out13,                   //                       .tx_p_out13,              Check User Guide for details
		output wire         tx_p_out14,                   //                       .tx_p_out14,              Check User Guide for details
		output wire         tx_p_out15,                   //                       .tx_p_out15,              Check User Guide for details
		input  wire         pin_perst_n,                  //              pin_perst.reset_n
		output wire         p1_app_slow_reset_status_n,   // p1_slow_reset_status_n.reset_n,                 Check User Guide for details
		output wire         p1_link_up_o,                 //          p1_hip_status.link_up,                 Check User Guide for details
		output wire         p1_dl_up_o,                   //                       .dl_up,                   Check User Guide for details
		output wire         p1_surprise_down_err_o,       //                       .surprise_down_err,       Check User Guide for details
		output wire         p1_dl_timer_update_o,         //                       .dl_timer_update,         Check User Guide for details
		output wire [5:0]   p1_ltssm_state_delay_o,       //                       .ltssm_state_delay,       Check User Guide for details
		output wire         p1_ltssm_st_hipfifo_ovrflw_o, //                       .ltssm_st_hipfifo_ovrflw, Check User Guide for details
		input  wire         p1_app_xfer_pending_i,        //          p1_power_mgnt.app_xfer_pending,        Check User Guide for details
		input  wire         p1_bas_vfactive_i,            //         p1_bas_conduit.vfenable,                Check User Guide for details
		input  wire [2:0]   p1_bas_pfnum_i,               //                       .pfnum,                   Check User Guide for details
		input  wire [10:0]  p1_bas_vfnum_i,               //                       .vfnum,                   Check User Guide for details
		output wire         p1_bas_waitrequest_o,         //           p1_bas_slave.waitrequest,             Check User Guide for details
		input  wire [63:0]  p1_bas_address_i,             //                       .address,                 Check User Guide for details
		input  wire [63:0]  p1_bas_byteenable_i,          //                       .byteenable,              Check User Guide for details
		input  wire         p1_bas_read_i,                //                       .read,                    Check User Guide for details
		output wire [511:0] p1_bas_readdata_o,            //                       .readdata,                Check User Guide for details
		output wire         p1_bas_readdatavalid_o,       //                       .readdatavalid,           Check User Guide for details
		input  wire         p1_bas_write_i,               //                       .write,                   Check User Guide for details
		input  wire [511:0] p1_bas_writedata_i,           //                       .writedata,               Check User Guide for details
		input  wire [3:0]   p1_bas_burstcount_i,          //                       .burstcount,              Check User Guide for details
		output wire [1:0]   p1_bas_response_o,            //                       .response,                Check User Guide for details
		input  wire         p1_bam_waitrequest_i,         //          p1_bam_master.waitrequest,             Check User Guide for details
		output wire [31:0]  p1_bam_address_o,             //                       .address,                 Check User Guide for details
		output wire [63:0]  p1_bam_byteenable_o,          //                       .byteenable,              Check User Guide for details
		output wire         p1_bam_read_o,                //                       .read,                    Check User Guide for details
		input  wire [511:0] p1_bam_readdata_i,            //                       .readdata,                Check User Guide for details
		input  wire         p1_bam_readdatavalid_i,       //                       .readdatavalid,           Check User Guide for details
		output wire         p1_bam_write_o,               //                       .write,                   Check User Guide for details
		output wire [511:0] p1_bam_writedata_o,           //                       .writedata,               Check User Guide for details
		output wire [3:0]   p1_bam_burstcount_o           //                       .burstcount,              Check User Guide for details
	);
endmodule

