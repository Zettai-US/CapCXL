// pcie_g4x8x2.v
//
// CapCXL PCIe Gen5 2x8 enumeration bring-up wrapper.
// This keeps only the R-Tile HIP and reset-release IP in the active path.

`timescale 1 ps / 1 ps

module pcie_g4x8x2 (
		input  wire  clk_clk,               //        clk.clk
		input  wire  refclk0_clk,           //    refclk0.clk
		input  wire  refclk1_clk,           //    refclk1.clk
		input  wire  hip_serial_rx_n_in0,   // hip_serial.rx_n_in0
		input  wire  hip_serial_rx_n_in1,   //           .rx_n_in1
		input  wire  hip_serial_rx_n_in2,   //           .rx_n_in2
		input  wire  hip_serial_rx_n_in3,   //           .rx_n_in3
		input  wire  hip_serial_rx_n_in4,   //           .rx_n_in4
		input  wire  hip_serial_rx_n_in5,   //           .rx_n_in5
		input  wire  hip_serial_rx_n_in6,   //           .rx_n_in6
		input  wire  hip_serial_rx_n_in7,   //           .rx_n_in7
		input  wire  hip_serial_rx_n_in8,   //           .rx_n_in8
		input  wire  hip_serial_rx_n_in9,   //           .rx_n_in9
		input  wire  hip_serial_rx_n_in10,  //           .rx_n_in10
		input  wire  hip_serial_rx_n_in11,  //           .rx_n_in11
		input  wire  hip_serial_rx_n_in12,  //           .rx_n_in12
		input  wire  hip_serial_rx_n_in13,  //           .rx_n_in13
		input  wire  hip_serial_rx_n_in14,  //           .rx_n_in14
		input  wire  hip_serial_rx_n_in15,  //           .rx_n_in15
		input  wire  hip_serial_rx_p_in0,   //           .rx_p_in0
		input  wire  hip_serial_rx_p_in1,   //           .rx_p_in1
		input  wire  hip_serial_rx_p_in2,   //           .rx_p_in2
		input  wire  hip_serial_rx_p_in3,   //           .rx_p_in3
		input  wire  hip_serial_rx_p_in4,   //           .rx_p_in4
		input  wire  hip_serial_rx_p_in5,   //           .rx_p_in5
		input  wire  hip_serial_rx_p_in6,   //           .rx_p_in6
		input  wire  hip_serial_rx_p_in7,   //           .rx_p_in7
		input  wire  hip_serial_rx_p_in8,   //           .rx_p_in8
		input  wire  hip_serial_rx_p_in9,   //           .rx_p_in9
		input  wire  hip_serial_rx_p_in10,  //           .rx_p_in10
		input  wire  hip_serial_rx_p_in11,  //           .rx_p_in11
		input  wire  hip_serial_rx_p_in12,  //           .rx_p_in12
		input  wire  hip_serial_rx_p_in13,  //           .rx_p_in13
		input  wire  hip_serial_rx_p_in14,  //           .rx_p_in14
		input  wire  hip_serial_rx_p_in15,  //           .rx_p_in15
		output wire  hip_serial_tx_n_out0,  //           .tx_n_out0
		output wire  hip_serial_tx_n_out1,  //           .tx_n_out1
		output wire  hip_serial_tx_n_out2,  //           .tx_n_out2
		output wire  hip_serial_tx_n_out3,  //           .tx_n_out3
		output wire  hip_serial_tx_n_out4,  //           .tx_n_out4
		output wire  hip_serial_tx_n_out5,  //           .tx_n_out5
		output wire  hip_serial_tx_n_out6,  //           .tx_n_out6
		output wire  hip_serial_tx_n_out7,  //           .tx_n_out7
		output wire  hip_serial_tx_n_out8,  //           .tx_n_out8
		output wire  hip_serial_tx_n_out9,  //           .tx_n_out9
		output wire  hip_serial_tx_n_out10, //           .tx_n_out10
		output wire  hip_serial_tx_n_out11, //           .tx_n_out11
		output wire  hip_serial_tx_n_out12, //           .tx_n_out12
		output wire  hip_serial_tx_n_out13, //           .tx_n_out13
		output wire  hip_serial_tx_n_out14, //           .tx_n_out14
		output wire  hip_serial_tx_n_out15, //           .tx_n_out15
		output wire  hip_serial_tx_p_out0,  //           .tx_p_out0
		output wire  hip_serial_tx_p_out1,  //           .tx_p_out1
		output wire  hip_serial_tx_p_out2,  //           .tx_p_out2
		output wire  hip_serial_tx_p_out3,  //           .tx_p_out3
		output wire  hip_serial_tx_p_out4,  //           .tx_p_out4
		output wire  hip_serial_tx_p_out5,  //           .tx_p_out5
		output wire  hip_serial_tx_p_out6,  //           .tx_p_out6
		output wire  hip_serial_tx_p_out7,  //           .tx_p_out7
		output wire  hip_serial_tx_p_out8,  //           .tx_p_out8
		output wire  hip_serial_tx_p_out9,  //           .tx_p_out9
		output wire  hip_serial_tx_p_out10, //           .tx_p_out10
		output wire  hip_serial_tx_p_out11, //           .tx_p_out11
		output wire  hip_serial_tx_p_out12, //           .tx_p_out12
		output wire  hip_serial_tx_p_out13, //           .tx_p_out13
		output wire  hip_serial_tx_p_out14, //           .tx_p_out14
		output wire  hip_serial_tx_p_out15, //           .tx_p_out15
		input  wire  pin_perst_reset_n,     //  pin_perst.reset_n
		input  wire  reset_reset            //      reset.reset
	);

	wire unused_user_inputs;
	assign unused_user_inputs = clk_clk | reset_reset;

	(* keep = "true" *) wire        app_clk;
	(* keep = "true" *) wire        app_rst_n;
	(* keep = "true" *) wire        ninit_done;
	(* keep = "true" *) wire        p0_app_slow_reset_status_n;
	(* keep = "true" *) wire        p0_link_up;
	(* keep = "true" *) wire        p0_dl_up;
	(* keep = "true" *) wire        p0_surprise_down_err;
	(* keep = "true" *) wire        p0_dl_timer_update;
	(* keep = "true" *) wire [5:0]  p0_ltssm_state_delay;
	(* keep = "true" *) wire        p0_ltssm_st_hipfifo_ovrflw;
	(* keep = "true" *) wire        p1_app_slow_reset_status_n;
	(* keep = "true" *) wire        p1_link_up;
	(* keep = "true" *) wire        p1_dl_up;
	(* keep = "true" *) wire        p1_surprise_down_err;
	(* keep = "true" *) wire        p1_dl_timer_update;
	(* keep = "true" *) wire [5:0]  p1_ltssm_state_delay;
	(* keep = "true" *) wire        p1_ltssm_st_hipfifo_ovrflw;
		(* keep = "true" *) wire [31:0] pcie_g5_2x8_probe_bus;
		(* keep = "true", preserve = "true", noprune = "true" *) reg [31:0] pcie_g5_2x8_probe_bus_q;
		wire capcxl_issp_source_unused;

	wire p0_bam_read;
	wire p1_bam_read;
	reg  p0_bam_readdatavalid;
	reg  p1_bam_readdatavalid;

		always @(posedge app_clk or negedge app_rst_n) begin
			if (!app_rst_n) begin
				p0_bam_readdatavalid <= 1'b0;
				p1_bam_readdatavalid <= 1'b0;
				pcie_g5_2x8_probe_bus_q <= 32'b0;
			end else begin
				p0_bam_readdatavalid <= p0_bam_read;
				p1_bam_readdatavalid <= p1_bam_read;
				pcie_g5_2x8_probe_bus_q <= pcie_g5_2x8_probe_bus;
			end
		end

		assign pcie_g5_2x8_probe_bus = {
			ninit_done,
			app_rst_n,
		p0_app_slow_reset_status_n,
		p0_link_up,
		p0_dl_up,
		p0_surprise_down_err,
		p0_dl_timer_update,
		p0_ltssm_st_hipfifo_ovrflw,
		p0_ltssm_state_delay,
		p1_app_slow_reset_status_n,
		p1_link_up,
		p1_dl_up,
		p1_surprise_down_err,
		p1_dl_timer_update,
		p1_ltssm_st_hipfifo_ovrflw,
		p1_ltssm_state_delay,
			6'b000000
		};

		altsource_probe #(
			.instance_id("capcxl_pcie_status"),
			.probe_width(64),
			.source_width(1),
			.source_initial_value("0"),
			.sync_source_clk("NO"),
			.enable_metastability("NO")
		) capcxl_pcie_status_issp (
			.probe({pcie_g5_2x8_probe_bus_q, pcie_g5_2x8_probe_bus}),
			.source(capcxl_issp_source_unused),
			.source_clk(app_clk),
			.source_ena(1'b1)
		);

	pcie_g4x8x2_s10_user_rst_clkgate_0 s10_user_rst_clkgate_0 (
		.ninit_done (ninit_done)
	);

	pcie_g4x8x2_intel_pcie_rtile_mcdma_0 intel_pcie_rtile_mcdma_0 (
		.app_clk                      (app_clk),
		.app_rst_n                    (app_rst_n),

		.bas_vfactive_i               (1'b0),
		.bas_pfnum_i                  (3'b000),
		.bas_vfnum_i                  (11'b00000000000),
		.bas_waitrequest_o            (),
		.bas_address_i                (64'b0),
		.bas_byteenable_i             (64'b0),
		.bas_read_i                   (1'b0),
		.bas_readdata_o               (),
		.bas_readdatavalid_o          (),
		.bas_write_i                  (1'b0),
		.bas_writedata_i              (512'b0),
		.bas_burstcount_i             (4'b0000),
		.bas_response_o               (),

		.bam_waitrequest_i            (1'b0),
		.bam_address_o                (),
		.bam_byteenable_o             (),
		.bam_read_o                   (p0_bam_read),
		.bam_readdata_i               (512'b0),
		.bam_readdatavalid_i          (p0_bam_readdatavalid),
		.bam_write_o                  (),
		.bam_writedata_o              (),
		.bam_burstcount_o             (),

		.p0_app_slow_reset_status_n   (p0_app_slow_reset_status_n),
		.p0_link_up_o                 (p0_link_up),
		.p0_dl_up_o                   (p0_dl_up),
		.p0_surprise_down_err_o       (p0_surprise_down_err),
		.p0_dl_timer_update_o         (p0_dl_timer_update),
		.p0_ltssm_state_delay_o       (p0_ltssm_state_delay),
		.p0_ltssm_st_hipfifo_ovrflw_o (p0_ltssm_st_hipfifo_ovrflw),
		.p0_app_xfer_pending_i        (1'b0),

		.refclk0                      (refclk0_clk),
		.refclk1                      (refclk1_clk),
		.ninit_done                   (ninit_done),
		.app_slow_clk                 (),

		.rx_n_in0                     (hip_serial_rx_n_in0),
		.rx_n_in1                     (hip_serial_rx_n_in1),
		.rx_n_in2                     (hip_serial_rx_n_in2),
		.rx_n_in3                     (hip_serial_rx_n_in3),
		.rx_n_in4                     (hip_serial_rx_n_in4),
		.rx_n_in5                     (hip_serial_rx_n_in5),
		.rx_n_in6                     (hip_serial_rx_n_in6),
		.rx_n_in7                     (hip_serial_rx_n_in7),
		.rx_n_in8                     (hip_serial_rx_n_in8),
		.rx_n_in9                     (hip_serial_rx_n_in9),
		.rx_n_in10                    (hip_serial_rx_n_in10),
		.rx_n_in11                    (hip_serial_rx_n_in11),
		.rx_n_in12                    (hip_serial_rx_n_in12),
		.rx_n_in13                    (hip_serial_rx_n_in13),
		.rx_n_in14                    (hip_serial_rx_n_in14),
		.rx_n_in15                    (hip_serial_rx_n_in15),
		.rx_p_in0                     (hip_serial_rx_p_in0),
		.rx_p_in1                     (hip_serial_rx_p_in1),
		.rx_p_in2                     (hip_serial_rx_p_in2),
		.rx_p_in3                     (hip_serial_rx_p_in3),
		.rx_p_in4                     (hip_serial_rx_p_in4),
		.rx_p_in5                     (hip_serial_rx_p_in5),
		.rx_p_in6                     (hip_serial_rx_p_in6),
		.rx_p_in7                     (hip_serial_rx_p_in7),
		.rx_p_in8                     (hip_serial_rx_p_in8),
		.rx_p_in9                     (hip_serial_rx_p_in9),
		.rx_p_in10                    (hip_serial_rx_p_in10),
		.rx_p_in11                    (hip_serial_rx_p_in11),
		.rx_p_in12                    (hip_serial_rx_p_in12),
		.rx_p_in13                    (hip_serial_rx_p_in13),
		.rx_p_in14                    (hip_serial_rx_p_in14),
		.rx_p_in15                    (hip_serial_rx_p_in15),
		.tx_n_out0                    (hip_serial_tx_n_out0),
		.tx_n_out1                    (hip_serial_tx_n_out1),
		.tx_n_out2                    (hip_serial_tx_n_out2),
		.tx_n_out3                    (hip_serial_tx_n_out3),
		.tx_n_out4                    (hip_serial_tx_n_out4),
		.tx_n_out5                    (hip_serial_tx_n_out5),
		.tx_n_out6                    (hip_serial_tx_n_out6),
		.tx_n_out7                    (hip_serial_tx_n_out7),
		.tx_n_out8                    (hip_serial_tx_n_out8),
		.tx_n_out9                    (hip_serial_tx_n_out9),
		.tx_n_out10                   (hip_serial_tx_n_out10),
		.tx_n_out11                   (hip_serial_tx_n_out11),
		.tx_n_out12                   (hip_serial_tx_n_out12),
		.tx_n_out13                   (hip_serial_tx_n_out13),
		.tx_n_out14                   (hip_serial_tx_n_out14),
		.tx_n_out15                   (hip_serial_tx_n_out15),
		.tx_p_out0                    (hip_serial_tx_p_out0),
		.tx_p_out1                    (hip_serial_tx_p_out1),
		.tx_p_out2                    (hip_serial_tx_p_out2),
		.tx_p_out3                    (hip_serial_tx_p_out3),
		.tx_p_out4                    (hip_serial_tx_p_out4),
		.tx_p_out5                    (hip_serial_tx_p_out5),
		.tx_p_out6                    (hip_serial_tx_p_out6),
		.tx_p_out7                    (hip_serial_tx_p_out7),
		.tx_p_out8                    (hip_serial_tx_p_out8),
		.tx_p_out9                    (hip_serial_tx_p_out9),
		.tx_p_out10                   (hip_serial_tx_p_out10),
		.tx_p_out11                   (hip_serial_tx_p_out11),
		.tx_p_out12                   (hip_serial_tx_p_out12),
		.tx_p_out13                   (hip_serial_tx_p_out13),
		.tx_p_out14                   (hip_serial_tx_p_out14),
		.tx_p_out15                   (hip_serial_tx_p_out15),
		.pin_perst_n                  (pin_perst_reset_n),

		.p1_app_slow_reset_status_n   (p1_app_slow_reset_status_n),
		.p1_link_up_o                 (p1_link_up),
		.p1_dl_up_o                   (p1_dl_up),
		.p1_surprise_down_err_o       (p1_surprise_down_err),
		.p1_dl_timer_update_o         (p1_dl_timer_update),
		.p1_ltssm_state_delay_o       (p1_ltssm_state_delay),
		.p1_ltssm_st_hipfifo_ovrflw_o (p1_ltssm_st_hipfifo_ovrflw),
		.p1_app_xfer_pending_i        (1'b0),

		.p1_bas_vfactive_i            (1'b0),
		.p1_bas_pfnum_i               (3'b000),
		.p1_bas_vfnum_i               (11'b00000000000),
		.p1_bas_waitrequest_o         (),
		.p1_bas_address_i             (64'b0),
		.p1_bas_byteenable_i          (64'b0),
		.p1_bas_read_i                (1'b0),
		.p1_bas_readdata_o            (),
		.p1_bas_readdatavalid_o       (),
		.p1_bas_write_i               (1'b0),
		.p1_bas_writedata_i           (512'b0),
		.p1_bas_burstcount_i          (4'b0000),
		.p1_bas_response_o            (),

		.p1_bam_waitrequest_i         (1'b0),
		.p1_bam_address_o             (),
		.p1_bam_byteenable_o          (),
		.p1_bam_read_o                (p1_bam_read),
		.p1_bam_readdata_i            (512'b0),
		.p1_bam_readdatavalid_i       (p1_bam_readdatavalid),
		.p1_bam_write_o               (),
		.p1_bam_writedata_o           (),
		.p1_bam_burstcount_o          ()
	);

endmodule
