	component pcie_g4x8x2_intel_pcie_rtile_mcdma_0 is
		port (
			app_clk                      : out std_logic;                                         -- clk
			app_rst_n                    : out std_logic;                                         -- reset_n
			bas_vfactive_i               : in  std_logic                      := 'X';             -- vfenable
			bas_pfnum_i                  : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- pfnum
			bas_vfnum_i                  : in  std_logic_vector(10 downto 0)  := (others => 'X'); -- vfnum
			bas_waitrequest_o            : out std_logic;                                         -- waitrequest
			bas_address_i                : in  std_logic_vector(63 downto 0)  := (others => 'X'); -- address
			bas_byteenable_i             : in  std_logic_vector(31 downto 0)  := (others => 'X'); -- byteenable
			bas_read_i                   : in  std_logic                      := 'X';             -- read
			bas_readdata_o               : out std_logic_vector(255 downto 0);                    -- readdata
			bas_readdatavalid_o          : out std_logic;                                         -- readdatavalid
			bas_write_i                  : in  std_logic                      := 'X';             -- write
			bas_writedata_i              : in  std_logic_vector(255 downto 0) := (others => 'X'); -- writedata
			bas_burstcount_i             : in  std_logic_vector(4 downto 0)   := (others => 'X'); -- burstcount
			bas_response_o               : out std_logic_vector(1 downto 0);                      -- response
			bam_waitrequest_i            : in  std_logic                      := 'X';             -- waitrequest
			bam_address_o                : out std_logic_vector(40 downto 0);                     -- address
			bam_byteenable_o             : out std_logic_vector(31 downto 0);                     -- byteenable
			bam_read_o                   : out std_logic;                                         -- read
			bam_readdata_i               : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			bam_readdatavalid_i          : in  std_logic                      := 'X';             -- readdatavalid
			bam_write_o                  : out std_logic;                                         -- write
			bam_writedata_o              : out std_logic_vector(255 downto 0);                    -- writedata
			bam_burstcount_o             : out std_logic_vector(4 downto 0);                      -- burstcount
			p0_app_slow_reset_status_n   : out std_logic;                                         -- reset_n
			p0_link_up_o                 : out std_logic;                                         -- link_up
			p0_dl_up_o                   : out std_logic;                                         -- dl_up
			p0_surprise_down_err_o       : out std_logic;                                         -- surprise_down_err
			p0_dl_timer_update_o         : out std_logic;                                         -- dl_timer_update
			p0_ltssm_state_delay_o       : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p0_ltssm_st_hipfifo_ovrflw_o : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p0_app_xfer_pending_i        : in  std_logic                      := 'X';             -- app_xfer_pending
			refclk0                      : in  std_logic                      := 'X';             -- clk
			refclk1                      : in  std_logic                      := 'X';             -- clk
			ninit_done                   : in  std_logic                      := 'X';             -- reset
			app_slow_clk                 : out std_logic;                                         -- clk
			rx_n_in0                     : in  std_logic                      := 'X';             -- rx_n_in0
			rx_n_in1                     : in  std_logic                      := 'X';             -- rx_n_in1
			rx_n_in2                     : in  std_logic                      := 'X';             -- rx_n_in2
			rx_n_in3                     : in  std_logic                      := 'X';             -- rx_n_in3
			rx_n_in4                     : in  std_logic                      := 'X';             -- rx_n_in4
			rx_n_in5                     : in  std_logic                      := 'X';             -- rx_n_in5
			rx_n_in6                     : in  std_logic                      := 'X';             -- rx_n_in6
			rx_n_in7                     : in  std_logic                      := 'X';             -- rx_n_in7
			rx_n_in8                     : in  std_logic                      := 'X';             -- rx_n_in8
			rx_n_in9                     : in  std_logic                      := 'X';             -- rx_n_in9
			rx_n_in10                    : in  std_logic                      := 'X';             -- rx_n_in10
			rx_n_in11                    : in  std_logic                      := 'X';             -- rx_n_in11
			rx_n_in12                    : in  std_logic                      := 'X';             -- rx_n_in12
			rx_n_in13                    : in  std_logic                      := 'X';             -- rx_n_in13
			rx_n_in14                    : in  std_logic                      := 'X';             -- rx_n_in14
			rx_n_in15                    : in  std_logic                      := 'X';             -- rx_n_in15
			rx_p_in0                     : in  std_logic                      := 'X';             -- rx_p_in0
			rx_p_in1                     : in  std_logic                      := 'X';             -- rx_p_in1
			rx_p_in2                     : in  std_logic                      := 'X';             -- rx_p_in2
			rx_p_in3                     : in  std_logic                      := 'X';             -- rx_p_in3
			rx_p_in4                     : in  std_logic                      := 'X';             -- rx_p_in4
			rx_p_in5                     : in  std_logic                      := 'X';             -- rx_p_in5
			rx_p_in6                     : in  std_logic                      := 'X';             -- rx_p_in6
			rx_p_in7                     : in  std_logic                      := 'X';             -- rx_p_in7
			rx_p_in8                     : in  std_logic                      := 'X';             -- rx_p_in8
			rx_p_in9                     : in  std_logic                      := 'X';             -- rx_p_in9
			rx_p_in10                    : in  std_logic                      := 'X';             -- rx_p_in10
			rx_p_in11                    : in  std_logic                      := 'X';             -- rx_p_in11
			rx_p_in12                    : in  std_logic                      := 'X';             -- rx_p_in12
			rx_p_in13                    : in  std_logic                      := 'X';             -- rx_p_in13
			rx_p_in14                    : in  std_logic                      := 'X';             -- rx_p_in14
			rx_p_in15                    : in  std_logic                      := 'X';             -- rx_p_in15
			tx_n_out0                    : out std_logic;                                         -- tx_n_out0
			tx_n_out1                    : out std_logic;                                         -- tx_n_out1
			tx_n_out2                    : out std_logic;                                         -- tx_n_out2
			tx_n_out3                    : out std_logic;                                         -- tx_n_out3
			tx_n_out4                    : out std_logic;                                         -- tx_n_out4
			tx_n_out5                    : out std_logic;                                         -- tx_n_out5
			tx_n_out6                    : out std_logic;                                         -- tx_n_out6
			tx_n_out7                    : out std_logic;                                         -- tx_n_out7
			tx_n_out8                    : out std_logic;                                         -- tx_n_out8
			tx_n_out9                    : out std_logic;                                         -- tx_n_out9
			tx_n_out10                   : out std_logic;                                         -- tx_n_out10
			tx_n_out11                   : out std_logic;                                         -- tx_n_out11
			tx_n_out12                   : out std_logic;                                         -- tx_n_out12
			tx_n_out13                   : out std_logic;                                         -- tx_n_out13
			tx_n_out14                   : out std_logic;                                         -- tx_n_out14
			tx_n_out15                   : out std_logic;                                         -- tx_n_out15
			tx_p_out0                    : out std_logic;                                         -- tx_p_out0
			tx_p_out1                    : out std_logic;                                         -- tx_p_out1
			tx_p_out2                    : out std_logic;                                         -- tx_p_out2
			tx_p_out3                    : out std_logic;                                         -- tx_p_out3
			tx_p_out4                    : out std_logic;                                         -- tx_p_out4
			tx_p_out5                    : out std_logic;                                         -- tx_p_out5
			tx_p_out6                    : out std_logic;                                         -- tx_p_out6
			tx_p_out7                    : out std_logic;                                         -- tx_p_out7
			tx_p_out8                    : out std_logic;                                         -- tx_p_out8
			tx_p_out9                    : out std_logic;                                         -- tx_p_out9
			tx_p_out10                   : out std_logic;                                         -- tx_p_out10
			tx_p_out11                   : out std_logic;                                         -- tx_p_out11
			tx_p_out12                   : out std_logic;                                         -- tx_p_out12
			tx_p_out13                   : out std_logic;                                         -- tx_p_out13
			tx_p_out14                   : out std_logic;                                         -- tx_p_out14
			tx_p_out15                   : out std_logic;                                         -- tx_p_out15
			pin_perst_n                  : in  std_logic                      := 'X';             -- reset_n
			p1_app_slow_reset_status_n   : out std_logic;                                         -- reset_n
			p1_link_up_o                 : out std_logic;                                         -- link_up
			p1_dl_up_o                   : out std_logic;                                         -- dl_up
			p1_surprise_down_err_o       : out std_logic;                                         -- surprise_down_err
			p1_dl_timer_update_o         : out std_logic;                                         -- dl_timer_update
			p1_ltssm_state_delay_o       : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p1_ltssm_st_hipfifo_ovrflw_o : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p1_app_xfer_pending_i        : in  std_logic                      := 'X';             -- app_xfer_pending
			p1_bas_vfactive_i            : in  std_logic                      := 'X';             -- vfenable
			p1_bas_pfnum_i               : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- pfnum
			p1_bas_vfnum_i               : in  std_logic_vector(10 downto 0)  := (others => 'X'); -- vfnum
			p1_bas_waitrequest_o         : out std_logic;                                         -- waitrequest
			p1_bas_address_i             : in  std_logic_vector(63 downto 0)  := (others => 'X'); -- address
			p1_bas_byteenable_i          : in  std_logic_vector(31 downto 0)  := (others => 'X'); -- byteenable
			p1_bas_read_i                : in  std_logic                      := 'X';             -- read
			p1_bas_readdata_o            : out std_logic_vector(255 downto 0);                    -- readdata
			p1_bas_readdatavalid_o       : out std_logic;                                         -- readdatavalid
			p1_bas_write_i               : in  std_logic                      := 'X';             -- write
			p1_bas_writedata_i           : in  std_logic_vector(255 downto 0) := (others => 'X'); -- writedata
			p1_bas_burstcount_i          : in  std_logic_vector(4 downto 0)   := (others => 'X'); -- burstcount
			p1_bas_response_o            : out std_logic_vector(1 downto 0);                      -- response
			p1_bam_waitrequest_i         : in  std_logic                      := 'X';             -- waitrequest
			p1_bam_address_o             : out std_logic_vector(39 downto 0);                     -- address
			p1_bam_byteenable_o          : out std_logic_vector(31 downto 0);                     -- byteenable
			p1_bam_read_o                : out std_logic;                                         -- read
			p1_bam_readdata_i            : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			p1_bam_readdatavalid_i       : in  std_logic                      := 'X';             -- readdatavalid
			p1_bam_write_o               : out std_logic;                                         -- write
			p1_bam_writedata_o           : out std_logic_vector(255 downto 0);                    -- writedata
			p1_bam_burstcount_o          : out std_logic_vector(4 downto 0)                       -- burstcount
		);
	end component pcie_g4x8x2_intel_pcie_rtile_mcdma_0;

	u0 : component pcie_g4x8x2_intel_pcie_rtile_mcdma_0
		port map (
			app_clk                      => CONNECTED_TO_app_clk,                      --                app_clk.clk
			app_rst_n                    => CONNECTED_TO_app_rst_n,                    --      app_nreset_status.reset_n
			bas_vfactive_i               => CONNECTED_TO_bas_vfactive_i,               --         p0_bas_conduit.vfenable
			bas_pfnum_i                  => CONNECTED_TO_bas_pfnum_i,                  --                       .pfnum
			bas_vfnum_i                  => CONNECTED_TO_bas_vfnum_i,                  --                       .vfnum
			bas_waitrequest_o            => CONNECTED_TO_bas_waitrequest_o,            --           p0_bas_slave.waitrequest
			bas_address_i                => CONNECTED_TO_bas_address_i,                --                       .address
			bas_byteenable_i             => CONNECTED_TO_bas_byteenable_i,             --                       .byteenable
			bas_read_i                   => CONNECTED_TO_bas_read_i,                   --                       .read
			bas_readdata_o               => CONNECTED_TO_bas_readdata_o,               --                       .readdata
			bas_readdatavalid_o          => CONNECTED_TO_bas_readdatavalid_o,          --                       .readdatavalid
			bas_write_i                  => CONNECTED_TO_bas_write_i,                  --                       .write
			bas_writedata_i              => CONNECTED_TO_bas_writedata_i,              --                       .writedata
			bas_burstcount_i             => CONNECTED_TO_bas_burstcount_i,             --                       .burstcount
			bas_response_o               => CONNECTED_TO_bas_response_o,               --                       .response
			bam_waitrequest_i            => CONNECTED_TO_bam_waitrequest_i,            --          p0_bam_master.waitrequest
			bam_address_o                => CONNECTED_TO_bam_address_o,                --                       .address
			bam_byteenable_o             => CONNECTED_TO_bam_byteenable_o,             --                       .byteenable
			bam_read_o                   => CONNECTED_TO_bam_read_o,                   --                       .read
			bam_readdata_i               => CONNECTED_TO_bam_readdata_i,               --                       .readdata
			bam_readdatavalid_i          => CONNECTED_TO_bam_readdatavalid_i,          --                       .readdatavalid
			bam_write_o                  => CONNECTED_TO_bam_write_o,                  --                       .write
			bam_writedata_o              => CONNECTED_TO_bam_writedata_o,              --                       .writedata
			bam_burstcount_o             => CONNECTED_TO_bam_burstcount_o,             --                       .burstcount
			p0_app_slow_reset_status_n   => CONNECTED_TO_p0_app_slow_reset_status_n,   -- p0_slow_reset_status_n.reset_n
			p0_link_up_o                 => CONNECTED_TO_p0_link_up_o,                 --          p0_hip_status.link_up
			p0_dl_up_o                   => CONNECTED_TO_p0_dl_up_o,                   --                       .dl_up
			p0_surprise_down_err_o       => CONNECTED_TO_p0_surprise_down_err_o,       --                       .surprise_down_err
			p0_dl_timer_update_o         => CONNECTED_TO_p0_dl_timer_update_o,         --                       .dl_timer_update
			p0_ltssm_state_delay_o       => CONNECTED_TO_p0_ltssm_state_delay_o,       --                       .ltssm_state_delay
			p0_ltssm_st_hipfifo_ovrflw_o => CONNECTED_TO_p0_ltssm_st_hipfifo_ovrflw_o, --                       .ltssm_st_hipfifo_ovrflw
			p0_app_xfer_pending_i        => CONNECTED_TO_p0_app_xfer_pending_i,        --          p0_power_mgnt.app_xfer_pending
			refclk0                      => CONNECTED_TO_refclk0,                      --                refclk0.clk
			refclk1                      => CONNECTED_TO_refclk1,                      --                refclk1.clk
			ninit_done                   => CONNECTED_TO_ninit_done,                   --             ninit_done.reset
			app_slow_clk                 => CONNECTED_TO_app_slow_clk,                 --           app_slow_clk.clk
			rx_n_in0                     => CONNECTED_TO_rx_n_in0,                     --             hip_serial.rx_n_in0
			rx_n_in1                     => CONNECTED_TO_rx_n_in1,                     --                       .rx_n_in1
			rx_n_in2                     => CONNECTED_TO_rx_n_in2,                     --                       .rx_n_in2
			rx_n_in3                     => CONNECTED_TO_rx_n_in3,                     --                       .rx_n_in3
			rx_n_in4                     => CONNECTED_TO_rx_n_in4,                     --                       .rx_n_in4
			rx_n_in5                     => CONNECTED_TO_rx_n_in5,                     --                       .rx_n_in5
			rx_n_in6                     => CONNECTED_TO_rx_n_in6,                     --                       .rx_n_in6
			rx_n_in7                     => CONNECTED_TO_rx_n_in7,                     --                       .rx_n_in7
			rx_n_in8                     => CONNECTED_TO_rx_n_in8,                     --                       .rx_n_in8
			rx_n_in9                     => CONNECTED_TO_rx_n_in9,                     --                       .rx_n_in9
			rx_n_in10                    => CONNECTED_TO_rx_n_in10,                    --                       .rx_n_in10
			rx_n_in11                    => CONNECTED_TO_rx_n_in11,                    --                       .rx_n_in11
			rx_n_in12                    => CONNECTED_TO_rx_n_in12,                    --                       .rx_n_in12
			rx_n_in13                    => CONNECTED_TO_rx_n_in13,                    --                       .rx_n_in13
			rx_n_in14                    => CONNECTED_TO_rx_n_in14,                    --                       .rx_n_in14
			rx_n_in15                    => CONNECTED_TO_rx_n_in15,                    --                       .rx_n_in15
			rx_p_in0                     => CONNECTED_TO_rx_p_in0,                     --                       .rx_p_in0
			rx_p_in1                     => CONNECTED_TO_rx_p_in1,                     --                       .rx_p_in1
			rx_p_in2                     => CONNECTED_TO_rx_p_in2,                     --                       .rx_p_in2
			rx_p_in3                     => CONNECTED_TO_rx_p_in3,                     --                       .rx_p_in3
			rx_p_in4                     => CONNECTED_TO_rx_p_in4,                     --                       .rx_p_in4
			rx_p_in5                     => CONNECTED_TO_rx_p_in5,                     --                       .rx_p_in5
			rx_p_in6                     => CONNECTED_TO_rx_p_in6,                     --                       .rx_p_in6
			rx_p_in7                     => CONNECTED_TO_rx_p_in7,                     --                       .rx_p_in7
			rx_p_in8                     => CONNECTED_TO_rx_p_in8,                     --                       .rx_p_in8
			rx_p_in9                     => CONNECTED_TO_rx_p_in9,                     --                       .rx_p_in9
			rx_p_in10                    => CONNECTED_TO_rx_p_in10,                    --                       .rx_p_in10
			rx_p_in11                    => CONNECTED_TO_rx_p_in11,                    --                       .rx_p_in11
			rx_p_in12                    => CONNECTED_TO_rx_p_in12,                    --                       .rx_p_in12
			rx_p_in13                    => CONNECTED_TO_rx_p_in13,                    --                       .rx_p_in13
			rx_p_in14                    => CONNECTED_TO_rx_p_in14,                    --                       .rx_p_in14
			rx_p_in15                    => CONNECTED_TO_rx_p_in15,                    --                       .rx_p_in15
			tx_n_out0                    => CONNECTED_TO_tx_n_out0,                    --                       .tx_n_out0
			tx_n_out1                    => CONNECTED_TO_tx_n_out1,                    --                       .tx_n_out1
			tx_n_out2                    => CONNECTED_TO_tx_n_out2,                    --                       .tx_n_out2
			tx_n_out3                    => CONNECTED_TO_tx_n_out3,                    --                       .tx_n_out3
			tx_n_out4                    => CONNECTED_TO_tx_n_out4,                    --                       .tx_n_out4
			tx_n_out5                    => CONNECTED_TO_tx_n_out5,                    --                       .tx_n_out5
			tx_n_out6                    => CONNECTED_TO_tx_n_out6,                    --                       .tx_n_out6
			tx_n_out7                    => CONNECTED_TO_tx_n_out7,                    --                       .tx_n_out7
			tx_n_out8                    => CONNECTED_TO_tx_n_out8,                    --                       .tx_n_out8
			tx_n_out9                    => CONNECTED_TO_tx_n_out9,                    --                       .tx_n_out9
			tx_n_out10                   => CONNECTED_TO_tx_n_out10,                   --                       .tx_n_out10
			tx_n_out11                   => CONNECTED_TO_tx_n_out11,                   --                       .tx_n_out11
			tx_n_out12                   => CONNECTED_TO_tx_n_out12,                   --                       .tx_n_out12
			tx_n_out13                   => CONNECTED_TO_tx_n_out13,                   --                       .tx_n_out13
			tx_n_out14                   => CONNECTED_TO_tx_n_out14,                   --                       .tx_n_out14
			tx_n_out15                   => CONNECTED_TO_tx_n_out15,                   --                       .tx_n_out15
			tx_p_out0                    => CONNECTED_TO_tx_p_out0,                    --                       .tx_p_out0
			tx_p_out1                    => CONNECTED_TO_tx_p_out1,                    --                       .tx_p_out1
			tx_p_out2                    => CONNECTED_TO_tx_p_out2,                    --                       .tx_p_out2
			tx_p_out3                    => CONNECTED_TO_tx_p_out3,                    --                       .tx_p_out3
			tx_p_out4                    => CONNECTED_TO_tx_p_out4,                    --                       .tx_p_out4
			tx_p_out5                    => CONNECTED_TO_tx_p_out5,                    --                       .tx_p_out5
			tx_p_out6                    => CONNECTED_TO_tx_p_out6,                    --                       .tx_p_out6
			tx_p_out7                    => CONNECTED_TO_tx_p_out7,                    --                       .tx_p_out7
			tx_p_out8                    => CONNECTED_TO_tx_p_out8,                    --                       .tx_p_out8
			tx_p_out9                    => CONNECTED_TO_tx_p_out9,                    --                       .tx_p_out9
			tx_p_out10                   => CONNECTED_TO_tx_p_out10,                   --                       .tx_p_out10
			tx_p_out11                   => CONNECTED_TO_tx_p_out11,                   --                       .tx_p_out11
			tx_p_out12                   => CONNECTED_TO_tx_p_out12,                   --                       .tx_p_out12
			tx_p_out13                   => CONNECTED_TO_tx_p_out13,                   --                       .tx_p_out13
			tx_p_out14                   => CONNECTED_TO_tx_p_out14,                   --                       .tx_p_out14
			tx_p_out15                   => CONNECTED_TO_tx_p_out15,                   --                       .tx_p_out15
			pin_perst_n                  => CONNECTED_TO_pin_perst_n,                  --              pin_perst.reset_n
			p1_app_slow_reset_status_n   => CONNECTED_TO_p1_app_slow_reset_status_n,   -- p1_slow_reset_status_n.reset_n
			p1_link_up_o                 => CONNECTED_TO_p1_link_up_o,                 --          p1_hip_status.link_up
			p1_dl_up_o                   => CONNECTED_TO_p1_dl_up_o,                   --                       .dl_up
			p1_surprise_down_err_o       => CONNECTED_TO_p1_surprise_down_err_o,       --                       .surprise_down_err
			p1_dl_timer_update_o         => CONNECTED_TO_p1_dl_timer_update_o,         --                       .dl_timer_update
			p1_ltssm_state_delay_o       => CONNECTED_TO_p1_ltssm_state_delay_o,       --                       .ltssm_state_delay
			p1_ltssm_st_hipfifo_ovrflw_o => CONNECTED_TO_p1_ltssm_st_hipfifo_ovrflw_o, --                       .ltssm_st_hipfifo_ovrflw
			p1_app_xfer_pending_i        => CONNECTED_TO_p1_app_xfer_pending_i,        --          p1_power_mgnt.app_xfer_pending
			p1_bas_vfactive_i            => CONNECTED_TO_p1_bas_vfactive_i,            --         p1_bas_conduit.vfenable
			p1_bas_pfnum_i               => CONNECTED_TO_p1_bas_pfnum_i,               --                       .pfnum
			p1_bas_vfnum_i               => CONNECTED_TO_p1_bas_vfnum_i,               --                       .vfnum
			p1_bas_waitrequest_o         => CONNECTED_TO_p1_bas_waitrequest_o,         --           p1_bas_slave.waitrequest
			p1_bas_address_i             => CONNECTED_TO_p1_bas_address_i,             --                       .address
			p1_bas_byteenable_i          => CONNECTED_TO_p1_bas_byteenable_i,          --                       .byteenable
			p1_bas_read_i                => CONNECTED_TO_p1_bas_read_i,                --                       .read
			p1_bas_readdata_o            => CONNECTED_TO_p1_bas_readdata_o,            --                       .readdata
			p1_bas_readdatavalid_o       => CONNECTED_TO_p1_bas_readdatavalid_o,       --                       .readdatavalid
			p1_bas_write_i               => CONNECTED_TO_p1_bas_write_i,               --                       .write
			p1_bas_writedata_i           => CONNECTED_TO_p1_bas_writedata_i,           --                       .writedata
			p1_bas_burstcount_i          => CONNECTED_TO_p1_bas_burstcount_i,          --                       .burstcount
			p1_bas_response_o            => CONNECTED_TO_p1_bas_response_o,            --                       .response
			p1_bam_waitrequest_i         => CONNECTED_TO_p1_bam_waitrequest_i,         --          p1_bam_master.waitrequest
			p1_bam_address_o             => CONNECTED_TO_p1_bam_address_o,             --                       .address
			p1_bam_byteenable_o          => CONNECTED_TO_p1_bam_byteenable_o,          --                       .byteenable
			p1_bam_read_o                => CONNECTED_TO_p1_bam_read_o,                --                       .read
			p1_bam_readdata_i            => CONNECTED_TO_p1_bam_readdata_i,            --                       .readdata
			p1_bam_readdatavalid_i       => CONNECTED_TO_p1_bam_readdatavalid_i,       --                       .readdatavalid
			p1_bam_write_o               => CONNECTED_TO_p1_bam_write_o,               --                       .write
			p1_bam_writedata_o           => CONNECTED_TO_p1_bam_writedata_o,           --                       .writedata
			p1_bam_burstcount_o          => CONNECTED_TO_p1_bam_burstcount_o           --                       .burstcount
		);

