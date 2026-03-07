	component pcie_g4x8x2_pcie_bam_interpreter_1 is
		port (
			clk_i               : in  std_logic                      := 'X';             -- clk
			reset_i             : in  std_logic                      := 'X';             -- reset
			bam_read_i          : in  std_logic                      := 'X';             -- read
			bam_write_i         : in  std_logic                      := 'X';             -- write
			bam_address_i       : in  std_logic_vector(39 downto 0)  := (others => 'X'); -- address
			bam_burstcount_i    : in  std_logic_vector(3 downto 0)   := (others => 'X'); -- burstcount
			bam_byteenable_i    : in  std_logic_vector(31 downto 0)  := (others => 'X'); -- byteenable
			bam_writedata_i     : in  std_logic_vector(255 downto 0) := (others => 'X'); -- writedata
			bam_waitrequest_o   : out std_logic;                                         -- waitrequest
			bam_readdata_o      : out std_logic_vector(255 downto 0);                    -- readdata
			bam_readdatavalid_o : out std_logic;                                         -- readdatavalid
			bam_response_o      : out std_logic_vector(1 downto 0);                      -- response
			bam_vfactive_o      : out std_logic;                                         -- vfenable
			bam_pfnum_o         : out std_logic;                                         -- pfnum
			bam_vfnum_o         : out std_logic;                                         -- vfnum
			bam_read_o          : out std_logic;                                         -- read
			bam_write_o         : out std_logic;                                         -- write
			bam_address_o       : out std_logic_vector(33 downto 0);                     -- address
			bam_burstcount_o    : out std_logic_vector(3 downto 0);                      -- burstcount
			bam_byteenable_o    : out std_logic_vector(31 downto 0);                     -- byteenable
			bam_writedata_o     : out std_logic_vector(255 downto 0);                    -- writedata
			bam_waitrequest_i   : in  std_logic                      := 'X';             -- waitrequest
			bam_readdata_i      : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			bam_readdatavalid_i : in  std_logic                      := 'X';             -- readdatavalid
			bas_read_i          : in  std_logic                      := 'X';             -- read
			bas_write_i         : in  std_logic                      := 'X';             -- write
			bas_address_i       : in  std_logic_vector(63 downto 0)  := (others => 'X'); -- address
			bas_burstcount_i    : in  std_logic_vector(3 downto 0)   := (others => 'X'); -- burstcount
			bas_byteenable_i    : in  std_logic_vector(31 downto 0)  := (others => 'X'); -- byteenable
			bas_writedata_i     : in  std_logic_vector(255 downto 0) := (others => 'X'); -- writedata
			bas_waitrequest_o   : out std_logic;                                         -- waitrequest
			bas_readdata_o      : out std_logic_vector(255 downto 0);                    -- readdata
			bas_readdatavalid_o : out std_logic;                                         -- readdatavalid
			bas_response_o      : out std_logic_vector(1 downto 0);                      -- response
			bas_vfactive_o      : out std_logic;                                         -- vfenable
			bas_pfnum_o         : out std_logic_vector(2 downto 0);                      -- pfnum
			bas_vfnum_o         : out std_logic_vector(10 downto 0);                     -- vfnum
			bas_read_o          : out std_logic;                                         -- read
			bas_write_o         : out std_logic;                                         -- write
			bas_address_o       : out std_logic_vector(63 downto 0);                     -- address
			bas_burstcount_o    : out std_logic_vector(3 downto 0);                      -- burstcount
			bas_byteenable_o    : out std_logic_vector(31 downto 0);                     -- byteenable
			bas_writedata_o     : out std_logic_vector(255 downto 0);                    -- writedata
			bas_waitrequest_i   : in  std_logic                      := 'X';             -- waitrequest
			bas_readdata_i      : in  std_logic_vector(255 downto 0) := (others => 'X'); -- readdata
			bas_readdatavalid_i : in  std_logic                      := 'X'              -- readdatavalid
		);
	end component pcie_g4x8x2_pcie_bam_interpreter_1;

	u0 : component pcie_g4x8x2_pcie_bam_interpreter_1
		port map (
			clk_i               => CONNECTED_TO_clk_i,               --            clock.clk
			reset_i             => CONNECTED_TO_reset_i,             --            reset.reset
			bam_read_i          => CONNECTED_TO_bam_read_i,          --   AVMM_BAM_Slave.read
			bam_write_i         => CONNECTED_TO_bam_write_i,         --                 .write
			bam_address_i       => CONNECTED_TO_bam_address_i,       --                 .address
			bam_burstcount_i    => CONNECTED_TO_bam_burstcount_i,    --                 .burstcount
			bam_byteenable_i    => CONNECTED_TO_bam_byteenable_i,    --                 .byteenable
			bam_writedata_i     => CONNECTED_TO_bam_writedata_i,     --                 .writedata
			bam_waitrequest_o   => CONNECTED_TO_bam_waitrequest_o,   --                 .waitrequest
			bam_readdata_o      => CONNECTED_TO_bam_readdata_o,      --                 .readdata
			bam_readdatavalid_o => CONNECTED_TO_bam_readdatavalid_o, --                 .readdatavalid
			bam_response_o      => CONNECTED_TO_bam_response_o,      --                 .response
			bam_vfactive_o      => CONNECTED_TO_bam_vfactive_o,      -- AVMM_BAM_Conduit.vfenable
			bam_pfnum_o         => CONNECTED_TO_bam_pfnum_o,         --                 .pfnum
			bam_vfnum_o         => CONNECTED_TO_bam_vfnum_o,         --                 .vfnum
			bam_read_o          => CONNECTED_TO_bam_read_o,          --  AVMM_BAM_Master.read
			bam_write_o         => CONNECTED_TO_bam_write_o,         --                 .write
			bam_address_o       => CONNECTED_TO_bam_address_o,       --                 .address
			bam_burstcount_o    => CONNECTED_TO_bam_burstcount_o,    --                 .burstcount
			bam_byteenable_o    => CONNECTED_TO_bam_byteenable_o,    --                 .byteenable
			bam_writedata_o     => CONNECTED_TO_bam_writedata_o,     --                 .writedata
			bam_waitrequest_i   => CONNECTED_TO_bam_waitrequest_i,   --                 .waitrequest
			bam_readdata_i      => CONNECTED_TO_bam_readdata_i,      --                 .readdata
			bam_readdatavalid_i => CONNECTED_TO_bam_readdatavalid_i, --                 .readdatavalid
			bas_read_i          => CONNECTED_TO_bas_read_i,          --   AVMM_BAS_Slave.read
			bas_write_i         => CONNECTED_TO_bas_write_i,         --                 .write
			bas_address_i       => CONNECTED_TO_bas_address_i,       --                 .address
			bas_burstcount_i    => CONNECTED_TO_bas_burstcount_i,    --                 .burstcount
			bas_byteenable_i    => CONNECTED_TO_bas_byteenable_i,    --                 .byteenable
			bas_writedata_i     => CONNECTED_TO_bas_writedata_i,     --                 .writedata
			bas_waitrequest_o   => CONNECTED_TO_bas_waitrequest_o,   --                 .waitrequest
			bas_readdata_o      => CONNECTED_TO_bas_readdata_o,      --                 .readdata
			bas_readdatavalid_o => CONNECTED_TO_bas_readdatavalid_o, --                 .readdatavalid
			bas_response_o      => CONNECTED_TO_bas_response_o,      --                 .response
			bas_vfactive_o      => CONNECTED_TO_bas_vfactive_o,      -- AVMM_BAS_Conduit.vfenable
			bas_pfnum_o         => CONNECTED_TO_bas_pfnum_o,         --                 .pfnum
			bas_vfnum_o         => CONNECTED_TO_bas_vfnum_o,         --                 .vfnum
			bas_read_o          => CONNECTED_TO_bas_read_o,          --  AVMM_BAS_Master.read
			bas_write_o         => CONNECTED_TO_bas_write_o,         --                 .write
			bas_address_o       => CONNECTED_TO_bas_address_o,       --                 .address
			bas_burstcount_o    => CONNECTED_TO_bas_burstcount_o,    --                 .burstcount
			bas_byteenable_o    => CONNECTED_TO_bas_byteenable_o,    --                 .byteenable
			bas_writedata_o     => CONNECTED_TO_bas_writedata_o,     --                 .writedata
			bas_waitrequest_i   => CONNECTED_TO_bas_waitrequest_i,   --                 .waitrequest
			bas_readdata_i      => CONNECTED_TO_bas_readdata_i,      --                 .readdata
			bas_readdatavalid_i => CONNECTED_TO_bas_readdatavalid_i  --                 .readdatavalid
		);

