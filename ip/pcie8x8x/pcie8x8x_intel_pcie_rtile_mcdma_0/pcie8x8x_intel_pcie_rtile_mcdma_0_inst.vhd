	component pcie8x8x_intel_pcie_rtile_mcdma_0 is
		port (
			app_clk                                       : out std_logic;                                         -- clk
			app_rst_n                                     : out std_logic;                                         -- reset_n
			bam_waitrequest_i                             : in  std_logic                      := 'X';             -- waitrequest
			bam_address_o                                 : out std_logic_vector(40 downto 0);                     -- address
			bam_byteenable_o                              : out std_logic_vector(31 downto 0);                     -- byteenable
			bam_read_o                                    : out std_logic;                                         -- read
			bam_readdata_i                                : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			bam_readdatavalid_i                           : in  std_logic                      := 'X';             -- readdatavalid
			bam_write_o                                   : out std_logic;                                         -- write
			bam_writedata_o                               : out std_logic_vector(255 downto 0);                    -- writedata
			bam_burstcount_o                              : out std_logic_vector(4 downto 0);                      -- burstcount
			p0_app_slow_reset_status_n                    : out std_logic;                                         -- reset_n
			p0_link_up_o                                  : out std_logic;                                         -- link_up
			p0_dl_up_o                                    : out std_logic;                                         -- dl_up
			p0_surprise_down_err_o                        : out std_logic;                                         -- surprise_down_err
			p0_dl_timer_update_o                          : out std_logic;                                         -- dl_timer_update
			p0_ltssm_state_delay_o                        : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p0_ltssm_st_hipfifo_ovrflw_o                  : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p0_app_xfer_pending_i                         : in  std_logic                      := 'X';             -- app_xfer_pending
			refclk0                                       : in  std_logic                      := 'X';             -- clk
			refclk1                                       : in  std_logic                      := 'X';             -- clk
			ninit_done                                    : in  std_logic                      := 'X';             -- reset
			reconfig_clk                                  : in  std_logic                      := 'X';             -- clk
			reconfig_address                              : in  std_logic_vector(20 downto 0)  := (others => 'X'); -- address
			reconfig_read                                 : in  std_logic                      := 'X';             -- read
			reconfig_readdata                             : out std_logic_vector(7 downto 0);                      -- readdata
			reconfig_readdatavalid                        : out std_logic;                                         -- readdatavalid
			reconfig_write                                : in  std_logic                      := 'X';             -- write
			reconfig_writedata                            : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- writedata
			reconfig_waitrequest                          : out std_logic;                                         -- waitrequest
			reconfig_reserved_out                         : out std_logic_vector(4 downto 0);                      -- reserved_out
			app_slow_clk                                  : out std_logic;                                         -- clk
			dtk_reconfig_clk                              : out std_logic;                                         -- clk
			dummy_user_avmm_rst                           : in  std_logic                      := 'X';             -- reset
			rx_n_in0                                      : in  std_logic                      := 'X';             -- rx_n_in0
			rx_n_in1                                      : in  std_logic                      := 'X';             -- rx_n_in1
			rx_n_in2                                      : in  std_logic                      := 'X';             -- rx_n_in2
			rx_n_in3                                      : in  std_logic                      := 'X';             -- rx_n_in3
			rx_n_in4                                      : in  std_logic                      := 'X';             -- rx_n_in4
			rx_n_in5                                      : in  std_logic                      := 'X';             -- rx_n_in5
			rx_n_in6                                      : in  std_logic                      := 'X';             -- rx_n_in6
			rx_n_in7                                      : in  std_logic                      := 'X';             -- rx_n_in7
			rx_n_in8                                      : in  std_logic                      := 'X';             -- rx_n_in8
			rx_n_in9                                      : in  std_logic                      := 'X';             -- rx_n_in9
			rx_n_in10                                     : in  std_logic                      := 'X';             -- rx_n_in10
			rx_n_in11                                     : in  std_logic                      := 'X';             -- rx_n_in11
			rx_n_in12                                     : in  std_logic                      := 'X';             -- rx_n_in12
			rx_n_in13                                     : in  std_logic                      := 'X';             -- rx_n_in13
			rx_n_in14                                     : in  std_logic                      := 'X';             -- rx_n_in14
			rx_n_in15                                     : in  std_logic                      := 'X';             -- rx_n_in15
			rx_p_in0                                      : in  std_logic                      := 'X';             -- rx_p_in0
			rx_p_in1                                      : in  std_logic                      := 'X';             -- rx_p_in1
			rx_p_in2                                      : in  std_logic                      := 'X';             -- rx_p_in2
			rx_p_in3                                      : in  std_logic                      := 'X';             -- rx_p_in3
			rx_p_in4                                      : in  std_logic                      := 'X';             -- rx_p_in4
			rx_p_in5                                      : in  std_logic                      := 'X';             -- rx_p_in5
			rx_p_in6                                      : in  std_logic                      := 'X';             -- rx_p_in6
			rx_p_in7                                      : in  std_logic                      := 'X';             -- rx_p_in7
			rx_p_in8                                      : in  std_logic                      := 'X';             -- rx_p_in8
			rx_p_in9                                      : in  std_logic                      := 'X';             -- rx_p_in9
			rx_p_in10                                     : in  std_logic                      := 'X';             -- rx_p_in10
			rx_p_in11                                     : in  std_logic                      := 'X';             -- rx_p_in11
			rx_p_in12                                     : in  std_logic                      := 'X';             -- rx_p_in12
			rx_p_in13                                     : in  std_logic                      := 'X';             -- rx_p_in13
			rx_p_in14                                     : in  std_logic                      := 'X';             -- rx_p_in14
			rx_p_in15                                     : in  std_logic                      := 'X';             -- rx_p_in15
			tx_n_out0                                     : out std_logic;                                         -- tx_n_out0
			tx_n_out1                                     : out std_logic;                                         -- tx_n_out1
			tx_n_out2                                     : out std_logic;                                         -- tx_n_out2
			tx_n_out3                                     : out std_logic;                                         -- tx_n_out3
			tx_n_out4                                     : out std_logic;                                         -- tx_n_out4
			tx_n_out5                                     : out std_logic;                                         -- tx_n_out5
			tx_n_out6                                     : out std_logic;                                         -- tx_n_out6
			tx_n_out7                                     : out std_logic;                                         -- tx_n_out7
			tx_n_out8                                     : out std_logic;                                         -- tx_n_out8
			tx_n_out9                                     : out std_logic;                                         -- tx_n_out9
			tx_n_out10                                    : out std_logic;                                         -- tx_n_out10
			tx_n_out11                                    : out std_logic;                                         -- tx_n_out11
			tx_n_out12                                    : out std_logic;                                         -- tx_n_out12
			tx_n_out13                                    : out std_logic;                                         -- tx_n_out13
			tx_n_out14                                    : out std_logic;                                         -- tx_n_out14
			tx_n_out15                                    : out std_logic;                                         -- tx_n_out15
			tx_p_out0                                     : out std_logic;                                         -- tx_p_out0
			tx_p_out1                                     : out std_logic;                                         -- tx_p_out1
			tx_p_out2                                     : out std_logic;                                         -- tx_p_out2
			tx_p_out3                                     : out std_logic;                                         -- tx_p_out3
			tx_p_out4                                     : out std_logic;                                         -- tx_p_out4
			tx_p_out5                                     : out std_logic;                                         -- tx_p_out5
			tx_p_out6                                     : out std_logic;                                         -- tx_p_out6
			tx_p_out7                                     : out std_logic;                                         -- tx_p_out7
			tx_p_out8                                     : out std_logic;                                         -- tx_p_out8
			tx_p_out9                                     : out std_logic;                                         -- tx_p_out9
			tx_p_out10                                    : out std_logic;                                         -- tx_p_out10
			tx_p_out11                                    : out std_logic;                                         -- tx_p_out11
			tx_p_out12                                    : out std_logic;                                         -- tx_p_out12
			tx_p_out13                                    : out std_logic;                                         -- tx_p_out13
			tx_p_out14                                    : out std_logic;                                         -- tx_p_out14
			tx_p_out15                                    : out std_logic;                                         -- tx_p_out15
			fastp_pcie_pipe_p0_lane_rst_n                 : out std_logic;                                         -- p0_lane_rst_n
			fastp_pcie_pipe_p1_lane_rst_n                 : out std_logic;                                         -- p1_lane_rst_n
			fastp_pcie_pipe_p2_lane_rst_n                 : out std_logic;                                         -- p2_lane_rst_n
			fastp_pcie_pipe_p3_lane_rst_n                 : out std_logic;                                         -- p3_lane_rst_n
			fastp_pcie_l0_pipe_clk                        : out std_logic;                                         -- l0_pipe_clk
			fastp_pcie_l1_pipe_clk                        : out std_logic;                                         -- l1_pipe_clk
			fastp_pcie_l2_pipe_clk                        : out std_logic;                                         -- l2_pipe_clk
			fastp_pcie_l3_pipe_clk                        : out std_logic;                                         -- l3_pipe_clk
			fastp_pcie_l4_pipe_clk                        : out std_logic;                                         -- l4_pipe_clk
			fastp_pcie_l5_pipe_clk                        : out std_logic;                                         -- l5_pipe_clk
			fastp_pcie_l6_pipe_clk                        : out std_logic;                                         -- l6_pipe_clk
			fastp_pcie_l7_pipe_clk                        : out std_logic;                                         -- l7_pipe_clk
			fastp_pcie_l8_pipe_clk                        : out std_logic;                                         -- l8_pipe_clk
			fastp_pcie_l9_pipe_clk                        : out std_logic;                                         -- l9_pipe_clk
			fastp_pcie_l10_pipe_clk                       : out std_logic;                                         -- l10_pipe_clk
			fastp_pcie_l11_pipe_clk                       : out std_logic;                                         -- l11_pipe_clk
			fastp_pcie_l12_pipe_clk                       : out std_logic;                                         -- l12_pipe_clk
			fastp_pcie_l13_pipe_clk                       : out std_logic;                                         -- l13_pipe_clk
			fastp_pcie_l14_pipe_clk                       : out std_logic;                                         -- l14_pipe_clk
			fastp_pcie_l15_pipe_clk                       : out std_logic;                                         -- l15_pipe_clk
			fastp_pcie_mac_phy_ch0_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch0_messagebus_o
			fastp_pcie_mac_phy_ch0_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch0_pclk_rate_o
			fastp_pcie_mac_phy_ch0_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch0_powerdown_o
			fastp_pcie_mac_phy_ch0_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch0_rate_o
			fastp_pcie_mac_phy_ch0_rxstandby_o            : out std_logic;                                         -- ch0_rxstandby_o
			fastp_pcie_mac_phy_ch0_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch0_rxwidth_o
			fastp_pcie_mac_phy_ch0_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch0_txdata_o
			fastp_pcie_mac_phy_ch0_txdatavalid_o          : out std_logic;                                         -- ch0_txdatavalid_o
			fastp_pcie_mac_phy_ch0_txdetectrx_loopback_o  : out std_logic;                                         -- ch0_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch0_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch0_txelecidle_o
			fastp_pcie_mac_phy_ch0_width_o                : out std_logic_vector(1 downto 0);                      -- ch0_width_o
			fastp_pcie_mac_phy_ch0_rxelecidle_disable_o   : out std_logic;                                         -- ch0_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch0_txcmnmode_disable_o    : out std_logic;                                         -- ch0_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch0_rxtermination_o        : out std_logic;                                         -- ch0_rxtermination_o
			fastp_pcie_mac_phy_ch0_srisenable_o           : out std_logic;                                         -- ch0_srisenable_o
			fastp_pcie_mac_phy_ch0_pclkchangeack_o        : out std_logic;                                         -- ch0_pclkchangeack_o
			fastp_pcie_phy_mac_ch0_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch0_messagebus_i
			fastp_pcie_phy_mac_ch0_phystatus_i            : in  std_logic                      := 'X';             -- ch0_phystatus_i
			fastp_pcie_phy_mac_ch0_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch0_rxdata_i
			fastp_pcie_phy_mac_ch0_rxelecidle_i           : in  std_logic                      := 'X';             -- ch0_rxelecidle_i
			fastp_pcie_phy_mac_ch0_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch0_rxstandbystatus_i
			fastp_pcie_phy_mac_ch0_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch0_rxstatus_i
			fastp_pcie_phy_mac_ch0_rxvalid_i              : in  std_logic                      := 'X';             -- ch0_rxvalid_i
			fastp_pcie_phy_mac_ch0_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch0_pclkchangeok_i
			fastp_pcie_mac_phy_ch1_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch1_messagebus_o
			fastp_pcie_mac_phy_ch1_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch1_pclk_rate_o
			fastp_pcie_mac_phy_ch1_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch1_powerdown_o
			fastp_pcie_mac_phy_ch1_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch1_rate_o
			fastp_pcie_mac_phy_ch1_rxstandby_o            : out std_logic;                                         -- ch1_rxstandby_o
			fastp_pcie_mac_phy_ch1_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch1_rxwidth_o
			fastp_pcie_mac_phy_ch1_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch1_txdata_o
			fastp_pcie_mac_phy_ch1_txdatavalid_o          : out std_logic;                                         -- ch1_txdatavalid_o
			fastp_pcie_mac_phy_ch1_txdetectrx_loopback_o  : out std_logic;                                         -- ch1_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch1_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch1_txelecidle_o
			fastp_pcie_mac_phy_ch1_width_o                : out std_logic_vector(1 downto 0);                      -- ch1_width_o
			fastp_pcie_mac_phy_ch1_rxelecidle_disable_o   : out std_logic;                                         -- ch1_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch1_txcmnmode_disable_o    : out std_logic;                                         -- ch1_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch1_rxtermination_o        : out std_logic;                                         -- ch1_rxtermination_o
			fastp_pcie_mac_phy_ch1_srisenable_o           : out std_logic;                                         -- ch1_srisenable_o
			fastp_pcie_mac_phy_ch1_pclkchangeack_o        : out std_logic;                                         -- ch1_pclkchangeack_o
			fastp_pcie_phy_mac_ch1_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch1_messagebus_i
			fastp_pcie_phy_mac_ch1_phystatus_i            : in  std_logic                      := 'X';             -- ch1_phystatus_i
			fastp_pcie_phy_mac_ch1_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch1_rxdata_i
			fastp_pcie_phy_mac_ch1_rxelecidle_i           : in  std_logic                      := 'X';             -- ch1_rxelecidle_i
			fastp_pcie_phy_mac_ch1_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch1_rxstandbystatus_i
			fastp_pcie_phy_mac_ch1_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch1_rxstatus_i
			fastp_pcie_phy_mac_ch1_rxvalid_i              : in  std_logic                      := 'X';             -- ch1_rxvalid_i
			fastp_pcie_phy_mac_ch1_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch1_pclkchangeok_i
			fastp_pcie_mac_phy_ch2_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch2_messagebus_o
			fastp_pcie_mac_phy_ch2_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch2_pclk_rate_o
			fastp_pcie_mac_phy_ch2_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch2_powerdown_o
			fastp_pcie_mac_phy_ch2_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch2_rate_o
			fastp_pcie_mac_phy_ch2_rxstandby_o            : out std_logic;                                         -- ch2_rxstandby_o
			fastp_pcie_mac_phy_ch2_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch2_rxwidth_o
			fastp_pcie_mac_phy_ch2_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch2_txdata_o
			fastp_pcie_mac_phy_ch2_txdatavalid_o          : out std_logic;                                         -- ch2_txdatavalid_o
			fastp_pcie_mac_phy_ch2_txdetectrx_loopback_o  : out std_logic;                                         -- ch2_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch2_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch2_txelecidle_o
			fastp_pcie_mac_phy_ch2_width_o                : out std_logic_vector(1 downto 0);                      -- ch2_width_o
			fastp_pcie_mac_phy_ch2_rxelecidle_disable_o   : out std_logic;                                         -- ch2_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch2_txcmnmode_disable_o    : out std_logic;                                         -- ch2_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch2_rxtermination_o        : out std_logic;                                         -- ch2_rxtermination_o
			fastp_pcie_mac_phy_ch2_srisenable_o           : out std_logic;                                         -- ch2_srisenable_o
			fastp_pcie_mac_phy_ch2_pclkchangeack_o        : out std_logic;                                         -- ch2_pclkchangeack_o
			fastp_pcie_phy_mac_ch2_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch2_messagebus_i
			fastp_pcie_phy_mac_ch2_phystatus_i            : in  std_logic                      := 'X';             -- ch2_phystatus_i
			fastp_pcie_phy_mac_ch2_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch2_rxdata_i
			fastp_pcie_phy_mac_ch2_rxelecidle_i           : in  std_logic                      := 'X';             -- ch2_rxelecidle_i
			fastp_pcie_phy_mac_ch2_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch2_rxstandbystatus_i
			fastp_pcie_phy_mac_ch2_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch2_rxstatus_i
			fastp_pcie_phy_mac_ch2_rxvalid_i              : in  std_logic                      := 'X';             -- ch2_rxvalid_i
			fastp_pcie_phy_mac_ch2_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch2_pclkchangeok_i
			fastp_pcie_mac_phy_ch3_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch3_messagebus_o
			fastp_pcie_mac_phy_ch3_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch3_pclk_rate_o
			fastp_pcie_mac_phy_ch3_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch3_powerdown_o
			fastp_pcie_mac_phy_ch3_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch3_rate_o
			fastp_pcie_mac_phy_ch3_rxstandby_o            : out std_logic;                                         -- ch3_rxstandby_o
			fastp_pcie_mac_phy_ch3_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch3_rxwidth_o
			fastp_pcie_mac_phy_ch3_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch3_txdata_o
			fastp_pcie_mac_phy_ch3_txdatavalid_o          : out std_logic;                                         -- ch3_txdatavalid_o
			fastp_pcie_mac_phy_ch3_txdetectrx_loopback_o  : out std_logic;                                         -- ch3_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch3_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch3_txelecidle_o
			fastp_pcie_mac_phy_ch3_width_o                : out std_logic_vector(1 downto 0);                      -- ch3_width_o
			fastp_pcie_mac_phy_ch3_rxelecidle_disable_o   : out std_logic;                                         -- ch3_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch3_txcmnmode_disable_o    : out std_logic;                                         -- ch3_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch3_rxtermination_o        : out std_logic;                                         -- ch3_rxtermination_o
			fastp_pcie_mac_phy_ch3_srisenable_o           : out std_logic;                                         -- ch3_srisenable_o
			fastp_pcie_mac_phy_ch3_pclkchangeack_o        : out std_logic;                                         -- ch3_pclkchangeack_o
			fastp_pcie_phy_mac_ch3_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch3_messagebus_i
			fastp_pcie_phy_mac_ch3_phystatus_i            : in  std_logic                      := 'X';             -- ch3_phystatus_i
			fastp_pcie_phy_mac_ch3_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch3_rxdata_i
			fastp_pcie_phy_mac_ch3_rxelecidle_i           : in  std_logic                      := 'X';             -- ch3_rxelecidle_i
			fastp_pcie_phy_mac_ch3_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch3_rxstandbystatus_i
			fastp_pcie_phy_mac_ch3_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch3_rxstatus_i
			fastp_pcie_phy_mac_ch3_rxvalid_i              : in  std_logic                      := 'X';             -- ch3_rxvalid_i
			fastp_pcie_phy_mac_ch3_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch3_pclkchangeok_i
			fastp_pcie_mac_phy_ch4_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch4_messagebus_o
			fastp_pcie_mac_phy_ch4_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch4_pclk_rate_o
			fastp_pcie_mac_phy_ch4_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch4_powerdown_o
			fastp_pcie_mac_phy_ch4_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch4_rate_o
			fastp_pcie_mac_phy_ch4_rxstandby_o            : out std_logic;                                         -- ch4_rxstandby_o
			fastp_pcie_mac_phy_ch4_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch4_rxwidth_o
			fastp_pcie_mac_phy_ch4_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch4_txdata_o
			fastp_pcie_mac_phy_ch4_txdatavalid_o          : out std_logic;                                         -- ch4_txdatavalid_o
			fastp_pcie_mac_phy_ch4_txdetectrx_loopback_o  : out std_logic;                                         -- ch4_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch4_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch4_txelecidle_o
			fastp_pcie_mac_phy_ch4_width_o                : out std_logic_vector(1 downto 0);                      -- ch4_width_o
			fastp_pcie_mac_phy_ch4_rxelecidle_disable_o   : out std_logic;                                         -- ch4_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch4_txcmnmode_disable_o    : out std_logic;                                         -- ch4_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch4_rxtermination_o        : out std_logic;                                         -- ch4_rxtermination_o
			fastp_pcie_mac_phy_ch4_srisenable_o           : out std_logic;                                         -- ch4_srisenable_o
			fastp_pcie_mac_phy_ch4_pclkchangeack_o        : out std_logic;                                         -- ch4_pclkchangeack_o
			fastp_pcie_phy_mac_ch4_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch4_messagebus_i
			fastp_pcie_phy_mac_ch4_phystatus_i            : in  std_logic                      := 'X';             -- ch4_phystatus_i
			fastp_pcie_phy_mac_ch4_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch4_rxdata_i
			fastp_pcie_phy_mac_ch4_rxelecidle_i           : in  std_logic                      := 'X';             -- ch4_rxelecidle_i
			fastp_pcie_phy_mac_ch4_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch4_rxstandbystatus_i
			fastp_pcie_phy_mac_ch4_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch4_rxstatus_i
			fastp_pcie_phy_mac_ch4_rxvalid_i              : in  std_logic                      := 'X';             -- ch4_rxvalid_i
			fastp_pcie_phy_mac_ch4_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch4_pclkchangeok_i
			fastp_pcie_mac_phy_ch5_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch5_messagebus_o
			fastp_pcie_mac_phy_ch5_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch5_pclk_rate_o
			fastp_pcie_mac_phy_ch5_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch5_powerdown_o
			fastp_pcie_mac_phy_ch5_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch5_rate_o
			fastp_pcie_mac_phy_ch5_rxstandby_o            : out std_logic;                                         -- ch5_rxstandby_o
			fastp_pcie_mac_phy_ch5_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch5_rxwidth_o
			fastp_pcie_mac_phy_ch5_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch5_txdata_o
			fastp_pcie_mac_phy_ch5_txdatavalid_o          : out std_logic;                                         -- ch5_txdatavalid_o
			fastp_pcie_mac_phy_ch5_txdetectrx_loopback_o  : out std_logic;                                         -- ch5_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch5_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch5_txelecidle_o
			fastp_pcie_mac_phy_ch5_width_o                : out std_logic_vector(1 downto 0);                      -- ch5_width_o
			fastp_pcie_mac_phy_ch5_rxelecidle_disable_o   : out std_logic;                                         -- ch5_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch5_txcmnmode_disable_o    : out std_logic;                                         -- ch5_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch5_rxtermination_o        : out std_logic;                                         -- ch5_rxtermination_o
			fastp_pcie_mac_phy_ch5_srisenable_o           : out std_logic;                                         -- ch5_srisenable_o
			fastp_pcie_mac_phy_ch5_pclkchangeack_o        : out std_logic;                                         -- ch5_pclkchangeack_o
			fastp_pcie_phy_mac_ch5_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch5_messagebus_i
			fastp_pcie_phy_mac_ch5_phystatus_i            : in  std_logic                      := 'X';             -- ch5_phystatus_i
			fastp_pcie_phy_mac_ch5_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch5_rxdata_i
			fastp_pcie_phy_mac_ch5_rxelecidle_i           : in  std_logic                      := 'X';             -- ch5_rxelecidle_i
			fastp_pcie_phy_mac_ch5_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch5_rxstandbystatus_i
			fastp_pcie_phy_mac_ch5_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch5_rxstatus_i
			fastp_pcie_phy_mac_ch5_rxvalid_i              : in  std_logic                      := 'X';             -- ch5_rxvalid_i
			fastp_pcie_phy_mac_ch5_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch5_pclkchangeok_i
			fastp_pcie_mac_phy_ch6_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch6_messagebus_o
			fastp_pcie_mac_phy_ch6_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch6_pclk_rate_o
			fastp_pcie_mac_phy_ch6_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch6_powerdown_o
			fastp_pcie_mac_phy_ch6_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch6_rate_o
			fastp_pcie_mac_phy_ch6_rxstandby_o            : out std_logic;                                         -- ch6_rxstandby_o
			fastp_pcie_mac_phy_ch6_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch6_rxwidth_o
			fastp_pcie_mac_phy_ch6_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch6_txdata_o
			fastp_pcie_mac_phy_ch6_txdatavalid_o          : out std_logic;                                         -- ch6_txdatavalid_o
			fastp_pcie_mac_phy_ch6_txdetectrx_loopback_o  : out std_logic;                                         -- ch6_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch6_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch6_txelecidle_o
			fastp_pcie_mac_phy_ch6_width_o                : out std_logic_vector(1 downto 0);                      -- ch6_width_o
			fastp_pcie_mac_phy_ch6_rxelecidle_disable_o   : out std_logic;                                         -- ch6_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch6_txcmnmode_disable_o    : out std_logic;                                         -- ch6_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch6_rxtermination_o        : out std_logic;                                         -- ch6_rxtermination_o
			fastp_pcie_mac_phy_ch6_srisenable_o           : out std_logic;                                         -- ch6_srisenable_o
			fastp_pcie_mac_phy_ch6_pclkchangeack_o        : out std_logic;                                         -- ch6_pclkchangeack_o
			fastp_pcie_phy_mac_ch6_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch6_messagebus_i
			fastp_pcie_phy_mac_ch6_phystatus_i            : in  std_logic                      := 'X';             -- ch6_phystatus_i
			fastp_pcie_phy_mac_ch6_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch6_rxdata_i
			fastp_pcie_phy_mac_ch6_rxelecidle_i           : in  std_logic                      := 'X';             -- ch6_rxelecidle_i
			fastp_pcie_phy_mac_ch6_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch6_rxstandbystatus_i
			fastp_pcie_phy_mac_ch6_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch6_rxstatus_i
			fastp_pcie_phy_mac_ch6_rxvalid_i              : in  std_logic                      := 'X';             -- ch6_rxvalid_i
			fastp_pcie_phy_mac_ch6_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch6_pclkchangeok_i
			fastp_pcie_mac_phy_ch7_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch7_messagebus_o
			fastp_pcie_mac_phy_ch7_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch7_pclk_rate_o
			fastp_pcie_mac_phy_ch7_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch7_powerdown_o
			fastp_pcie_mac_phy_ch7_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch7_rate_o
			fastp_pcie_mac_phy_ch7_rxstandby_o            : out std_logic;                                         -- ch7_rxstandby_o
			fastp_pcie_mac_phy_ch7_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch7_rxwidth_o
			fastp_pcie_mac_phy_ch7_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch7_txdata_o
			fastp_pcie_mac_phy_ch7_txdatavalid_o          : out std_logic;                                         -- ch7_txdatavalid_o
			fastp_pcie_mac_phy_ch7_txdetectrx_loopback_o  : out std_logic;                                         -- ch7_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch7_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch7_txelecidle_o
			fastp_pcie_mac_phy_ch7_width_o                : out std_logic_vector(1 downto 0);                      -- ch7_width_o
			fastp_pcie_mac_phy_ch7_rxelecidle_disable_o   : out std_logic;                                         -- ch7_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch7_txcmnmode_disable_o    : out std_logic;                                         -- ch7_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch7_rxtermination_o        : out std_logic;                                         -- ch7_rxtermination_o
			fastp_pcie_mac_phy_ch7_srisenable_o           : out std_logic;                                         -- ch7_srisenable_o
			fastp_pcie_mac_phy_ch7_pclkchangeack_o        : out std_logic;                                         -- ch7_pclkchangeack_o
			fastp_pcie_phy_mac_ch7_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch7_messagebus_i
			fastp_pcie_phy_mac_ch7_phystatus_i            : in  std_logic                      := 'X';             -- ch7_phystatus_i
			fastp_pcie_phy_mac_ch7_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch7_rxdata_i
			fastp_pcie_phy_mac_ch7_rxelecidle_i           : in  std_logic                      := 'X';             -- ch7_rxelecidle_i
			fastp_pcie_phy_mac_ch7_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch7_rxstandbystatus_i
			fastp_pcie_phy_mac_ch7_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch7_rxstatus_i
			fastp_pcie_phy_mac_ch7_rxvalid_i              : in  std_logic                      := 'X';             -- ch7_rxvalid_i
			fastp_pcie_phy_mac_ch7_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch7_pclkchangeok_i
			fastp_pcie_mac_phy_ch8_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch8_messagebus_o
			fastp_pcie_mac_phy_ch8_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch8_pclk_rate_o
			fastp_pcie_mac_phy_ch8_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch8_powerdown_o
			fastp_pcie_mac_phy_ch8_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch8_rate_o
			fastp_pcie_mac_phy_ch8_rxstandby_o            : out std_logic;                                         -- ch8_rxstandby_o
			fastp_pcie_mac_phy_ch8_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch8_rxwidth_o
			fastp_pcie_mac_phy_ch8_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch8_txdata_o
			fastp_pcie_mac_phy_ch8_txdatavalid_o          : out std_logic;                                         -- ch8_txdatavalid_o
			fastp_pcie_mac_phy_ch8_txdetectrx_loopback_o  : out std_logic;                                         -- ch8_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch8_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch8_txelecidle_o
			fastp_pcie_mac_phy_ch8_width_o                : out std_logic_vector(1 downto 0);                      -- ch8_width_o
			fastp_pcie_mac_phy_ch8_rxelecidle_disable_o   : out std_logic;                                         -- ch8_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch8_txcmnmode_disable_o    : out std_logic;                                         -- ch8_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch8_rxtermination_o        : out std_logic;                                         -- ch8_rxtermination_o
			fastp_pcie_mac_phy_ch8_srisenable_o           : out std_logic;                                         -- ch8_srisenable_o
			fastp_pcie_mac_phy_ch8_pclkchangeack_o        : out std_logic;                                         -- ch8_pclkchangeack_o
			fastp_pcie_phy_mac_ch8_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch8_messagebus_i
			fastp_pcie_phy_mac_ch8_phystatus_i            : in  std_logic                      := 'X';             -- ch8_phystatus_i
			fastp_pcie_phy_mac_ch8_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch8_rxdata_i
			fastp_pcie_phy_mac_ch8_rxelecidle_i           : in  std_logic                      := 'X';             -- ch8_rxelecidle_i
			fastp_pcie_phy_mac_ch8_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch8_rxstandbystatus_i
			fastp_pcie_phy_mac_ch8_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch8_rxstatus_i
			fastp_pcie_phy_mac_ch8_rxvalid_i              : in  std_logic                      := 'X';             -- ch8_rxvalid_i
			fastp_pcie_phy_mac_ch8_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch8_pclkchangeok_i
			fastp_pcie_mac_phy_ch9_messagebus_o           : out std_logic_vector(7 downto 0);                      -- ch9_messagebus_o
			fastp_pcie_mac_phy_ch9_pclk_rate_o            : out std_logic_vector(2 downto 0);                      -- ch9_pclk_rate_o
			fastp_pcie_mac_phy_ch9_powerdown_o            : out std_logic_vector(3 downto 0);                      -- ch9_powerdown_o
			fastp_pcie_mac_phy_ch9_rate_o                 : out std_logic_vector(2 downto 0);                      -- ch9_rate_o
			fastp_pcie_mac_phy_ch9_rxstandby_o            : out std_logic;                                         -- ch9_rxstandby_o
			fastp_pcie_mac_phy_ch9_rxwidth_o              : out std_logic_vector(1 downto 0);                      -- ch9_rxwidth_o
			fastp_pcie_mac_phy_ch9_txdata_o               : out std_logic_vector(39 downto 0);                     -- ch9_txdata_o
			fastp_pcie_mac_phy_ch9_txdatavalid_o          : out std_logic;                                         -- ch9_txdatavalid_o
			fastp_pcie_mac_phy_ch9_txdetectrx_loopback_o  : out std_logic;                                         -- ch9_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch9_txelecidle_o           : out std_logic_vector(3 downto 0);                      -- ch9_txelecidle_o
			fastp_pcie_mac_phy_ch9_width_o                : out std_logic_vector(1 downto 0);                      -- ch9_width_o
			fastp_pcie_mac_phy_ch9_rxelecidle_disable_o   : out std_logic;                                         -- ch9_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch9_txcmnmode_disable_o    : out std_logic;                                         -- ch9_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch9_rxtermination_o        : out std_logic;                                         -- ch9_rxtermination_o
			fastp_pcie_mac_phy_ch9_srisenable_o           : out std_logic;                                         -- ch9_srisenable_o
			fastp_pcie_mac_phy_ch9_pclkchangeack_o        : out std_logic;                                         -- ch9_pclkchangeack_o
			fastp_pcie_phy_mac_ch9_messagebus_i           : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch9_messagebus_i
			fastp_pcie_phy_mac_ch9_phystatus_i            : in  std_logic                      := 'X';             -- ch9_phystatus_i
			fastp_pcie_phy_mac_ch9_rxdata_i               : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch9_rxdata_i
			fastp_pcie_phy_mac_ch9_rxelecidle_i           : in  std_logic                      := 'X';             -- ch9_rxelecidle_i
			fastp_pcie_phy_mac_ch9_rxstandbystatus_i      : in  std_logic                      := 'X';             -- ch9_rxstandbystatus_i
			fastp_pcie_phy_mac_ch9_rxstatus_i             : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch9_rxstatus_i
			fastp_pcie_phy_mac_ch9_rxvalid_i              : in  std_logic                      := 'X';             -- ch9_rxvalid_i
			fastp_pcie_phy_mac_ch9_pclkchangeok_i         : in  std_logic                      := 'X';             -- ch9_pclkchangeok_i
			fastp_pcie_mac_phy_ch10_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch10_messagebus_o
			fastp_pcie_mac_phy_ch10_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch10_pclk_rate_o
			fastp_pcie_mac_phy_ch10_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch10_powerdown_o
			fastp_pcie_mac_phy_ch10_rate_o                : out std_logic_vector(2 downto 0);                      -- ch10_rate_o
			fastp_pcie_mac_phy_ch10_rxstandby_o           : out std_logic;                                         -- ch10_rxstandby_o
			fastp_pcie_mac_phy_ch10_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch10_rxwidth_o
			fastp_pcie_mac_phy_ch10_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch10_txdata_o
			fastp_pcie_mac_phy_ch10_txdatavalid_o         : out std_logic;                                         -- ch10_txdatavalid_o
			fastp_pcie_mac_phy_ch10_txdetectrx_loopback_o : out std_logic;                                         -- ch10_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch10_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch10_txelecidle_o
			fastp_pcie_mac_phy_ch10_width_o               : out std_logic_vector(1 downto 0);                      -- ch10_width_o
			fastp_pcie_mac_phy_ch10_rxelecidle_disable_o  : out std_logic;                                         -- ch10_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch10_txcmnmode_disable_o   : out std_logic;                                         -- ch10_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch10_rxtermination_o       : out std_logic;                                         -- ch10_rxtermination_o
			fastp_pcie_mac_phy_ch10_srisenable_o          : out std_logic;                                         -- ch10_srisenable_o
			fastp_pcie_mac_phy_ch10_pclkchangeack_o       : out std_logic;                                         -- ch10_pclkchangeack_o
			fastp_pcie_phy_mac_ch10_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch10_messagebus_i
			fastp_pcie_phy_mac_ch10_phystatus_i           : in  std_logic                      := 'X';             -- ch10_phystatus_i
			fastp_pcie_phy_mac_ch10_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch10_rxdata_i
			fastp_pcie_phy_mac_ch10_rxelecidle_i          : in  std_logic                      := 'X';             -- ch10_rxelecidle_i
			fastp_pcie_phy_mac_ch10_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch10_rxstandbystatus_i
			fastp_pcie_phy_mac_ch10_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch10_rxstatus_i
			fastp_pcie_phy_mac_ch10_rxvalid_i             : in  std_logic                      := 'X';             -- ch10_rxvalid_i
			fastp_pcie_phy_mac_ch10_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch10_pclkchangeok_i
			fastp_pcie_mac_phy_ch11_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch11_messagebus_o
			fastp_pcie_mac_phy_ch11_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch11_pclk_rate_o
			fastp_pcie_mac_phy_ch11_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch11_powerdown_o
			fastp_pcie_mac_phy_ch11_rate_o                : out std_logic_vector(2 downto 0);                      -- ch11_rate_o
			fastp_pcie_mac_phy_ch11_rxstandby_o           : out std_logic;                                         -- ch11_rxstandby_o
			fastp_pcie_mac_phy_ch11_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch11_rxwidth_o
			fastp_pcie_mac_phy_ch11_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch11_txdata_o
			fastp_pcie_mac_phy_ch11_txdatavalid_o         : out std_logic;                                         -- ch11_txdatavalid_o
			fastp_pcie_mac_phy_ch11_txdetectrx_loopback_o : out std_logic;                                         -- ch11_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch11_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch11_txelecidle_o
			fastp_pcie_mac_phy_ch11_width_o               : out std_logic_vector(1 downto 0);                      -- ch11_width_o
			fastp_pcie_mac_phy_ch11_rxelecidle_disable_o  : out std_logic;                                         -- ch11_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch11_txcmnmode_disable_o   : out std_logic;                                         -- ch11_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch11_rxtermination_o       : out std_logic;                                         -- ch11_rxtermination_o
			fastp_pcie_mac_phy_ch11_srisenable_o          : out std_logic;                                         -- ch11_srisenable_o
			fastp_pcie_mac_phy_ch11_pclkchangeack_o       : out std_logic;                                         -- ch11_pclkchangeack_o
			fastp_pcie_phy_mac_ch11_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch11_messagebus_i
			fastp_pcie_phy_mac_ch11_phystatus_i           : in  std_logic                      := 'X';             -- ch11_phystatus_i
			fastp_pcie_phy_mac_ch11_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch11_rxdata_i
			fastp_pcie_phy_mac_ch11_rxelecidle_i          : in  std_logic                      := 'X';             -- ch11_rxelecidle_i
			fastp_pcie_phy_mac_ch11_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch11_rxstandbystatus_i
			fastp_pcie_phy_mac_ch11_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch11_rxstatus_i
			fastp_pcie_phy_mac_ch11_rxvalid_i             : in  std_logic                      := 'X';             -- ch11_rxvalid_i
			fastp_pcie_phy_mac_ch11_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch11_pclkchangeok_i
			fastp_pcie_mac_phy_ch12_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch12_messagebus_o
			fastp_pcie_mac_phy_ch12_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch12_pclk_rate_o
			fastp_pcie_mac_phy_ch12_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch12_powerdown_o
			fastp_pcie_mac_phy_ch12_rate_o                : out std_logic_vector(2 downto 0);                      -- ch12_rate_o
			fastp_pcie_mac_phy_ch12_rxstandby_o           : out std_logic;                                         -- ch12_rxstandby_o
			fastp_pcie_mac_phy_ch12_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch12_rxwidth_o
			fastp_pcie_mac_phy_ch12_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch12_txdata_o
			fastp_pcie_mac_phy_ch12_txdatavalid_o         : out std_logic;                                         -- ch12_txdatavalid_o
			fastp_pcie_mac_phy_ch12_txdetectrx_loopback_o : out std_logic;                                         -- ch12_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch12_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch12_txelecidle_o
			fastp_pcie_mac_phy_ch12_width_o               : out std_logic_vector(1 downto 0);                      -- ch12_width_o
			fastp_pcie_mac_phy_ch12_rxelecidle_disable_o  : out std_logic;                                         -- ch12_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch12_txcmnmode_disable_o   : out std_logic;                                         -- ch12_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch12_rxtermination_o       : out std_logic;                                         -- ch12_rxtermination_o
			fastp_pcie_mac_phy_ch12_srisenable_o          : out std_logic;                                         -- ch12_srisenable_o
			fastp_pcie_mac_phy_ch12_pclkchangeack_o       : out std_logic;                                         -- ch12_pclkchangeack_o
			fastp_pcie_phy_mac_ch12_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch12_messagebus_i
			fastp_pcie_phy_mac_ch12_phystatus_i           : in  std_logic                      := 'X';             -- ch12_phystatus_i
			fastp_pcie_phy_mac_ch12_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch12_rxdata_i
			fastp_pcie_phy_mac_ch12_rxelecidle_i          : in  std_logic                      := 'X';             -- ch12_rxelecidle_i
			fastp_pcie_phy_mac_ch12_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch12_rxstandbystatus_i
			fastp_pcie_phy_mac_ch12_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch12_rxstatus_i
			fastp_pcie_phy_mac_ch12_rxvalid_i             : in  std_logic                      := 'X';             -- ch12_rxvalid_i
			fastp_pcie_phy_mac_ch12_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch12_pclkchangeok_i
			fastp_pcie_mac_phy_ch13_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch13_messagebus_o
			fastp_pcie_mac_phy_ch13_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch13_pclk_rate_o
			fastp_pcie_mac_phy_ch13_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch13_powerdown_o
			fastp_pcie_mac_phy_ch13_rate_o                : out std_logic_vector(2 downto 0);                      -- ch13_rate_o
			fastp_pcie_mac_phy_ch13_rxstandby_o           : out std_logic;                                         -- ch13_rxstandby_o
			fastp_pcie_mac_phy_ch13_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch13_rxwidth_o
			fastp_pcie_mac_phy_ch13_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch13_txdata_o
			fastp_pcie_mac_phy_ch13_txdatavalid_o         : out std_logic;                                         -- ch13_txdatavalid_o
			fastp_pcie_mac_phy_ch13_txdetectrx_loopback_o : out std_logic;                                         -- ch13_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch13_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch13_txelecidle_o
			fastp_pcie_mac_phy_ch13_width_o               : out std_logic_vector(1 downto 0);                      -- ch13_width_o
			fastp_pcie_mac_phy_ch13_rxelecidle_disable_o  : out std_logic;                                         -- ch13_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch13_txcmnmode_disable_o   : out std_logic;                                         -- ch13_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch13_rxtermination_o       : out std_logic;                                         -- ch13_rxtermination_o
			fastp_pcie_mac_phy_ch13_srisenable_o          : out std_logic;                                         -- ch13_srisenable_o
			fastp_pcie_mac_phy_ch13_pclkchangeack_o       : out std_logic;                                         -- ch13_pclkchangeack_o
			fastp_pcie_phy_mac_ch13_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch13_messagebus_i
			fastp_pcie_phy_mac_ch13_phystatus_i           : in  std_logic                      := 'X';             -- ch13_phystatus_i
			fastp_pcie_phy_mac_ch13_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch13_rxdata_i
			fastp_pcie_phy_mac_ch13_rxelecidle_i          : in  std_logic                      := 'X';             -- ch13_rxelecidle_i
			fastp_pcie_phy_mac_ch13_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch13_rxstandbystatus_i
			fastp_pcie_phy_mac_ch13_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch13_rxstatus_i
			fastp_pcie_phy_mac_ch13_rxvalid_i             : in  std_logic                      := 'X';             -- ch13_rxvalid_i
			fastp_pcie_phy_mac_ch13_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch13_pclkchangeok_i
			fastp_pcie_mac_phy_ch14_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch14_messagebus_o
			fastp_pcie_mac_phy_ch14_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch14_pclk_rate_o
			fastp_pcie_mac_phy_ch14_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch14_powerdown_o
			fastp_pcie_mac_phy_ch14_rate_o                : out std_logic_vector(2 downto 0);                      -- ch14_rate_o
			fastp_pcie_mac_phy_ch14_rxstandby_o           : out std_logic;                                         -- ch14_rxstandby_o
			fastp_pcie_mac_phy_ch14_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch14_rxwidth_o
			fastp_pcie_mac_phy_ch14_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch14_txdata_o
			fastp_pcie_mac_phy_ch14_txdatavalid_o         : out std_logic;                                         -- ch14_txdatavalid_o
			fastp_pcie_mac_phy_ch14_txdetectrx_loopback_o : out std_logic;                                         -- ch14_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch14_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch14_txelecidle_o
			fastp_pcie_mac_phy_ch14_width_o               : out std_logic_vector(1 downto 0);                      -- ch14_width_o
			fastp_pcie_mac_phy_ch14_rxelecidle_disable_o  : out std_logic;                                         -- ch14_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch14_txcmnmode_disable_o   : out std_logic;                                         -- ch14_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch14_rxtermination_o       : out std_logic;                                         -- ch14_rxtermination_o
			fastp_pcie_mac_phy_ch14_srisenable_o          : out std_logic;                                         -- ch14_srisenable_o
			fastp_pcie_mac_phy_ch14_pclkchangeack_o       : out std_logic;                                         -- ch14_pclkchangeack_o
			fastp_pcie_phy_mac_ch14_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch14_messagebus_i
			fastp_pcie_phy_mac_ch14_phystatus_i           : in  std_logic                      := 'X';             -- ch14_phystatus_i
			fastp_pcie_phy_mac_ch14_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch14_rxdata_i
			fastp_pcie_phy_mac_ch14_rxelecidle_i          : in  std_logic                      := 'X';             -- ch14_rxelecidle_i
			fastp_pcie_phy_mac_ch14_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch14_rxstandbystatus_i
			fastp_pcie_phy_mac_ch14_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch14_rxstatus_i
			fastp_pcie_phy_mac_ch14_rxvalid_i             : in  std_logic                      := 'X';             -- ch14_rxvalid_i
			fastp_pcie_phy_mac_ch14_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch14_pclkchangeok_i
			fastp_pcie_mac_phy_ch15_messagebus_o          : out std_logic_vector(7 downto 0);                      -- ch15_messagebus_o
			fastp_pcie_mac_phy_ch15_pclk_rate_o           : out std_logic_vector(2 downto 0);                      -- ch15_pclk_rate_o
			fastp_pcie_mac_phy_ch15_powerdown_o           : out std_logic_vector(3 downto 0);                      -- ch15_powerdown_o
			fastp_pcie_mac_phy_ch15_rate_o                : out std_logic_vector(2 downto 0);                      -- ch15_rate_o
			fastp_pcie_mac_phy_ch15_rxstandby_o           : out std_logic;                                         -- ch15_rxstandby_o
			fastp_pcie_mac_phy_ch15_rxwidth_o             : out std_logic_vector(1 downto 0);                      -- ch15_rxwidth_o
			fastp_pcie_mac_phy_ch15_txdata_o              : out std_logic_vector(39 downto 0);                     -- ch15_txdata_o
			fastp_pcie_mac_phy_ch15_txdatavalid_o         : out std_logic;                                         -- ch15_txdatavalid_o
			fastp_pcie_mac_phy_ch15_txdetectrx_loopback_o : out std_logic;                                         -- ch15_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch15_txelecidle_o          : out std_logic_vector(3 downto 0);                      -- ch15_txelecidle_o
			fastp_pcie_mac_phy_ch15_width_o               : out std_logic_vector(1 downto 0);                      -- ch15_width_o
			fastp_pcie_mac_phy_ch15_rxelecidle_disable_o  : out std_logic;                                         -- ch15_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch15_txcmnmode_disable_o   : out std_logic;                                         -- ch15_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch15_rxtermination_o       : out std_logic;                                         -- ch15_rxtermination_o
			fastp_pcie_mac_phy_ch15_srisenable_o          : out std_logic;                                         -- ch15_srisenable_o
			fastp_pcie_mac_phy_ch15_pclkchangeack_o       : out std_logic;                                         -- ch15_pclkchangeack_o
			fastp_pcie_phy_mac_ch15_pclkchangeok_i        : in  std_logic                      := 'X';             -- ch15_pclkchangeok_i
			fastp_pcie_phy_mac_ch15_messagebus_i          : in  std_logic_vector(7 downto 0)   := (others => 'X'); -- ch15_messagebus_i
			fastp_pcie_phy_mac_ch15_phystatus_i           : in  std_logic                      := 'X';             -- ch15_phystatus_i
			fastp_pcie_phy_mac_ch15_rxdata_i              : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- ch15_rxdata_i
			fastp_pcie_phy_mac_ch15_rxelecidle_i          : in  std_logic                      := 'X';             -- ch15_rxelecidle_i
			fastp_pcie_phy_mac_ch15_rxstandbystatus_i     : in  std_logic                      := 'X';             -- ch15_rxstandbystatus_i
			fastp_pcie_phy_mac_ch15_rxstatus_i            : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- ch15_rxstatus_i
			fastp_pcie_phy_mac_ch15_rxvalid_i             : in  std_logic                      := 'X';             -- ch15_rxvalid_i
			fastp_pcie_phy_mac_rx0_clk_i                  : in  std_logic                      := 'X';             -- rx0_clk_i
			fastp_pcie_phy_mac_rx1_clk_i                  : in  std_logic                      := 'X';             -- rx1_clk_i
			fastp_pcie_phy_mac_rx2_clk_i                  : in  std_logic                      := 'X';             -- rx2_clk_i
			fastp_pcie_phy_mac_rx3_clk_i                  : in  std_logic                      := 'X';             -- rx3_clk_i
			fastp_pcie_phy_mac_rx4_clk_i                  : in  std_logic                      := 'X';             -- rx4_clk_i
			fastp_pcie_phy_mac_rx5_clk_i                  : in  std_logic                      := 'X';             -- rx5_clk_i
			fastp_pcie_phy_mac_rx6_clk_i                  : in  std_logic                      := 'X';             -- rx6_clk_i
			fastp_pcie_phy_mac_rx7_clk_i                  : in  std_logic                      := 'X';             -- rx7_clk_i
			fastp_pcie_phy_mac_rx8_clk_i                  : in  std_logic                      := 'X';             -- rx8_clk_i
			fastp_pcie_phy_mac_rx9_clk_i                  : in  std_logic                      := 'X';             -- rx9_clk_i
			fastp_pcie_phy_mac_rx10_clk_i                 : in  std_logic                      := 'X';             -- rx10_clk_i
			fastp_pcie_phy_mac_rx11_clk_i                 : in  std_logic                      := 'X';             -- rx11_clk_i
			fastp_pcie_phy_mac_rx12_clk_i                 : in  std_logic                      := 'X';             -- rx12_clk_i
			fastp_pcie_phy_mac_rx13_clk_i                 : in  std_logic                      := 'X';             -- rx13_clk_i
			fastp_pcie_phy_mac_rx14_clk_i                 : in  std_logic                      := 'X';             -- rx14_clk_i
			fastp_pcie_phy_mac_rx15_clk_i                 : in  std_logic                      := 'X';             -- rx15_clk_i
			pin_perst_n                                   : in  std_logic                      := 'X';             -- reset_n
			p1_app_slow_reset_status_n                    : out std_logic;                                         -- reset_n
			p1_link_up_o                                  : out std_logic;                                         -- link_up
			p1_dl_up_o                                    : out std_logic;                                         -- dl_up
			p1_surprise_down_err_o                        : out std_logic;                                         -- surprise_down_err
			p1_dl_timer_update_o                          : out std_logic;                                         -- dl_timer_update
			p1_ltssm_state_delay_o                        : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p1_ltssm_st_hipfifo_ovrflw_o                  : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p1_app_xfer_pending_i                         : in  std_logic                      := 'X';             -- app_xfer_pending
			p2_app_slow_reset_status_n                    : out std_logic;                                         -- reset_n
			p2_link_up_o                                  : out std_logic;                                         -- link_up
			p2_dl_up_o                                    : out std_logic;                                         -- dl_up
			p2_surprise_down_err_o                        : out std_logic;                                         -- surprise_down_err
			p2_dl_timer_update_o                          : out std_logic;                                         -- dl_timer_update
			p2_ltssm_state_delay_o                        : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p2_ltssm_st_hipfifo_ovrflw_o                  : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p2_app_xfer_pending_i                         : in  std_logic                      := 'X';             -- app_xfer_pending
			p3_app_slow_reset_status_n                    : out std_logic;                                         -- reset_n
			p3_link_up_o                                  : out std_logic;                                         -- link_up
			p3_dl_up_o                                    : out std_logic;                                         -- dl_up
			p3_surprise_down_err_o                        : out std_logic;                                         -- surprise_down_err
			p3_dl_timer_update_o                          : out std_logic;                                         -- dl_timer_update
			p3_ltssm_state_delay_o                        : out std_logic_vector(5 downto 0);                      -- ltssm_state_delay
			p3_ltssm_st_hipfifo_ovrflw_o                  : out std_logic;                                         -- ltssm_st_hipfifo_ovrflw
			p3_app_xfer_pending_i                         : in  std_logic                      := 'X';             -- app_xfer_pending
			p1_bas_vfactive_i                             : in  std_logic                      := 'X';             -- vfenable
			p1_bas_pfnum_i                                : in  std_logic_vector(2 downto 0)   := (others => 'X'); -- pfnum
			p1_bas_vfnum_i                                : in  std_logic_vector(10 downto 0)  := (others => 'X'); -- vfnum
			p1_bas_waitrequest_o                          : out std_logic;                                         -- waitrequest
			p1_bas_address_i                              : in  std_logic_vector(63 downto 0)  := (others => 'X'); -- address
			p1_bas_byteenable_i                           : in  std_logic_vector(31 downto 0)  := (others => 'X'); -- byteenable
			p1_bas_read_i                                 : in  std_logic                      := 'X';             -- read
			p1_bas_readdata_o                             : out std_logic_vector(255 downto 0);                    -- readdata
			p1_bas_readdatavalid_o                        : out std_logic;                                         -- readdatavalid
			p1_bas_write_i                                : in  std_logic                      := 'X';             -- write
			p1_bas_writedata_i                            : in  std_logic_vector(255 downto 0) := (others => 'X'); -- writedata
			p1_bas_burstcount_i                           : in  std_logic_vector(4 downto 0)   := (others => 'X'); -- burstcount
			p1_bas_response_o                             : out std_logic_vector(1 downto 0);                      -- response
			p1_bam_waitrequest_i                          : in  std_logic                      := 'X';             -- waitrequest
			p1_bam_address_o                              : out std_logic_vector(39 downto 0);                     -- address
			p1_bam_byteenable_o                           : out std_logic_vector(31 downto 0);                     -- byteenable
			p1_bam_read_o                                 : out std_logic;                                         -- read
			p1_bam_readdata_i                             : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			p1_bam_readdatavalid_i                        : in  std_logic                      := 'X';             -- readdatavalid
			p1_bam_write_o                                : out std_logic;                                         -- write
			p1_bam_writedata_o                            : out std_logic_vector(255 downto 0);                    -- writedata
			p1_bam_burstcount_o                           : out std_logic_vector(4 downto 0);                      -- burstcount
			p2_bam_waitrequest_i                          : in  std_logic                      := 'X';             -- waitrequest
			p2_bam_address_o                              : out std_logic_vector(21 downto 0);                     -- address
			p2_bam_byteenable_o                           : out std_logic_vector(31 downto 0);                     -- byteenable
			p2_bam_read_o                                 : out std_logic;                                         -- read
			p2_bam_readdata_i                             : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			p2_bam_readdatavalid_i                        : in  std_logic                      := 'X';             -- readdatavalid
			p2_bam_write_o                                : out std_logic;                                         -- write
			p2_bam_writedata_o                            : out std_logic_vector(255 downto 0);                    -- writedata
			p2_bam_burstcount_o                           : out std_logic_vector(4 downto 0);                      -- burstcount
			p3_bam_waitrequest_i                          : in  std_logic                      := 'X';             -- waitrequest
			p3_bam_address_o                              : out std_logic_vector(21 downto 0);                     -- address
			p3_bam_byteenable_o                           : out std_logic_vector(31 downto 0);                     -- byteenable
			p3_bam_read_o                                 : out std_logic;                                         -- read
			p3_bam_readdata_i                             : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			p3_bam_readdatavalid_i                        : in  std_logic                      := 'X';             -- readdatavalid
			p3_bam_write_o                                : out std_logic;                                         -- write
			p3_bam_writedata_o                            : out std_logic_vector(255 downto 0);                    -- writedata
			p3_bam_burstcount_o                           : out std_logic_vector(4 downto 0)                       -- burstcount
		);
	end component pcie8x8x_intel_pcie_rtile_mcdma_0;

	u0 : component pcie8x8x_intel_pcie_rtile_mcdma_0
		port map (
			app_clk                                       => CONNECTED_TO_app_clk,                                       --                  app_clk.clk
			app_rst_n                                     => CONNECTED_TO_app_rst_n,                                     --        app_nreset_status.reset_n
			bam_waitrequest_i                             => CONNECTED_TO_bam_waitrequest_i,                             --            p0_bam_master.waitrequest
			bam_address_o                                 => CONNECTED_TO_bam_address_o,                                 --                         .address
			bam_byteenable_o                              => CONNECTED_TO_bam_byteenable_o,                              --                         .byteenable
			bam_read_o                                    => CONNECTED_TO_bam_read_o,                                    --                         .read
			bam_readdata_i                                => CONNECTED_TO_bam_readdata_i,                                --                         .readdata
			bam_readdatavalid_i                           => CONNECTED_TO_bam_readdatavalid_i,                           --                         .readdatavalid
			bam_write_o                                   => CONNECTED_TO_bam_write_o,                                   --                         .write
			bam_writedata_o                               => CONNECTED_TO_bam_writedata_o,                               --                         .writedata
			bam_burstcount_o                              => CONNECTED_TO_bam_burstcount_o,                              --                         .burstcount
			p0_app_slow_reset_status_n                    => CONNECTED_TO_p0_app_slow_reset_status_n,                    --   p0_slow_reset_status_n.reset_n
			p0_link_up_o                                  => CONNECTED_TO_p0_link_up_o,                                  --            p0_hip_status.link_up
			p0_dl_up_o                                    => CONNECTED_TO_p0_dl_up_o,                                    --                         .dl_up
			p0_surprise_down_err_o                        => CONNECTED_TO_p0_surprise_down_err_o,                        --                         .surprise_down_err
			p0_dl_timer_update_o                          => CONNECTED_TO_p0_dl_timer_update_o,                          --                         .dl_timer_update
			p0_ltssm_state_delay_o                        => CONNECTED_TO_p0_ltssm_state_delay_o,                        --                         .ltssm_state_delay
			p0_ltssm_st_hipfifo_ovrflw_o                  => CONNECTED_TO_p0_ltssm_st_hipfifo_ovrflw_o,                  --                         .ltssm_st_hipfifo_ovrflw
			p0_app_xfer_pending_i                         => CONNECTED_TO_p0_app_xfer_pending_i,                         --            p0_power_mgnt.app_xfer_pending
			refclk0                                       => CONNECTED_TO_refclk0,                                       --                  refclk0.clk
			refclk1                                       => CONNECTED_TO_refclk1,                                       --                  refclk1.clk
			ninit_done                                    => CONNECTED_TO_ninit_done,                                    --               ninit_done.reset
			reconfig_clk                                  => CONNECTED_TO_reconfig_clk,                                  --        xcvr_reconfig_clk.clk
			reconfig_address                              => CONNECTED_TO_reconfig_address,                              --            xcvr_reconfig.address
			reconfig_read                                 => CONNECTED_TO_reconfig_read,                                 --                         .read
			reconfig_readdata                             => CONNECTED_TO_reconfig_readdata,                             --                         .readdata
			reconfig_readdatavalid                        => CONNECTED_TO_reconfig_readdatavalid,                        --                         .readdatavalid
			reconfig_write                                => CONNECTED_TO_reconfig_write,                                --                         .write
			reconfig_writedata                            => CONNECTED_TO_reconfig_writedata,                            --                         .writedata
			reconfig_waitrequest                          => CONNECTED_TO_reconfig_waitrequest,                          --                         .waitrequest
			reconfig_reserved_out                         => CONNECTED_TO_reconfig_reserved_out,                         --       xcvr_reconfig_wire.reserved_out
			app_slow_clk                                  => CONNECTED_TO_app_slow_clk,                                  --             app_slow_clk.clk
			dtk_reconfig_clk                              => CONNECTED_TO_dtk_reconfig_clk,                              --         dtk_reconfig_clk.clk
			dummy_user_avmm_rst                           => CONNECTED_TO_dummy_user_avmm_rst,                           --      dummy_user_avmm_rst.reset
			rx_n_in0                                      => CONNECTED_TO_rx_n_in0,                                      --               hip_serial.rx_n_in0
			rx_n_in1                                      => CONNECTED_TO_rx_n_in1,                                      --                         .rx_n_in1
			rx_n_in2                                      => CONNECTED_TO_rx_n_in2,                                      --                         .rx_n_in2
			rx_n_in3                                      => CONNECTED_TO_rx_n_in3,                                      --                         .rx_n_in3
			rx_n_in4                                      => CONNECTED_TO_rx_n_in4,                                      --                         .rx_n_in4
			rx_n_in5                                      => CONNECTED_TO_rx_n_in5,                                      --                         .rx_n_in5
			rx_n_in6                                      => CONNECTED_TO_rx_n_in6,                                      --                         .rx_n_in6
			rx_n_in7                                      => CONNECTED_TO_rx_n_in7,                                      --                         .rx_n_in7
			rx_n_in8                                      => CONNECTED_TO_rx_n_in8,                                      --                         .rx_n_in8
			rx_n_in9                                      => CONNECTED_TO_rx_n_in9,                                      --                         .rx_n_in9
			rx_n_in10                                     => CONNECTED_TO_rx_n_in10,                                     --                         .rx_n_in10
			rx_n_in11                                     => CONNECTED_TO_rx_n_in11,                                     --                         .rx_n_in11
			rx_n_in12                                     => CONNECTED_TO_rx_n_in12,                                     --                         .rx_n_in12
			rx_n_in13                                     => CONNECTED_TO_rx_n_in13,                                     --                         .rx_n_in13
			rx_n_in14                                     => CONNECTED_TO_rx_n_in14,                                     --                         .rx_n_in14
			rx_n_in15                                     => CONNECTED_TO_rx_n_in15,                                     --                         .rx_n_in15
			rx_p_in0                                      => CONNECTED_TO_rx_p_in0,                                      --                         .rx_p_in0
			rx_p_in1                                      => CONNECTED_TO_rx_p_in1,                                      --                         .rx_p_in1
			rx_p_in2                                      => CONNECTED_TO_rx_p_in2,                                      --                         .rx_p_in2
			rx_p_in3                                      => CONNECTED_TO_rx_p_in3,                                      --                         .rx_p_in3
			rx_p_in4                                      => CONNECTED_TO_rx_p_in4,                                      --                         .rx_p_in4
			rx_p_in5                                      => CONNECTED_TO_rx_p_in5,                                      --                         .rx_p_in5
			rx_p_in6                                      => CONNECTED_TO_rx_p_in6,                                      --                         .rx_p_in6
			rx_p_in7                                      => CONNECTED_TO_rx_p_in7,                                      --                         .rx_p_in7
			rx_p_in8                                      => CONNECTED_TO_rx_p_in8,                                      --                         .rx_p_in8
			rx_p_in9                                      => CONNECTED_TO_rx_p_in9,                                      --                         .rx_p_in9
			rx_p_in10                                     => CONNECTED_TO_rx_p_in10,                                     --                         .rx_p_in10
			rx_p_in11                                     => CONNECTED_TO_rx_p_in11,                                     --                         .rx_p_in11
			rx_p_in12                                     => CONNECTED_TO_rx_p_in12,                                     --                         .rx_p_in12
			rx_p_in13                                     => CONNECTED_TO_rx_p_in13,                                     --                         .rx_p_in13
			rx_p_in14                                     => CONNECTED_TO_rx_p_in14,                                     --                         .rx_p_in14
			rx_p_in15                                     => CONNECTED_TO_rx_p_in15,                                     --                         .rx_p_in15
			tx_n_out0                                     => CONNECTED_TO_tx_n_out0,                                     --                         .tx_n_out0
			tx_n_out1                                     => CONNECTED_TO_tx_n_out1,                                     --                         .tx_n_out1
			tx_n_out2                                     => CONNECTED_TO_tx_n_out2,                                     --                         .tx_n_out2
			tx_n_out3                                     => CONNECTED_TO_tx_n_out3,                                     --                         .tx_n_out3
			tx_n_out4                                     => CONNECTED_TO_tx_n_out4,                                     --                         .tx_n_out4
			tx_n_out5                                     => CONNECTED_TO_tx_n_out5,                                     --                         .tx_n_out5
			tx_n_out6                                     => CONNECTED_TO_tx_n_out6,                                     --                         .tx_n_out6
			tx_n_out7                                     => CONNECTED_TO_tx_n_out7,                                     --                         .tx_n_out7
			tx_n_out8                                     => CONNECTED_TO_tx_n_out8,                                     --                         .tx_n_out8
			tx_n_out9                                     => CONNECTED_TO_tx_n_out9,                                     --                         .tx_n_out9
			tx_n_out10                                    => CONNECTED_TO_tx_n_out10,                                    --                         .tx_n_out10
			tx_n_out11                                    => CONNECTED_TO_tx_n_out11,                                    --                         .tx_n_out11
			tx_n_out12                                    => CONNECTED_TO_tx_n_out12,                                    --                         .tx_n_out12
			tx_n_out13                                    => CONNECTED_TO_tx_n_out13,                                    --                         .tx_n_out13
			tx_n_out14                                    => CONNECTED_TO_tx_n_out14,                                    --                         .tx_n_out14
			tx_n_out15                                    => CONNECTED_TO_tx_n_out15,                                    --                         .tx_n_out15
			tx_p_out0                                     => CONNECTED_TO_tx_p_out0,                                     --                         .tx_p_out0
			tx_p_out1                                     => CONNECTED_TO_tx_p_out1,                                     --                         .tx_p_out1
			tx_p_out2                                     => CONNECTED_TO_tx_p_out2,                                     --                         .tx_p_out2
			tx_p_out3                                     => CONNECTED_TO_tx_p_out3,                                     --                         .tx_p_out3
			tx_p_out4                                     => CONNECTED_TO_tx_p_out4,                                     --                         .tx_p_out4
			tx_p_out5                                     => CONNECTED_TO_tx_p_out5,                                     --                         .tx_p_out5
			tx_p_out6                                     => CONNECTED_TO_tx_p_out6,                                     --                         .tx_p_out6
			tx_p_out7                                     => CONNECTED_TO_tx_p_out7,                                     --                         .tx_p_out7
			tx_p_out8                                     => CONNECTED_TO_tx_p_out8,                                     --                         .tx_p_out8
			tx_p_out9                                     => CONNECTED_TO_tx_p_out9,                                     --                         .tx_p_out9
			tx_p_out10                                    => CONNECTED_TO_tx_p_out10,                                    --                         .tx_p_out10
			tx_p_out11                                    => CONNECTED_TO_tx_p_out11,                                    --                         .tx_p_out11
			tx_p_out12                                    => CONNECTED_TO_tx_p_out12,                                    --                         .tx_p_out12
			tx_p_out13                                    => CONNECTED_TO_tx_p_out13,                                    --                         .tx_p_out13
			tx_p_out14                                    => CONNECTED_TO_tx_p_out14,                                    --                         .tx_p_out14
			tx_p_out15                                    => CONNECTED_TO_tx_p_out15,                                    --                         .tx_p_out15
			fastp_pcie_pipe_p0_lane_rst_n                 => CONNECTED_TO_fastp_pcie_pipe_p0_lane_rst_n,                 --              fastp_pcie_.p0_lane_rst_n
			fastp_pcie_pipe_p1_lane_rst_n                 => CONNECTED_TO_fastp_pcie_pipe_p1_lane_rst_n,                 --                         .p1_lane_rst_n
			fastp_pcie_pipe_p2_lane_rst_n                 => CONNECTED_TO_fastp_pcie_pipe_p2_lane_rst_n,                 --                         .p2_lane_rst_n
			fastp_pcie_pipe_p3_lane_rst_n                 => CONNECTED_TO_fastp_pcie_pipe_p3_lane_rst_n,                 --                         .p3_lane_rst_n
			fastp_pcie_l0_pipe_clk                        => CONNECTED_TO_fastp_pcie_l0_pipe_clk,                        --                         .l0_pipe_clk
			fastp_pcie_l1_pipe_clk                        => CONNECTED_TO_fastp_pcie_l1_pipe_clk,                        --                         .l1_pipe_clk
			fastp_pcie_l2_pipe_clk                        => CONNECTED_TO_fastp_pcie_l2_pipe_clk,                        --                         .l2_pipe_clk
			fastp_pcie_l3_pipe_clk                        => CONNECTED_TO_fastp_pcie_l3_pipe_clk,                        --                         .l3_pipe_clk
			fastp_pcie_l4_pipe_clk                        => CONNECTED_TO_fastp_pcie_l4_pipe_clk,                        --                         .l4_pipe_clk
			fastp_pcie_l5_pipe_clk                        => CONNECTED_TO_fastp_pcie_l5_pipe_clk,                        --                         .l5_pipe_clk
			fastp_pcie_l6_pipe_clk                        => CONNECTED_TO_fastp_pcie_l6_pipe_clk,                        --                         .l6_pipe_clk
			fastp_pcie_l7_pipe_clk                        => CONNECTED_TO_fastp_pcie_l7_pipe_clk,                        --                         .l7_pipe_clk
			fastp_pcie_l8_pipe_clk                        => CONNECTED_TO_fastp_pcie_l8_pipe_clk,                        --                         .l8_pipe_clk
			fastp_pcie_l9_pipe_clk                        => CONNECTED_TO_fastp_pcie_l9_pipe_clk,                        --                         .l9_pipe_clk
			fastp_pcie_l10_pipe_clk                       => CONNECTED_TO_fastp_pcie_l10_pipe_clk,                       --                         .l10_pipe_clk
			fastp_pcie_l11_pipe_clk                       => CONNECTED_TO_fastp_pcie_l11_pipe_clk,                       --                         .l11_pipe_clk
			fastp_pcie_l12_pipe_clk                       => CONNECTED_TO_fastp_pcie_l12_pipe_clk,                       --                         .l12_pipe_clk
			fastp_pcie_l13_pipe_clk                       => CONNECTED_TO_fastp_pcie_l13_pipe_clk,                       --                         .l13_pipe_clk
			fastp_pcie_l14_pipe_clk                       => CONNECTED_TO_fastp_pcie_l14_pipe_clk,                       --                         .l14_pipe_clk
			fastp_pcie_l15_pipe_clk                       => CONNECTED_TO_fastp_pcie_l15_pipe_clk,                       --                         .l15_pipe_clk
			fastp_pcie_mac_phy_ch0_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch0_messagebus_o,           --  fastp_pcie_mac_phy_ch0_.ch0_messagebus_o
			fastp_pcie_mac_phy_ch0_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch0_pclk_rate_o,            --                         .ch0_pclk_rate_o
			fastp_pcie_mac_phy_ch0_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch0_powerdown_o,            --                         .ch0_powerdown_o
			fastp_pcie_mac_phy_ch0_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch0_rate_o,                 --                         .ch0_rate_o
			fastp_pcie_mac_phy_ch0_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch0_rxstandby_o,            --                         .ch0_rxstandby_o
			fastp_pcie_mac_phy_ch0_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch0_rxwidth_o,              --                         .ch0_rxwidth_o
			fastp_pcie_mac_phy_ch0_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch0_txdata_o,               --                         .ch0_txdata_o
			fastp_pcie_mac_phy_ch0_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch0_txdatavalid_o,          --                         .ch0_txdatavalid_o
			fastp_pcie_mac_phy_ch0_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch0_txdetectrx_loopback_o,  --                         .ch0_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch0_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch0_txelecidle_o,           --                         .ch0_txelecidle_o
			fastp_pcie_mac_phy_ch0_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch0_width_o,                --                         .ch0_width_o
			fastp_pcie_mac_phy_ch0_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch0_rxelecidle_disable_o,   --                         .ch0_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch0_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch0_txcmnmode_disable_o,    --                         .ch0_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch0_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch0_rxtermination_o,        --                         .ch0_rxtermination_o
			fastp_pcie_mac_phy_ch0_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch0_srisenable_o,           --                         .ch0_srisenable_o
			fastp_pcie_mac_phy_ch0_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch0_pclkchangeack_o,        --                         .ch0_pclkchangeack_o
			fastp_pcie_phy_mac_ch0_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch0_messagebus_i,           --                         .ch0_messagebus_i
			fastp_pcie_phy_mac_ch0_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch0_phystatus_i,            --                         .ch0_phystatus_i
			fastp_pcie_phy_mac_ch0_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch0_rxdata_i,               --                         .ch0_rxdata_i
			fastp_pcie_phy_mac_ch0_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch0_rxelecidle_i,           --                         .ch0_rxelecidle_i
			fastp_pcie_phy_mac_ch0_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch0_rxstandbystatus_i,      --                         .ch0_rxstandbystatus_i
			fastp_pcie_phy_mac_ch0_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch0_rxstatus_i,             --                         .ch0_rxstatus_i
			fastp_pcie_phy_mac_ch0_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch0_rxvalid_i,              --                         .ch0_rxvalid_i
			fastp_pcie_phy_mac_ch0_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch0_pclkchangeok_i,         --                         .ch0_pclkchangeok_i
			fastp_pcie_mac_phy_ch1_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch1_messagebus_o,           --  fastp_pcie_mac_phy_ch1_.ch1_messagebus_o
			fastp_pcie_mac_phy_ch1_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch1_pclk_rate_o,            --                         .ch1_pclk_rate_o
			fastp_pcie_mac_phy_ch1_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch1_powerdown_o,            --                         .ch1_powerdown_o
			fastp_pcie_mac_phy_ch1_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch1_rate_o,                 --                         .ch1_rate_o
			fastp_pcie_mac_phy_ch1_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch1_rxstandby_o,            --                         .ch1_rxstandby_o
			fastp_pcie_mac_phy_ch1_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch1_rxwidth_o,              --                         .ch1_rxwidth_o
			fastp_pcie_mac_phy_ch1_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch1_txdata_o,               --                         .ch1_txdata_o
			fastp_pcie_mac_phy_ch1_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch1_txdatavalid_o,          --                         .ch1_txdatavalid_o
			fastp_pcie_mac_phy_ch1_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch1_txdetectrx_loopback_o,  --                         .ch1_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch1_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch1_txelecidle_o,           --                         .ch1_txelecidle_o
			fastp_pcie_mac_phy_ch1_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch1_width_o,                --                         .ch1_width_o
			fastp_pcie_mac_phy_ch1_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch1_rxelecidle_disable_o,   --                         .ch1_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch1_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch1_txcmnmode_disable_o,    --                         .ch1_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch1_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch1_rxtermination_o,        --                         .ch1_rxtermination_o
			fastp_pcie_mac_phy_ch1_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch1_srisenable_o,           --                         .ch1_srisenable_o
			fastp_pcie_mac_phy_ch1_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch1_pclkchangeack_o,        --                         .ch1_pclkchangeack_o
			fastp_pcie_phy_mac_ch1_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch1_messagebus_i,           --                         .ch1_messagebus_i
			fastp_pcie_phy_mac_ch1_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch1_phystatus_i,            --                         .ch1_phystatus_i
			fastp_pcie_phy_mac_ch1_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch1_rxdata_i,               --                         .ch1_rxdata_i
			fastp_pcie_phy_mac_ch1_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch1_rxelecidle_i,           --                         .ch1_rxelecidle_i
			fastp_pcie_phy_mac_ch1_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch1_rxstandbystatus_i,      --                         .ch1_rxstandbystatus_i
			fastp_pcie_phy_mac_ch1_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch1_rxstatus_i,             --                         .ch1_rxstatus_i
			fastp_pcie_phy_mac_ch1_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch1_rxvalid_i,              --                         .ch1_rxvalid_i
			fastp_pcie_phy_mac_ch1_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch1_pclkchangeok_i,         --                         .ch1_pclkchangeok_i
			fastp_pcie_mac_phy_ch2_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch2_messagebus_o,           --  fastp_pcie_mac_phy_ch2_.ch2_messagebus_o
			fastp_pcie_mac_phy_ch2_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch2_pclk_rate_o,            --                         .ch2_pclk_rate_o
			fastp_pcie_mac_phy_ch2_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch2_powerdown_o,            --                         .ch2_powerdown_o
			fastp_pcie_mac_phy_ch2_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch2_rate_o,                 --                         .ch2_rate_o
			fastp_pcie_mac_phy_ch2_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch2_rxstandby_o,            --                         .ch2_rxstandby_o
			fastp_pcie_mac_phy_ch2_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch2_rxwidth_o,              --                         .ch2_rxwidth_o
			fastp_pcie_mac_phy_ch2_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch2_txdata_o,               --                         .ch2_txdata_o
			fastp_pcie_mac_phy_ch2_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch2_txdatavalid_o,          --                         .ch2_txdatavalid_o
			fastp_pcie_mac_phy_ch2_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch2_txdetectrx_loopback_o,  --                         .ch2_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch2_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch2_txelecidle_o,           --                         .ch2_txelecidle_o
			fastp_pcie_mac_phy_ch2_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch2_width_o,                --                         .ch2_width_o
			fastp_pcie_mac_phy_ch2_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch2_rxelecidle_disable_o,   --                         .ch2_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch2_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch2_txcmnmode_disable_o,    --                         .ch2_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch2_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch2_rxtermination_o,        --                         .ch2_rxtermination_o
			fastp_pcie_mac_phy_ch2_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch2_srisenable_o,           --                         .ch2_srisenable_o
			fastp_pcie_mac_phy_ch2_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch2_pclkchangeack_o,        --                         .ch2_pclkchangeack_o
			fastp_pcie_phy_mac_ch2_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch2_messagebus_i,           --                         .ch2_messagebus_i
			fastp_pcie_phy_mac_ch2_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch2_phystatus_i,            --                         .ch2_phystatus_i
			fastp_pcie_phy_mac_ch2_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch2_rxdata_i,               --                         .ch2_rxdata_i
			fastp_pcie_phy_mac_ch2_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch2_rxelecidle_i,           --                         .ch2_rxelecidle_i
			fastp_pcie_phy_mac_ch2_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch2_rxstandbystatus_i,      --                         .ch2_rxstandbystatus_i
			fastp_pcie_phy_mac_ch2_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch2_rxstatus_i,             --                         .ch2_rxstatus_i
			fastp_pcie_phy_mac_ch2_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch2_rxvalid_i,              --                         .ch2_rxvalid_i
			fastp_pcie_phy_mac_ch2_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch2_pclkchangeok_i,         --                         .ch2_pclkchangeok_i
			fastp_pcie_mac_phy_ch3_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch3_messagebus_o,           --  fastp_pcie_mac_phy_ch3_.ch3_messagebus_o
			fastp_pcie_mac_phy_ch3_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch3_pclk_rate_o,            --                         .ch3_pclk_rate_o
			fastp_pcie_mac_phy_ch3_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch3_powerdown_o,            --                         .ch3_powerdown_o
			fastp_pcie_mac_phy_ch3_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch3_rate_o,                 --                         .ch3_rate_o
			fastp_pcie_mac_phy_ch3_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch3_rxstandby_o,            --                         .ch3_rxstandby_o
			fastp_pcie_mac_phy_ch3_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch3_rxwidth_o,              --                         .ch3_rxwidth_o
			fastp_pcie_mac_phy_ch3_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch3_txdata_o,               --                         .ch3_txdata_o
			fastp_pcie_mac_phy_ch3_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch3_txdatavalid_o,          --                         .ch3_txdatavalid_o
			fastp_pcie_mac_phy_ch3_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch3_txdetectrx_loopback_o,  --                         .ch3_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch3_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch3_txelecidle_o,           --                         .ch3_txelecidle_o
			fastp_pcie_mac_phy_ch3_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch3_width_o,                --                         .ch3_width_o
			fastp_pcie_mac_phy_ch3_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch3_rxelecidle_disable_o,   --                         .ch3_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch3_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch3_txcmnmode_disable_o,    --                         .ch3_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch3_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch3_rxtermination_o,        --                         .ch3_rxtermination_o
			fastp_pcie_mac_phy_ch3_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch3_srisenable_o,           --                         .ch3_srisenable_o
			fastp_pcie_mac_phy_ch3_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch3_pclkchangeack_o,        --                         .ch3_pclkchangeack_o
			fastp_pcie_phy_mac_ch3_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch3_messagebus_i,           --                         .ch3_messagebus_i
			fastp_pcie_phy_mac_ch3_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch3_phystatus_i,            --                         .ch3_phystatus_i
			fastp_pcie_phy_mac_ch3_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch3_rxdata_i,               --                         .ch3_rxdata_i
			fastp_pcie_phy_mac_ch3_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch3_rxelecidle_i,           --                         .ch3_rxelecidle_i
			fastp_pcie_phy_mac_ch3_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch3_rxstandbystatus_i,      --                         .ch3_rxstandbystatus_i
			fastp_pcie_phy_mac_ch3_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch3_rxstatus_i,             --                         .ch3_rxstatus_i
			fastp_pcie_phy_mac_ch3_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch3_rxvalid_i,              --                         .ch3_rxvalid_i
			fastp_pcie_phy_mac_ch3_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch3_pclkchangeok_i,         --                         .ch3_pclkchangeok_i
			fastp_pcie_mac_phy_ch4_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch4_messagebus_o,           --  fastp_pcie_mac_phy_ch4_.ch4_messagebus_o
			fastp_pcie_mac_phy_ch4_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch4_pclk_rate_o,            --                         .ch4_pclk_rate_o
			fastp_pcie_mac_phy_ch4_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch4_powerdown_o,            --                         .ch4_powerdown_o
			fastp_pcie_mac_phy_ch4_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch4_rate_o,                 --                         .ch4_rate_o
			fastp_pcie_mac_phy_ch4_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch4_rxstandby_o,            --                         .ch4_rxstandby_o
			fastp_pcie_mac_phy_ch4_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch4_rxwidth_o,              --                         .ch4_rxwidth_o
			fastp_pcie_mac_phy_ch4_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch4_txdata_o,               --                         .ch4_txdata_o
			fastp_pcie_mac_phy_ch4_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch4_txdatavalid_o,          --                         .ch4_txdatavalid_o
			fastp_pcie_mac_phy_ch4_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch4_txdetectrx_loopback_o,  --                         .ch4_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch4_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch4_txelecidle_o,           --                         .ch4_txelecidle_o
			fastp_pcie_mac_phy_ch4_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch4_width_o,                --                         .ch4_width_o
			fastp_pcie_mac_phy_ch4_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch4_rxelecidle_disable_o,   --                         .ch4_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch4_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch4_txcmnmode_disable_o,    --                         .ch4_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch4_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch4_rxtermination_o,        --                         .ch4_rxtermination_o
			fastp_pcie_mac_phy_ch4_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch4_srisenable_o,           --                         .ch4_srisenable_o
			fastp_pcie_mac_phy_ch4_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch4_pclkchangeack_o,        --                         .ch4_pclkchangeack_o
			fastp_pcie_phy_mac_ch4_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch4_messagebus_i,           --                         .ch4_messagebus_i
			fastp_pcie_phy_mac_ch4_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch4_phystatus_i,            --                         .ch4_phystatus_i
			fastp_pcie_phy_mac_ch4_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch4_rxdata_i,               --                         .ch4_rxdata_i
			fastp_pcie_phy_mac_ch4_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch4_rxelecidle_i,           --                         .ch4_rxelecidle_i
			fastp_pcie_phy_mac_ch4_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch4_rxstandbystatus_i,      --                         .ch4_rxstandbystatus_i
			fastp_pcie_phy_mac_ch4_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch4_rxstatus_i,             --                         .ch4_rxstatus_i
			fastp_pcie_phy_mac_ch4_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch4_rxvalid_i,              --                         .ch4_rxvalid_i
			fastp_pcie_phy_mac_ch4_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch4_pclkchangeok_i,         --                         .ch4_pclkchangeok_i
			fastp_pcie_mac_phy_ch5_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch5_messagebus_o,           --  fastp_pcie_mac_phy_ch5_.ch5_messagebus_o
			fastp_pcie_mac_phy_ch5_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch5_pclk_rate_o,            --                         .ch5_pclk_rate_o
			fastp_pcie_mac_phy_ch5_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch5_powerdown_o,            --                         .ch5_powerdown_o
			fastp_pcie_mac_phy_ch5_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch5_rate_o,                 --                         .ch5_rate_o
			fastp_pcie_mac_phy_ch5_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch5_rxstandby_o,            --                         .ch5_rxstandby_o
			fastp_pcie_mac_phy_ch5_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch5_rxwidth_o,              --                         .ch5_rxwidth_o
			fastp_pcie_mac_phy_ch5_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch5_txdata_o,               --                         .ch5_txdata_o
			fastp_pcie_mac_phy_ch5_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch5_txdatavalid_o,          --                         .ch5_txdatavalid_o
			fastp_pcie_mac_phy_ch5_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch5_txdetectrx_loopback_o,  --                         .ch5_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch5_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch5_txelecidle_o,           --                         .ch5_txelecidle_o
			fastp_pcie_mac_phy_ch5_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch5_width_o,                --                         .ch5_width_o
			fastp_pcie_mac_phy_ch5_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch5_rxelecidle_disable_o,   --                         .ch5_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch5_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch5_txcmnmode_disable_o,    --                         .ch5_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch5_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch5_rxtermination_o,        --                         .ch5_rxtermination_o
			fastp_pcie_mac_phy_ch5_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch5_srisenable_o,           --                         .ch5_srisenable_o
			fastp_pcie_mac_phy_ch5_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch5_pclkchangeack_o,        --                         .ch5_pclkchangeack_o
			fastp_pcie_phy_mac_ch5_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch5_messagebus_i,           --                         .ch5_messagebus_i
			fastp_pcie_phy_mac_ch5_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch5_phystatus_i,            --                         .ch5_phystatus_i
			fastp_pcie_phy_mac_ch5_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch5_rxdata_i,               --                         .ch5_rxdata_i
			fastp_pcie_phy_mac_ch5_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch5_rxelecidle_i,           --                         .ch5_rxelecidle_i
			fastp_pcie_phy_mac_ch5_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch5_rxstandbystatus_i,      --                         .ch5_rxstandbystatus_i
			fastp_pcie_phy_mac_ch5_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch5_rxstatus_i,             --                         .ch5_rxstatus_i
			fastp_pcie_phy_mac_ch5_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch5_rxvalid_i,              --                         .ch5_rxvalid_i
			fastp_pcie_phy_mac_ch5_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch5_pclkchangeok_i,         --                         .ch5_pclkchangeok_i
			fastp_pcie_mac_phy_ch6_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch6_messagebus_o,           --  fastp_pcie_mac_phy_ch6_.ch6_messagebus_o
			fastp_pcie_mac_phy_ch6_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch6_pclk_rate_o,            --                         .ch6_pclk_rate_o
			fastp_pcie_mac_phy_ch6_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch6_powerdown_o,            --                         .ch6_powerdown_o
			fastp_pcie_mac_phy_ch6_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch6_rate_o,                 --                         .ch6_rate_o
			fastp_pcie_mac_phy_ch6_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch6_rxstandby_o,            --                         .ch6_rxstandby_o
			fastp_pcie_mac_phy_ch6_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch6_rxwidth_o,              --                         .ch6_rxwidth_o
			fastp_pcie_mac_phy_ch6_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch6_txdata_o,               --                         .ch6_txdata_o
			fastp_pcie_mac_phy_ch6_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch6_txdatavalid_o,          --                         .ch6_txdatavalid_o
			fastp_pcie_mac_phy_ch6_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch6_txdetectrx_loopback_o,  --                         .ch6_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch6_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch6_txelecidle_o,           --                         .ch6_txelecidle_o
			fastp_pcie_mac_phy_ch6_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch6_width_o,                --                         .ch6_width_o
			fastp_pcie_mac_phy_ch6_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch6_rxelecidle_disable_o,   --                         .ch6_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch6_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch6_txcmnmode_disable_o,    --                         .ch6_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch6_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch6_rxtermination_o,        --                         .ch6_rxtermination_o
			fastp_pcie_mac_phy_ch6_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch6_srisenable_o,           --                         .ch6_srisenable_o
			fastp_pcie_mac_phy_ch6_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch6_pclkchangeack_o,        --                         .ch6_pclkchangeack_o
			fastp_pcie_phy_mac_ch6_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch6_messagebus_i,           --                         .ch6_messagebus_i
			fastp_pcie_phy_mac_ch6_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch6_phystatus_i,            --                         .ch6_phystatus_i
			fastp_pcie_phy_mac_ch6_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch6_rxdata_i,               --                         .ch6_rxdata_i
			fastp_pcie_phy_mac_ch6_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch6_rxelecidle_i,           --                         .ch6_rxelecidle_i
			fastp_pcie_phy_mac_ch6_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch6_rxstandbystatus_i,      --                         .ch6_rxstandbystatus_i
			fastp_pcie_phy_mac_ch6_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch6_rxstatus_i,             --                         .ch6_rxstatus_i
			fastp_pcie_phy_mac_ch6_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch6_rxvalid_i,              --                         .ch6_rxvalid_i
			fastp_pcie_phy_mac_ch6_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch6_pclkchangeok_i,         --                         .ch6_pclkchangeok_i
			fastp_pcie_mac_phy_ch7_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch7_messagebus_o,           --  fastp_pcie_mac_phy_ch7_.ch7_messagebus_o
			fastp_pcie_mac_phy_ch7_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch7_pclk_rate_o,            --                         .ch7_pclk_rate_o
			fastp_pcie_mac_phy_ch7_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch7_powerdown_o,            --                         .ch7_powerdown_o
			fastp_pcie_mac_phy_ch7_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch7_rate_o,                 --                         .ch7_rate_o
			fastp_pcie_mac_phy_ch7_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch7_rxstandby_o,            --                         .ch7_rxstandby_o
			fastp_pcie_mac_phy_ch7_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch7_rxwidth_o,              --                         .ch7_rxwidth_o
			fastp_pcie_mac_phy_ch7_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch7_txdata_o,               --                         .ch7_txdata_o
			fastp_pcie_mac_phy_ch7_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch7_txdatavalid_o,          --                         .ch7_txdatavalid_o
			fastp_pcie_mac_phy_ch7_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch7_txdetectrx_loopback_o,  --                         .ch7_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch7_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch7_txelecidle_o,           --                         .ch7_txelecidle_o
			fastp_pcie_mac_phy_ch7_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch7_width_o,                --                         .ch7_width_o
			fastp_pcie_mac_phy_ch7_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch7_rxelecidle_disable_o,   --                         .ch7_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch7_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch7_txcmnmode_disable_o,    --                         .ch7_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch7_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch7_rxtermination_o,        --                         .ch7_rxtermination_o
			fastp_pcie_mac_phy_ch7_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch7_srisenable_o,           --                         .ch7_srisenable_o
			fastp_pcie_mac_phy_ch7_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch7_pclkchangeack_o,        --                         .ch7_pclkchangeack_o
			fastp_pcie_phy_mac_ch7_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch7_messagebus_i,           --                         .ch7_messagebus_i
			fastp_pcie_phy_mac_ch7_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch7_phystatus_i,            --                         .ch7_phystatus_i
			fastp_pcie_phy_mac_ch7_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch7_rxdata_i,               --                         .ch7_rxdata_i
			fastp_pcie_phy_mac_ch7_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch7_rxelecidle_i,           --                         .ch7_rxelecidle_i
			fastp_pcie_phy_mac_ch7_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch7_rxstandbystatus_i,      --                         .ch7_rxstandbystatus_i
			fastp_pcie_phy_mac_ch7_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch7_rxstatus_i,             --                         .ch7_rxstatus_i
			fastp_pcie_phy_mac_ch7_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch7_rxvalid_i,              --                         .ch7_rxvalid_i
			fastp_pcie_phy_mac_ch7_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch7_pclkchangeok_i,         --                         .ch7_pclkchangeok_i
			fastp_pcie_mac_phy_ch8_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch8_messagebus_o,           --  fastp_pcie_mac_phy_ch8_.ch8_messagebus_o
			fastp_pcie_mac_phy_ch8_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch8_pclk_rate_o,            --                         .ch8_pclk_rate_o
			fastp_pcie_mac_phy_ch8_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch8_powerdown_o,            --                         .ch8_powerdown_o
			fastp_pcie_mac_phy_ch8_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch8_rate_o,                 --                         .ch8_rate_o
			fastp_pcie_mac_phy_ch8_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch8_rxstandby_o,            --                         .ch8_rxstandby_o
			fastp_pcie_mac_phy_ch8_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch8_rxwidth_o,              --                         .ch8_rxwidth_o
			fastp_pcie_mac_phy_ch8_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch8_txdata_o,               --                         .ch8_txdata_o
			fastp_pcie_mac_phy_ch8_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch8_txdatavalid_o,          --                         .ch8_txdatavalid_o
			fastp_pcie_mac_phy_ch8_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch8_txdetectrx_loopback_o,  --                         .ch8_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch8_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch8_txelecidle_o,           --                         .ch8_txelecidle_o
			fastp_pcie_mac_phy_ch8_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch8_width_o,                --                         .ch8_width_o
			fastp_pcie_mac_phy_ch8_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch8_rxelecidle_disable_o,   --                         .ch8_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch8_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch8_txcmnmode_disable_o,    --                         .ch8_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch8_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch8_rxtermination_o,        --                         .ch8_rxtermination_o
			fastp_pcie_mac_phy_ch8_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch8_srisenable_o,           --                         .ch8_srisenable_o
			fastp_pcie_mac_phy_ch8_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch8_pclkchangeack_o,        --                         .ch8_pclkchangeack_o
			fastp_pcie_phy_mac_ch8_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch8_messagebus_i,           --  fastp_pcie_phy_mac_ch8_.ch8_messagebus_i
			fastp_pcie_phy_mac_ch8_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch8_phystatus_i,            --                         .ch8_phystatus_i
			fastp_pcie_phy_mac_ch8_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch8_rxdata_i,               --                         .ch8_rxdata_i
			fastp_pcie_phy_mac_ch8_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch8_rxelecidle_i,           --                         .ch8_rxelecidle_i
			fastp_pcie_phy_mac_ch8_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch8_rxstandbystatus_i,      --                         .ch8_rxstandbystatus_i
			fastp_pcie_phy_mac_ch8_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch8_rxstatus_i,             --                         .ch8_rxstatus_i
			fastp_pcie_phy_mac_ch8_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch8_rxvalid_i,              --                         .ch8_rxvalid_i
			fastp_pcie_phy_mac_ch8_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch8_pclkchangeok_i,         --                         .ch8_pclkchangeok_i
			fastp_pcie_mac_phy_ch9_messagebus_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch9_messagebus_o,           --  fastp_pcie_mac_phy_ch9_.ch9_messagebus_o
			fastp_pcie_mac_phy_ch9_pclk_rate_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch9_pclk_rate_o,            --                         .ch9_pclk_rate_o
			fastp_pcie_mac_phy_ch9_powerdown_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch9_powerdown_o,            --                         .ch9_powerdown_o
			fastp_pcie_mac_phy_ch9_rate_o                 => CONNECTED_TO_fastp_pcie_mac_phy_ch9_rate_o,                 --                         .ch9_rate_o
			fastp_pcie_mac_phy_ch9_rxstandby_o            => CONNECTED_TO_fastp_pcie_mac_phy_ch9_rxstandby_o,            --                         .ch9_rxstandby_o
			fastp_pcie_mac_phy_ch9_rxwidth_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch9_rxwidth_o,              --                         .ch9_rxwidth_o
			fastp_pcie_mac_phy_ch9_txdata_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch9_txdata_o,               --                         .ch9_txdata_o
			fastp_pcie_mac_phy_ch9_txdatavalid_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch9_txdatavalid_o,          --                         .ch9_txdatavalid_o
			fastp_pcie_mac_phy_ch9_txdetectrx_loopback_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch9_txdetectrx_loopback_o,  --                         .ch9_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch9_txelecidle_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch9_txelecidle_o,           --                         .ch9_txelecidle_o
			fastp_pcie_mac_phy_ch9_width_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch9_width_o,                --                         .ch9_width_o
			fastp_pcie_mac_phy_ch9_rxelecidle_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch9_rxelecidle_disable_o,   --                         .ch9_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch9_txcmnmode_disable_o    => CONNECTED_TO_fastp_pcie_mac_phy_ch9_txcmnmode_disable_o,    --                         .ch9_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch9_rxtermination_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch9_rxtermination_o,        --                         .ch9_rxtermination_o
			fastp_pcie_mac_phy_ch9_srisenable_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch9_srisenable_o,           --                         .ch9_srisenable_o
			fastp_pcie_mac_phy_ch9_pclkchangeack_o        => CONNECTED_TO_fastp_pcie_mac_phy_ch9_pclkchangeack_o,        --                         .ch9_pclkchangeack_o
			fastp_pcie_phy_mac_ch9_messagebus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch9_messagebus_i,           --  fastp_pcie_phy_mac_ch9_.ch9_messagebus_i
			fastp_pcie_phy_mac_ch9_phystatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch9_phystatus_i,            --                         .ch9_phystatus_i
			fastp_pcie_phy_mac_ch9_rxdata_i               => CONNECTED_TO_fastp_pcie_phy_mac_ch9_rxdata_i,               --                         .ch9_rxdata_i
			fastp_pcie_phy_mac_ch9_rxelecidle_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch9_rxelecidle_i,           --                         .ch9_rxelecidle_i
			fastp_pcie_phy_mac_ch9_rxstandbystatus_i      => CONNECTED_TO_fastp_pcie_phy_mac_ch9_rxstandbystatus_i,      --                         .ch9_rxstandbystatus_i
			fastp_pcie_phy_mac_ch9_rxstatus_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch9_rxstatus_i,             --                         .ch9_rxstatus_i
			fastp_pcie_phy_mac_ch9_rxvalid_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch9_rxvalid_i,              --                         .ch9_rxvalid_i
			fastp_pcie_phy_mac_ch9_pclkchangeok_i         => CONNECTED_TO_fastp_pcie_phy_mac_ch9_pclkchangeok_i,         --                         .ch9_pclkchangeok_i
			fastp_pcie_mac_phy_ch10_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch10_messagebus_o,          -- fastp_pcie_mac_phy_ch10_.ch10_messagebus_o
			fastp_pcie_mac_phy_ch10_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch10_pclk_rate_o,           --                         .ch10_pclk_rate_o
			fastp_pcie_mac_phy_ch10_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch10_powerdown_o,           --                         .ch10_powerdown_o
			fastp_pcie_mac_phy_ch10_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch10_rate_o,                --                         .ch10_rate_o
			fastp_pcie_mac_phy_ch10_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch10_rxstandby_o,           --                         .ch10_rxstandby_o
			fastp_pcie_mac_phy_ch10_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch10_rxwidth_o,             --                         .ch10_rxwidth_o
			fastp_pcie_mac_phy_ch10_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch10_txdata_o,              --                         .ch10_txdata_o
			fastp_pcie_mac_phy_ch10_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch10_txdatavalid_o,         --                         .ch10_txdatavalid_o
			fastp_pcie_mac_phy_ch10_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch10_txdetectrx_loopback_o, --                         .ch10_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch10_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch10_txelecidle_o,          --                         .ch10_txelecidle_o
			fastp_pcie_mac_phy_ch10_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch10_width_o,               --                         .ch10_width_o
			fastp_pcie_mac_phy_ch10_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch10_rxelecidle_disable_o,  --                         .ch10_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch10_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch10_txcmnmode_disable_o,   --                         .ch10_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch10_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch10_rxtermination_o,       --                         .ch10_rxtermination_o
			fastp_pcie_mac_phy_ch10_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch10_srisenable_o,          --                         .ch10_srisenable_o
			fastp_pcie_mac_phy_ch10_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch10_pclkchangeack_o,       --                         .ch10_pclkchangeack_o
			fastp_pcie_phy_mac_ch10_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch10_messagebus_i,          -- fastp_pcie_phy_mac_ch10_.ch10_messagebus_i
			fastp_pcie_phy_mac_ch10_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch10_phystatus_i,           --                         .ch10_phystatus_i
			fastp_pcie_phy_mac_ch10_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch10_rxdata_i,              --                         .ch10_rxdata_i
			fastp_pcie_phy_mac_ch10_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch10_rxelecidle_i,          --                         .ch10_rxelecidle_i
			fastp_pcie_phy_mac_ch10_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch10_rxstandbystatus_i,     --                         .ch10_rxstandbystatus_i
			fastp_pcie_phy_mac_ch10_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch10_rxstatus_i,            --                         .ch10_rxstatus_i
			fastp_pcie_phy_mac_ch10_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch10_rxvalid_i,             --                         .ch10_rxvalid_i
			fastp_pcie_phy_mac_ch10_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch10_pclkchangeok_i,        --                         .ch10_pclkchangeok_i
			fastp_pcie_mac_phy_ch11_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch11_messagebus_o,          -- fastp_pcie_mac_phy_ch11_.ch11_messagebus_o
			fastp_pcie_mac_phy_ch11_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch11_pclk_rate_o,           --                         .ch11_pclk_rate_o
			fastp_pcie_mac_phy_ch11_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch11_powerdown_o,           --                         .ch11_powerdown_o
			fastp_pcie_mac_phy_ch11_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch11_rate_o,                --                         .ch11_rate_o
			fastp_pcie_mac_phy_ch11_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch11_rxstandby_o,           --                         .ch11_rxstandby_o
			fastp_pcie_mac_phy_ch11_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch11_rxwidth_o,             --                         .ch11_rxwidth_o
			fastp_pcie_mac_phy_ch11_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch11_txdata_o,              --                         .ch11_txdata_o
			fastp_pcie_mac_phy_ch11_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch11_txdatavalid_o,         --                         .ch11_txdatavalid_o
			fastp_pcie_mac_phy_ch11_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch11_txdetectrx_loopback_o, --                         .ch11_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch11_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch11_txelecidle_o,          --                         .ch11_txelecidle_o
			fastp_pcie_mac_phy_ch11_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch11_width_o,               --                         .ch11_width_o
			fastp_pcie_mac_phy_ch11_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch11_rxelecidle_disable_o,  --                         .ch11_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch11_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch11_txcmnmode_disable_o,   --                         .ch11_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch11_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch11_rxtermination_o,       --                         .ch11_rxtermination_o
			fastp_pcie_mac_phy_ch11_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch11_srisenable_o,          --                         .ch11_srisenable_o
			fastp_pcie_mac_phy_ch11_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch11_pclkchangeack_o,       --                         .ch11_pclkchangeack_o
			fastp_pcie_phy_mac_ch11_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch11_messagebus_i,          -- fastp_pcie_phy_mac_ch11_.ch11_messagebus_i
			fastp_pcie_phy_mac_ch11_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch11_phystatus_i,           --                         .ch11_phystatus_i
			fastp_pcie_phy_mac_ch11_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch11_rxdata_i,              --                         .ch11_rxdata_i
			fastp_pcie_phy_mac_ch11_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch11_rxelecidle_i,          --                         .ch11_rxelecidle_i
			fastp_pcie_phy_mac_ch11_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch11_rxstandbystatus_i,     --                         .ch11_rxstandbystatus_i
			fastp_pcie_phy_mac_ch11_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch11_rxstatus_i,            --                         .ch11_rxstatus_i
			fastp_pcie_phy_mac_ch11_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch11_rxvalid_i,             --                         .ch11_rxvalid_i
			fastp_pcie_phy_mac_ch11_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch11_pclkchangeok_i,        --                         .ch11_pclkchangeok_i
			fastp_pcie_mac_phy_ch12_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch12_messagebus_o,          -- fastp_pcie_mac_phy_ch12_.ch12_messagebus_o
			fastp_pcie_mac_phy_ch12_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch12_pclk_rate_o,           --                         .ch12_pclk_rate_o
			fastp_pcie_mac_phy_ch12_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch12_powerdown_o,           --                         .ch12_powerdown_o
			fastp_pcie_mac_phy_ch12_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch12_rate_o,                --                         .ch12_rate_o
			fastp_pcie_mac_phy_ch12_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch12_rxstandby_o,           --                         .ch12_rxstandby_o
			fastp_pcie_mac_phy_ch12_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch12_rxwidth_o,             --                         .ch12_rxwidth_o
			fastp_pcie_mac_phy_ch12_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch12_txdata_o,              --                         .ch12_txdata_o
			fastp_pcie_mac_phy_ch12_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch12_txdatavalid_o,         --                         .ch12_txdatavalid_o
			fastp_pcie_mac_phy_ch12_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch12_txdetectrx_loopback_o, --                         .ch12_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch12_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch12_txelecidle_o,          --                         .ch12_txelecidle_o
			fastp_pcie_mac_phy_ch12_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch12_width_o,               --                         .ch12_width_o
			fastp_pcie_mac_phy_ch12_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch12_rxelecidle_disable_o,  --                         .ch12_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch12_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch12_txcmnmode_disable_o,   --                         .ch12_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch12_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch12_rxtermination_o,       --                         .ch12_rxtermination_o
			fastp_pcie_mac_phy_ch12_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch12_srisenable_o,          --                         .ch12_srisenable_o
			fastp_pcie_mac_phy_ch12_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch12_pclkchangeack_o,       --                         .ch12_pclkchangeack_o
			fastp_pcie_phy_mac_ch12_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch12_messagebus_i,          -- fastp_pcie_phy_mac_ch12_.ch12_messagebus_i
			fastp_pcie_phy_mac_ch12_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch12_phystatus_i,           --                         .ch12_phystatus_i
			fastp_pcie_phy_mac_ch12_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch12_rxdata_i,              --                         .ch12_rxdata_i
			fastp_pcie_phy_mac_ch12_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch12_rxelecidle_i,          --                         .ch12_rxelecidle_i
			fastp_pcie_phy_mac_ch12_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch12_rxstandbystatus_i,     --                         .ch12_rxstandbystatus_i
			fastp_pcie_phy_mac_ch12_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch12_rxstatus_i,            --                         .ch12_rxstatus_i
			fastp_pcie_phy_mac_ch12_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch12_rxvalid_i,             --                         .ch12_rxvalid_i
			fastp_pcie_phy_mac_ch12_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch12_pclkchangeok_i,        --                         .ch12_pclkchangeok_i
			fastp_pcie_mac_phy_ch13_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch13_messagebus_o,          -- fastp_pcie_mac_phy_ch13_.ch13_messagebus_o
			fastp_pcie_mac_phy_ch13_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch13_pclk_rate_o,           --                         .ch13_pclk_rate_o
			fastp_pcie_mac_phy_ch13_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch13_powerdown_o,           --                         .ch13_powerdown_o
			fastp_pcie_mac_phy_ch13_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch13_rate_o,                --                         .ch13_rate_o
			fastp_pcie_mac_phy_ch13_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch13_rxstandby_o,           --                         .ch13_rxstandby_o
			fastp_pcie_mac_phy_ch13_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch13_rxwidth_o,             --                         .ch13_rxwidth_o
			fastp_pcie_mac_phy_ch13_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch13_txdata_o,              --                         .ch13_txdata_o
			fastp_pcie_mac_phy_ch13_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch13_txdatavalid_o,         --                         .ch13_txdatavalid_o
			fastp_pcie_mac_phy_ch13_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch13_txdetectrx_loopback_o, --                         .ch13_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch13_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch13_txelecidle_o,          --                         .ch13_txelecidle_o
			fastp_pcie_mac_phy_ch13_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch13_width_o,               --                         .ch13_width_o
			fastp_pcie_mac_phy_ch13_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch13_rxelecidle_disable_o,  --                         .ch13_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch13_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch13_txcmnmode_disable_o,   --                         .ch13_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch13_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch13_rxtermination_o,       --                         .ch13_rxtermination_o
			fastp_pcie_mac_phy_ch13_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch13_srisenable_o,          --                         .ch13_srisenable_o
			fastp_pcie_mac_phy_ch13_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch13_pclkchangeack_o,       --                         .ch13_pclkchangeack_o
			fastp_pcie_phy_mac_ch13_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch13_messagebus_i,          -- fastp_pcie_phy_mac_ch13_.ch13_messagebus_i
			fastp_pcie_phy_mac_ch13_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch13_phystatus_i,           --                         .ch13_phystatus_i
			fastp_pcie_phy_mac_ch13_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch13_rxdata_i,              --                         .ch13_rxdata_i
			fastp_pcie_phy_mac_ch13_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch13_rxelecidle_i,          --                         .ch13_rxelecidle_i
			fastp_pcie_phy_mac_ch13_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch13_rxstandbystatus_i,     --                         .ch13_rxstandbystatus_i
			fastp_pcie_phy_mac_ch13_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch13_rxstatus_i,            --                         .ch13_rxstatus_i
			fastp_pcie_phy_mac_ch13_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch13_rxvalid_i,             --                         .ch13_rxvalid_i
			fastp_pcie_phy_mac_ch13_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch13_pclkchangeok_i,        --                         .ch13_pclkchangeok_i
			fastp_pcie_mac_phy_ch14_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch14_messagebus_o,          -- fastp_pcie_mac_phy_ch14_.ch14_messagebus_o
			fastp_pcie_mac_phy_ch14_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch14_pclk_rate_o,           --                         .ch14_pclk_rate_o
			fastp_pcie_mac_phy_ch14_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch14_powerdown_o,           --                         .ch14_powerdown_o
			fastp_pcie_mac_phy_ch14_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch14_rate_o,                --                         .ch14_rate_o
			fastp_pcie_mac_phy_ch14_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch14_rxstandby_o,           --                         .ch14_rxstandby_o
			fastp_pcie_mac_phy_ch14_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch14_rxwidth_o,             --                         .ch14_rxwidth_o
			fastp_pcie_mac_phy_ch14_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch14_txdata_o,              --                         .ch14_txdata_o
			fastp_pcie_mac_phy_ch14_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch14_txdatavalid_o,         --                         .ch14_txdatavalid_o
			fastp_pcie_mac_phy_ch14_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch14_txdetectrx_loopback_o, --                         .ch14_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch14_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch14_txelecidle_o,          --                         .ch14_txelecidle_o
			fastp_pcie_mac_phy_ch14_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch14_width_o,               --                         .ch14_width_o
			fastp_pcie_mac_phy_ch14_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch14_rxelecidle_disable_o,  --                         .ch14_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch14_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch14_txcmnmode_disable_o,   --                         .ch14_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch14_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch14_rxtermination_o,       --                         .ch14_rxtermination_o
			fastp_pcie_mac_phy_ch14_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch14_srisenable_o,          --                         .ch14_srisenable_o
			fastp_pcie_mac_phy_ch14_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch14_pclkchangeack_o,       --                         .ch14_pclkchangeack_o
			fastp_pcie_phy_mac_ch14_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch14_messagebus_i,          -- fastp_pcie_phy_mac_ch14_.ch14_messagebus_i
			fastp_pcie_phy_mac_ch14_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch14_phystatus_i,           --                         .ch14_phystatus_i
			fastp_pcie_phy_mac_ch14_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch14_rxdata_i,              --                         .ch14_rxdata_i
			fastp_pcie_phy_mac_ch14_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch14_rxelecidle_i,          --                         .ch14_rxelecidle_i
			fastp_pcie_phy_mac_ch14_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch14_rxstandbystatus_i,     --                         .ch14_rxstandbystatus_i
			fastp_pcie_phy_mac_ch14_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch14_rxstatus_i,            --                         .ch14_rxstatus_i
			fastp_pcie_phy_mac_ch14_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch14_rxvalid_i,             --                         .ch14_rxvalid_i
			fastp_pcie_phy_mac_ch14_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch14_pclkchangeok_i,        --                         .ch14_pclkchangeok_i
			fastp_pcie_mac_phy_ch15_messagebus_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch15_messagebus_o,          -- fastp_pcie_mac_phy_ch15_.ch15_messagebus_o
			fastp_pcie_mac_phy_ch15_pclk_rate_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch15_pclk_rate_o,           --                         .ch15_pclk_rate_o
			fastp_pcie_mac_phy_ch15_powerdown_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch15_powerdown_o,           --                         .ch15_powerdown_o
			fastp_pcie_mac_phy_ch15_rate_o                => CONNECTED_TO_fastp_pcie_mac_phy_ch15_rate_o,                --                         .ch15_rate_o
			fastp_pcie_mac_phy_ch15_rxstandby_o           => CONNECTED_TO_fastp_pcie_mac_phy_ch15_rxstandby_o,           --                         .ch15_rxstandby_o
			fastp_pcie_mac_phy_ch15_rxwidth_o             => CONNECTED_TO_fastp_pcie_mac_phy_ch15_rxwidth_o,             --                         .ch15_rxwidth_o
			fastp_pcie_mac_phy_ch15_txdata_o              => CONNECTED_TO_fastp_pcie_mac_phy_ch15_txdata_o,              --                         .ch15_txdata_o
			fastp_pcie_mac_phy_ch15_txdatavalid_o         => CONNECTED_TO_fastp_pcie_mac_phy_ch15_txdatavalid_o,         --                         .ch15_txdatavalid_o
			fastp_pcie_mac_phy_ch15_txdetectrx_loopback_o => CONNECTED_TO_fastp_pcie_mac_phy_ch15_txdetectrx_loopback_o, --                         .ch15_txdetectrx_loopback_o
			fastp_pcie_mac_phy_ch15_txelecidle_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch15_txelecidle_o,          --                         .ch15_txelecidle_o
			fastp_pcie_mac_phy_ch15_width_o               => CONNECTED_TO_fastp_pcie_mac_phy_ch15_width_o,               --                         .ch15_width_o
			fastp_pcie_mac_phy_ch15_rxelecidle_disable_o  => CONNECTED_TO_fastp_pcie_mac_phy_ch15_rxelecidle_disable_o,  --                         .ch15_rxelecidle_disable_o
			fastp_pcie_mac_phy_ch15_txcmnmode_disable_o   => CONNECTED_TO_fastp_pcie_mac_phy_ch15_txcmnmode_disable_o,   --                         .ch15_txcmnmode_disable_o
			fastp_pcie_mac_phy_ch15_rxtermination_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch15_rxtermination_o,       --                         .ch15_rxtermination_o
			fastp_pcie_mac_phy_ch15_srisenable_o          => CONNECTED_TO_fastp_pcie_mac_phy_ch15_srisenable_o,          --                         .ch15_srisenable_o
			fastp_pcie_mac_phy_ch15_pclkchangeack_o       => CONNECTED_TO_fastp_pcie_mac_phy_ch15_pclkchangeack_o,       --                         .ch15_pclkchangeack_o
			fastp_pcie_phy_mac_ch15_pclkchangeok_i        => CONNECTED_TO_fastp_pcie_phy_mac_ch15_pclkchangeok_i,        -- fastp_pcie_phy_mac_ch15_.ch15_pclkchangeok_i
			fastp_pcie_phy_mac_ch15_messagebus_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch15_messagebus_i,          --                         .ch15_messagebus_i
			fastp_pcie_phy_mac_ch15_phystatus_i           => CONNECTED_TO_fastp_pcie_phy_mac_ch15_phystatus_i,           --                         .ch15_phystatus_i
			fastp_pcie_phy_mac_ch15_rxdata_i              => CONNECTED_TO_fastp_pcie_phy_mac_ch15_rxdata_i,              --                         .ch15_rxdata_i
			fastp_pcie_phy_mac_ch15_rxelecidle_i          => CONNECTED_TO_fastp_pcie_phy_mac_ch15_rxelecidle_i,          --                         .ch15_rxelecidle_i
			fastp_pcie_phy_mac_ch15_rxstandbystatus_i     => CONNECTED_TO_fastp_pcie_phy_mac_ch15_rxstandbystatus_i,     --                         .ch15_rxstandbystatus_i
			fastp_pcie_phy_mac_ch15_rxstatus_i            => CONNECTED_TO_fastp_pcie_phy_mac_ch15_rxstatus_i,            --                         .ch15_rxstatus_i
			fastp_pcie_phy_mac_ch15_rxvalid_i             => CONNECTED_TO_fastp_pcie_phy_mac_ch15_rxvalid_i,             --                         .ch15_rxvalid_i
			fastp_pcie_phy_mac_rx0_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx0_clk_i,                  --      fastp_pcie_phy_mac_.rx0_clk_i
			fastp_pcie_phy_mac_rx1_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx1_clk_i,                  --                         .rx1_clk_i
			fastp_pcie_phy_mac_rx2_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx2_clk_i,                  --                         .rx2_clk_i
			fastp_pcie_phy_mac_rx3_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx3_clk_i,                  --                         .rx3_clk_i
			fastp_pcie_phy_mac_rx4_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx4_clk_i,                  --                         .rx4_clk_i
			fastp_pcie_phy_mac_rx5_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx5_clk_i,                  --                         .rx5_clk_i
			fastp_pcie_phy_mac_rx6_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx6_clk_i,                  --                         .rx6_clk_i
			fastp_pcie_phy_mac_rx7_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx7_clk_i,                  --                         .rx7_clk_i
			fastp_pcie_phy_mac_rx8_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx8_clk_i,                  --                         .rx8_clk_i
			fastp_pcie_phy_mac_rx9_clk_i                  => CONNECTED_TO_fastp_pcie_phy_mac_rx9_clk_i,                  --                         .rx9_clk_i
			fastp_pcie_phy_mac_rx10_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx10_clk_i,                 --                         .rx10_clk_i
			fastp_pcie_phy_mac_rx11_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx11_clk_i,                 --                         .rx11_clk_i
			fastp_pcie_phy_mac_rx12_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx12_clk_i,                 --                         .rx12_clk_i
			fastp_pcie_phy_mac_rx13_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx13_clk_i,                 --                         .rx13_clk_i
			fastp_pcie_phy_mac_rx14_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx14_clk_i,                 --                         .rx14_clk_i
			fastp_pcie_phy_mac_rx15_clk_i                 => CONNECTED_TO_fastp_pcie_phy_mac_rx15_clk_i,                 --                         .rx15_clk_i
			pin_perst_n                                   => CONNECTED_TO_pin_perst_n,                                   --                pin_perst.reset_n
			p1_app_slow_reset_status_n                    => CONNECTED_TO_p1_app_slow_reset_status_n,                    --   p1_slow_reset_status_n.reset_n
			p1_link_up_o                                  => CONNECTED_TO_p1_link_up_o,                                  --            p1_hip_status.link_up
			p1_dl_up_o                                    => CONNECTED_TO_p1_dl_up_o,                                    --                         .dl_up
			p1_surprise_down_err_o                        => CONNECTED_TO_p1_surprise_down_err_o,                        --                         .surprise_down_err
			p1_dl_timer_update_o                          => CONNECTED_TO_p1_dl_timer_update_o,                          --                         .dl_timer_update
			p1_ltssm_state_delay_o                        => CONNECTED_TO_p1_ltssm_state_delay_o,                        --                         .ltssm_state_delay
			p1_ltssm_st_hipfifo_ovrflw_o                  => CONNECTED_TO_p1_ltssm_st_hipfifo_ovrflw_o,                  --                         .ltssm_st_hipfifo_ovrflw
			p1_app_xfer_pending_i                         => CONNECTED_TO_p1_app_xfer_pending_i,                         --            p1_power_mgnt.app_xfer_pending
			p2_app_slow_reset_status_n                    => CONNECTED_TO_p2_app_slow_reset_status_n,                    --   p2_slow_reset_status_n.reset_n
			p2_link_up_o                                  => CONNECTED_TO_p2_link_up_o,                                  --            p2_hip_status.link_up
			p2_dl_up_o                                    => CONNECTED_TO_p2_dl_up_o,                                    --                         .dl_up
			p2_surprise_down_err_o                        => CONNECTED_TO_p2_surprise_down_err_o,                        --                         .surprise_down_err
			p2_dl_timer_update_o                          => CONNECTED_TO_p2_dl_timer_update_o,                          --                         .dl_timer_update
			p2_ltssm_state_delay_o                        => CONNECTED_TO_p2_ltssm_state_delay_o,                        --                         .ltssm_state_delay
			p2_ltssm_st_hipfifo_ovrflw_o                  => CONNECTED_TO_p2_ltssm_st_hipfifo_ovrflw_o,                  --                         .ltssm_st_hipfifo_ovrflw
			p2_app_xfer_pending_i                         => CONNECTED_TO_p2_app_xfer_pending_i,                         --            p2_power_mgnt.app_xfer_pending
			p3_app_slow_reset_status_n                    => CONNECTED_TO_p3_app_slow_reset_status_n,                    --   p3_slow_reset_status_n.reset_n
			p3_link_up_o                                  => CONNECTED_TO_p3_link_up_o,                                  --            p3_hip_status.link_up
			p3_dl_up_o                                    => CONNECTED_TO_p3_dl_up_o,                                    --                         .dl_up
			p3_surprise_down_err_o                        => CONNECTED_TO_p3_surprise_down_err_o,                        --                         .surprise_down_err
			p3_dl_timer_update_o                          => CONNECTED_TO_p3_dl_timer_update_o,                          --                         .dl_timer_update
			p3_ltssm_state_delay_o                        => CONNECTED_TO_p3_ltssm_state_delay_o,                        --                         .ltssm_state_delay
			p3_ltssm_st_hipfifo_ovrflw_o                  => CONNECTED_TO_p3_ltssm_st_hipfifo_ovrflw_o,                  --                         .ltssm_st_hipfifo_ovrflw
			p3_app_xfer_pending_i                         => CONNECTED_TO_p3_app_xfer_pending_i,                         --            p3_power_mgnt.app_xfer_pending
			p1_bas_vfactive_i                             => CONNECTED_TO_p1_bas_vfactive_i,                             --           p1_bas_conduit.vfenable
			p1_bas_pfnum_i                                => CONNECTED_TO_p1_bas_pfnum_i,                                --                         .pfnum
			p1_bas_vfnum_i                                => CONNECTED_TO_p1_bas_vfnum_i,                                --                         .vfnum
			p1_bas_waitrequest_o                          => CONNECTED_TO_p1_bas_waitrequest_o,                          --             p1_bas_slave.waitrequest
			p1_bas_address_i                              => CONNECTED_TO_p1_bas_address_i,                              --                         .address
			p1_bas_byteenable_i                           => CONNECTED_TO_p1_bas_byteenable_i,                           --                         .byteenable
			p1_bas_read_i                                 => CONNECTED_TO_p1_bas_read_i,                                 --                         .read
			p1_bas_readdata_o                             => CONNECTED_TO_p1_bas_readdata_o,                             --                         .readdata
			p1_bas_readdatavalid_o                        => CONNECTED_TO_p1_bas_readdatavalid_o,                        --                         .readdatavalid
			p1_bas_write_i                                => CONNECTED_TO_p1_bas_write_i,                                --                         .write
			p1_bas_writedata_i                            => CONNECTED_TO_p1_bas_writedata_i,                            --                         .writedata
			p1_bas_burstcount_i                           => CONNECTED_TO_p1_bas_burstcount_i,                           --                         .burstcount
			p1_bas_response_o                             => CONNECTED_TO_p1_bas_response_o,                             --                         .response
			p1_bam_waitrequest_i                          => CONNECTED_TO_p1_bam_waitrequest_i,                          --            p1_bam_master.waitrequest
			p1_bam_address_o                              => CONNECTED_TO_p1_bam_address_o,                              --                         .address
			p1_bam_byteenable_o                           => CONNECTED_TO_p1_bam_byteenable_o,                           --                         .byteenable
			p1_bam_read_o                                 => CONNECTED_TO_p1_bam_read_o,                                 --                         .read
			p1_bam_readdata_i                             => CONNECTED_TO_p1_bam_readdata_i,                             --                         .readdata
			p1_bam_readdatavalid_i                        => CONNECTED_TO_p1_bam_readdatavalid_i,                        --                         .readdatavalid
			p1_bam_write_o                                => CONNECTED_TO_p1_bam_write_o,                                --                         .write
			p1_bam_writedata_o                            => CONNECTED_TO_p1_bam_writedata_o,                            --                         .writedata
			p1_bam_burstcount_o                           => CONNECTED_TO_p1_bam_burstcount_o,                           --                         .burstcount
			p2_bam_waitrequest_i                          => CONNECTED_TO_p2_bam_waitrequest_i,                          --            p2_bam_master.waitrequest
			p2_bam_address_o                              => CONNECTED_TO_p2_bam_address_o,                              --                         .address
			p2_bam_byteenable_o                           => CONNECTED_TO_p2_bam_byteenable_o,                           --                         .byteenable
			p2_bam_read_o                                 => CONNECTED_TO_p2_bam_read_o,                                 --                         .read
			p2_bam_readdata_i                             => CONNECTED_TO_p2_bam_readdata_i,                             --                         .readdata
			p2_bam_readdatavalid_i                        => CONNECTED_TO_p2_bam_readdatavalid_i,                        --                         .readdatavalid
			p2_bam_write_o                                => CONNECTED_TO_p2_bam_write_o,                                --                         .write
			p2_bam_writedata_o                            => CONNECTED_TO_p2_bam_writedata_o,                            --                         .writedata
			p2_bam_burstcount_o                           => CONNECTED_TO_p2_bam_burstcount_o,                           --                         .burstcount
			p3_bam_waitrequest_i                          => CONNECTED_TO_p3_bam_waitrequest_i,                          --            p3_bam_master.waitrequest
			p3_bam_address_o                              => CONNECTED_TO_p3_bam_address_o,                              --                         .address
			p3_bam_byteenable_o                           => CONNECTED_TO_p3_bam_byteenable_o,                           --                         .byteenable
			p3_bam_read_o                                 => CONNECTED_TO_p3_bam_read_o,                                 --                         .read
			p3_bam_readdata_i                             => CONNECTED_TO_p3_bam_readdata_i,                             --                         .readdata
			p3_bam_readdatavalid_i                        => CONNECTED_TO_p3_bam_readdatavalid_i,                        --                         .readdatavalid
			p3_bam_write_o                                => CONNECTED_TO_p3_bam_write_o,                                --                         .write
			p3_bam_writedata_o                            => CONNECTED_TO_p3_bam_writedata_o,                            --                         .writedata
			p3_bam_burstcount_o                           => CONNECTED_TO_p3_bam_burstcount_o                            --                         .burstcount
		);

