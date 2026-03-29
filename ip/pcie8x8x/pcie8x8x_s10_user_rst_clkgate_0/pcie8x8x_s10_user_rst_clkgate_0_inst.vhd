	component pcie8x8x_s10_user_rst_clkgate_0 is
		port (
			ninit_done : out std_logic   -- reset
		);
	end component pcie8x8x_s10_user_rst_clkgate_0;

	u0 : component pcie8x8x_s10_user_rst_clkgate_0
		port map (
			ninit_done => CONNECTED_TO_ninit_done  -- ninit_done.reset
		);

