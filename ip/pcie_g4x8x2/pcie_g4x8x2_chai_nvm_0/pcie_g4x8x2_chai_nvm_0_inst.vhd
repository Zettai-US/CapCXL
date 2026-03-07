	component pcie_g4x8x2_chai_nvm_0 is
		generic (
			NTC_DMA_AW  : integer := 32;
			NTC_DMA_BW  : integer := 32;
			NTC_DMA_CW  : integer := 5;
			NTC_DMA_DW  : integer := 256;
			NTC_MMIO_AW : integer := 64;
			NTC_MMIO_BW : integer := 4;
			NTC_MMIO_CW : integer := 1;
			NTC_MMIO_DW : integer := 32
		);
		port (
			cfg_avmm_address           : in  std_logic_vector(15 downto 0)                        := (others => 'X'); -- address
			cfg_avmm_write             : in  std_logic                                            := 'X';             -- write
			cfg_avmm_read              : in  std_logic                                            := 'X';             -- read
			cfg_avmm_writedata         : in  std_logic_vector(31 downto 0)                        := (others => 'X'); -- writedata
			cfg_avmm_byteenable        : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- byteenable
			cfg_avmm_waitrequest       : out std_logic;                                                               -- waitrequest
			cfg_avmm_readdata          : out std_logic_vector(31 downto 0);                                           -- readdata
			cfg_avmm_readdatavalid     : out std_logic;                                                               -- readdatavalid
			m2b_avmm_address           : in  std_logic_vector(13 downto 0)                        := (others => 'X'); -- address
			m2b_avmm_write             : in  std_logic                                            := 'X';             -- write
			m2b_avmm_read              : in  std_logic                                            := 'X';             -- read
			m2b_avmm_writedata         : in  std_logic_vector(31 downto 0)                        := (others => 'X'); -- writedata
			m2b_avmm_byteenable        : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- byteenable
			m2b_avmm_waitrequest       : out std_logic;                                                               -- waitrequest
			m2b_avmm_readdata          : out std_logic_vector(31 downto 0);                                           -- readdata
			m2b_avmm_readdatavalid     : out std_logic;                                                               -- readdatavalid
			ssdinit_avmm_address       : in  std_logic_vector((((NTC_DMA_AW-1)-0)+1)-1 downto 0)  := (others => 'X'); -- address
			ssdinit_avmm_write         : in  std_logic                                            := 'X';             -- write
			ssdinit_avmm_read          : in  std_logic                                            := 'X';             -- read
			ssdinit_avmm_writedata     : in  std_logic_vector((((NTC_DMA_DW-1)-0)+1)-1 downto 0)  := (others => 'X'); -- writedata
			ssdinit_avmm_byteenable    : in  std_logic_vector((((NTC_DMA_BW-1)-0)+1)-1 downto 0)  := (others => 'X'); -- byteenable
			ssdinit_avmm_burstcount    : in  std_logic_vector((((NTC_DMA_CW-1)-0)+1)-1 downto 0)  := (others => 'X'); -- burstcount
			ssdinit_avmm_waitrequest   : out std_logic;                                                               -- waitrequest
			ssdinit_avmm_readdata      : out std_logic_vector((((NTC_DMA_DW-1)-0)+1)-1 downto 0);                     -- readdata
			ssdinit_avmm_readdatavalid : out std_logic;                                                               -- readdatavalid
			mcdat_waitrequest          : out std_logic;                                                               -- waitrequest
			mcdat_readdata             : out std_logic_vector(511 downto 0);                                          -- readdata
			mcdat_readdatavalid        : out std_logic;                                                               -- readdatavalid
			mcdat_writedata            : in  std_logic_vector(511 downto 0)                       := (others => 'X'); -- writedata
			mcdat_address              : in  std_logic_vector(25 downto 0)                        := (others => 'X'); -- address
			mcdat_byteenable           : in  std_logic_vector(63 downto 0)                        := (others => 'X'); -- byteenable
			mcdat_read                 : in  std_logic                                            := 'X';             -- read
			mcdat_write                : in  std_logic                                            := 'X';             -- write
			csr_clk                    : in  std_logic                                            := 'X';             -- clk
			core_clk_250m              : in  std_logic                                            := 'X';             -- clk
			core_clk_200m              : in  std_logic                                            := 'X';             -- clk
			ntcinit_avmm_address       : out std_logic_vector(63 downto 0);                                           -- address
			ntcinit_avmm_write         : out std_logic;                                                               -- write
			ntcinit_avmm_read          : out std_logic;                                                               -- read
			ntcinit_avmm_writedata     : out std_logic_vector(31 downto 0);                                           -- writedata
			ntcinit_avmm_byteenable    : out std_logic_vector((((NTC_MMIO_BW-1)-0)+1)-1 downto 0);                    -- byteenable
			ntcinit_avmm_burstcount    : out std_logic_vector((((NTC_MMIO_CW-1)-0)+1)-1 downto 0);                    -- burstcount
			ntcinit_avmm_waitrequest   : in  std_logic                                            := 'X';             -- waitrequest
			ntcinit_avmm_readdata      : in  std_logic_vector(31 downto 0)                        := (others => 'X'); -- readdata
			ntcinit_avmm_readdatavalid : in  std_logic                                            := 'X';             -- readdatavalid
			aximm_awvalid              : in  std_logic                                            := 'X';             -- awvalid
			aximm_awid                 : in  std_logic_vector(7 downto 0)                         := (others => 'X'); -- awid
			aximm_awaddr               : in  std_logic_vector(30 downto 0)                        := (others => 'X'); -- awaddr
			aximm_awlen                : in  std_logic_vector(7 downto 0)                         := (others => 'X'); -- awlen
			aximm_awregion             : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- awregion
			aximm_awuser               : in  std_logic                                            := 'X';             -- awuser
			aximm_awsize               : in  std_logic_vector(2 downto 0)                         := (others => 'X'); -- awsize
			aximm_awburst              : in  std_logic_vector(1 downto 0)                         := (others => 'X'); -- awburst
			aximm_awprot               : in  std_logic_vector(2 downto 0)                         := (others => 'X'); -- awprot
			aximm_awqos                : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- awqos
			aximm_awcache              : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- awcache
			aximm_awlock               : in  std_logic                                            := 'X';             -- awlock
			aximm_awready              : out std_logic;                                                               -- awready
			aximm_wvalid               : in  std_logic                                            := 'X';             -- wvalid
			aximm_wdata                : in  std_logic_vector(511 downto 0)                       := (others => 'X'); -- wdata
			aximm_wstrb                : in  std_logic_vector(63 downto 0)                        := (others => 'X'); -- wstrb
			aximm_wlast                : in  std_logic                                            := 'X';             -- wlast
			aximm_wuser                : in  std_logic                                            := 'X';             -- wuser
			aximm_wready               : out std_logic;                                                               -- wready
			aximm_bvalid               : out std_logic;                                                               -- bvalid
			aximm_bid                  : out std_logic_vector(7 downto 0);                                            -- bid
			aximm_buser                : out std_logic;                                                               -- buser
			aximm_bresp                : out std_logic_vector(1 downto 0);                                            -- bresp
			aximm_bready               : in  std_logic                                            := 'X';             -- bready
			aximm_arvalid              : in  std_logic                                            := 'X';             -- arvalid
			aximm_arid                 : in  std_logic_vector(7 downto 0)                         := (others => 'X'); -- arid
			aximm_araddr               : in  std_logic_vector(30 downto 0)                        := (others => 'X'); -- araddr
			aximm_arlen                : in  std_logic_vector(7 downto 0)                         := (others => 'X'); -- arlen
			aximm_arregion             : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- arregion
			aximm_aruser               : in  std_logic                                            := 'X';             -- aruser
			aximm_arsize               : in  std_logic_vector(2 downto 0)                         := (others => 'X'); -- arsize
			aximm_arburst              : in  std_logic_vector(1 downto 0)                         := (others => 'X'); -- arburst
			aximm_arprot               : in  std_logic_vector(2 downto 0)                         := (others => 'X'); -- arprot
			aximm_arqos                : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- arqos
			aximm_arcache              : in  std_logic_vector(3 downto 0)                         := (others => 'X'); -- arcache
			aximm_arlock               : in  std_logic                                            := 'X';             -- arlock
			aximm_arready              : out std_logic;                                                               -- arready
			aximm_rvalid               : out std_logic;                                                               -- rvalid
			aximm_rlast                : out std_logic;                                                               -- rlast
			aximm_rid                  : out std_logic_vector(7 downto 0);                                            -- rid
			aximm_rdata                : out std_logic_vector(511 downto 0);                                          -- rdata
			aximm_ruser                : out std_logic;                                                               -- ruser
			aximm_rresp                : out std_logic_vector(1 downto 0);                                            -- rresp
			aximm_rready               : in  std_logic                                            := 'X';             -- rready
			cxl_clk                    : in  std_logic                                            := 'X';             -- clk
			cxl_rst_n                  : in  std_logic                                            := 'X';             -- reset_n
			csr_rst_n                  : in  std_logic                                            := 'X';             -- reset_n
			core_200m_rst_n            : in  std_logic                                            := 'X';             -- reset_n
			core_250m_rst_n            : in  std_logic                                            := 'X'              -- reset_n
		);
	end component pcie_g4x8x2_chai_nvm_0;

	u0 : component pcie_g4x8x2_chai_nvm_0
		generic map (
			NTC_DMA_AW  => INTEGER_VALUE_FOR_NTC_DMA_AW,
			NTC_DMA_BW  => INTEGER_VALUE_FOR_NTC_DMA_BW,
			NTC_DMA_CW  => INTEGER_VALUE_FOR_NTC_DMA_CW,
			NTC_DMA_DW  => INTEGER_VALUE_FOR_NTC_DMA_DW,
			NTC_MMIO_AW => INTEGER_VALUE_FOR_NTC_MMIO_AW,
			NTC_MMIO_BW => INTEGER_VALUE_FOR_NTC_MMIO_BW,
			NTC_MMIO_CW => INTEGER_VALUE_FOR_NTC_MMIO_CW,
			NTC_MMIO_DW => INTEGER_VALUE_FOR_NTC_MMIO_DW
		)
		port map (
			cfg_avmm_address           => CONNECTED_TO_cfg_avmm_address,           --          cfg_avmm.address
			cfg_avmm_write             => CONNECTED_TO_cfg_avmm_write,             --                  .write
			cfg_avmm_read              => CONNECTED_TO_cfg_avmm_read,              --                  .read
			cfg_avmm_writedata         => CONNECTED_TO_cfg_avmm_writedata,         --                  .writedata
			cfg_avmm_byteenable        => CONNECTED_TO_cfg_avmm_byteenable,        --                  .byteenable
			cfg_avmm_waitrequest       => CONNECTED_TO_cfg_avmm_waitrequest,       --                  .waitrequest
			cfg_avmm_readdata          => CONNECTED_TO_cfg_avmm_readdata,          --                  .readdata
			cfg_avmm_readdatavalid     => CONNECTED_TO_cfg_avmm_readdatavalid,     --                  .readdatavalid
			m2b_avmm_address           => CONNECTED_TO_m2b_avmm_address,           --          m2b_avmm.address
			m2b_avmm_write             => CONNECTED_TO_m2b_avmm_write,             --                  .write
			m2b_avmm_read              => CONNECTED_TO_m2b_avmm_read,              --                  .read
			m2b_avmm_writedata         => CONNECTED_TO_m2b_avmm_writedata,         --                  .writedata
			m2b_avmm_byteenable        => CONNECTED_TO_m2b_avmm_byteenable,        --                  .byteenable
			m2b_avmm_waitrequest       => CONNECTED_TO_m2b_avmm_waitrequest,       --                  .waitrequest
			m2b_avmm_readdata          => CONNECTED_TO_m2b_avmm_readdata,          --                  .readdata
			m2b_avmm_readdatavalid     => CONNECTED_TO_m2b_avmm_readdatavalid,     --                  .readdatavalid
			ssdinit_avmm_address       => CONNECTED_TO_ssdinit_avmm_address,       --      ssdinit_avmm.address
			ssdinit_avmm_write         => CONNECTED_TO_ssdinit_avmm_write,         --                  .write
			ssdinit_avmm_read          => CONNECTED_TO_ssdinit_avmm_read,          --                  .read
			ssdinit_avmm_writedata     => CONNECTED_TO_ssdinit_avmm_writedata,     --                  .writedata
			ssdinit_avmm_byteenable    => CONNECTED_TO_ssdinit_avmm_byteenable,    --                  .byteenable
			ssdinit_avmm_burstcount    => CONNECTED_TO_ssdinit_avmm_burstcount,    --                  .burstcount
			ssdinit_avmm_waitrequest   => CONNECTED_TO_ssdinit_avmm_waitrequest,   --                  .waitrequest
			ssdinit_avmm_readdata      => CONNECTED_TO_ssdinit_avmm_readdata,      --                  .readdata
			ssdinit_avmm_readdatavalid => CONNECTED_TO_ssdinit_avmm_readdatavalid, --                  .readdatavalid
			mcdat_waitrequest          => CONNECTED_TO_mcdat_waitrequest,          --             mcdat.waitrequest
			mcdat_readdata             => CONNECTED_TO_mcdat_readdata,             --                  .readdata
			mcdat_readdatavalid        => CONNECTED_TO_mcdat_readdatavalid,        --                  .readdatavalid
			mcdat_writedata            => CONNECTED_TO_mcdat_writedata,            --                  .writedata
			mcdat_address              => CONNECTED_TO_mcdat_address,              --                  .address
			mcdat_byteenable           => CONNECTED_TO_mcdat_byteenable,           --                  .byteenable
			mcdat_read                 => CONNECTED_TO_mcdat_read,                 --                  .read
			mcdat_write                => CONNECTED_TO_mcdat_write,                --                  .write
			csr_clk                    => CONNECTED_TO_csr_clk,                    --         clock_csr.clk
			core_clk_250m              => CONNECTED_TO_core_clk_250m,              --        clock_pcie.clk
			core_clk_200m              => CONNECTED_TO_core_clk_200m,              --          clock_mc.clk
			ntcinit_avmm_address       => CONNECTED_TO_ntcinit_avmm_address,       --           ntcinit.address
			ntcinit_avmm_write         => CONNECTED_TO_ntcinit_avmm_write,         --                  .write
			ntcinit_avmm_read          => CONNECTED_TO_ntcinit_avmm_read,          --                  .read
			ntcinit_avmm_writedata     => CONNECTED_TO_ntcinit_avmm_writedata,     --                  .writedata
			ntcinit_avmm_byteenable    => CONNECTED_TO_ntcinit_avmm_byteenable,    --                  .byteenable
			ntcinit_avmm_burstcount    => CONNECTED_TO_ntcinit_avmm_burstcount,    --                  .burstcount
			ntcinit_avmm_waitrequest   => CONNECTED_TO_ntcinit_avmm_waitrequest,   --                  .waitrequest
			ntcinit_avmm_readdata      => CONNECTED_TO_ntcinit_avmm_readdata,      --                  .readdata
			ntcinit_avmm_readdatavalid => CONNECTED_TO_ntcinit_avmm_readdatavalid, --                  .readdatavalid
			aximm_awvalid              => CONNECTED_TO_aximm_awvalid,              -- altera_axi4_slave.awvalid
			aximm_awid                 => CONNECTED_TO_aximm_awid,                 --                  .awid
			aximm_awaddr               => CONNECTED_TO_aximm_awaddr,               --                  .awaddr
			aximm_awlen                => CONNECTED_TO_aximm_awlen,                --                  .awlen
			aximm_awregion             => CONNECTED_TO_aximm_awregion,             --                  .awregion
			aximm_awuser               => CONNECTED_TO_aximm_awuser,               --                  .awuser
			aximm_awsize               => CONNECTED_TO_aximm_awsize,               --                  .awsize
			aximm_awburst              => CONNECTED_TO_aximm_awburst,              --                  .awburst
			aximm_awprot               => CONNECTED_TO_aximm_awprot,               --                  .awprot
			aximm_awqos                => CONNECTED_TO_aximm_awqos,                --                  .awqos
			aximm_awcache              => CONNECTED_TO_aximm_awcache,              --                  .awcache
			aximm_awlock               => CONNECTED_TO_aximm_awlock,               --                  .awlock
			aximm_awready              => CONNECTED_TO_aximm_awready,              --                  .awready
			aximm_wvalid               => CONNECTED_TO_aximm_wvalid,               --                  .wvalid
			aximm_wdata                => CONNECTED_TO_aximm_wdata,                --                  .wdata
			aximm_wstrb                => CONNECTED_TO_aximm_wstrb,                --                  .wstrb
			aximm_wlast                => CONNECTED_TO_aximm_wlast,                --                  .wlast
			aximm_wuser                => CONNECTED_TO_aximm_wuser,                --                  .wuser
			aximm_wready               => CONNECTED_TO_aximm_wready,               --                  .wready
			aximm_bvalid               => CONNECTED_TO_aximm_bvalid,               --                  .bvalid
			aximm_bid                  => CONNECTED_TO_aximm_bid,                  --                  .bid
			aximm_buser                => CONNECTED_TO_aximm_buser,                --                  .buser
			aximm_bresp                => CONNECTED_TO_aximm_bresp,                --                  .bresp
			aximm_bready               => CONNECTED_TO_aximm_bready,               --                  .bready
			aximm_arvalid              => CONNECTED_TO_aximm_arvalid,              --                  .arvalid
			aximm_arid                 => CONNECTED_TO_aximm_arid,                 --                  .arid
			aximm_araddr               => CONNECTED_TO_aximm_araddr,               --                  .araddr
			aximm_arlen                => CONNECTED_TO_aximm_arlen,                --                  .arlen
			aximm_arregion             => CONNECTED_TO_aximm_arregion,             --                  .arregion
			aximm_aruser               => CONNECTED_TO_aximm_aruser,               --                  .aruser
			aximm_arsize               => CONNECTED_TO_aximm_arsize,               --                  .arsize
			aximm_arburst              => CONNECTED_TO_aximm_arburst,              --                  .arburst
			aximm_arprot               => CONNECTED_TO_aximm_arprot,               --                  .arprot
			aximm_arqos                => CONNECTED_TO_aximm_arqos,                --                  .arqos
			aximm_arcache              => CONNECTED_TO_aximm_arcache,              --                  .arcache
			aximm_arlock               => CONNECTED_TO_aximm_arlock,               --                  .arlock
			aximm_arready              => CONNECTED_TO_aximm_arready,              --                  .arready
			aximm_rvalid               => CONNECTED_TO_aximm_rvalid,               --                  .rvalid
			aximm_rlast                => CONNECTED_TO_aximm_rlast,                --                  .rlast
			aximm_rid                  => CONNECTED_TO_aximm_rid,                  --                  .rid
			aximm_rdata                => CONNECTED_TO_aximm_rdata,                --                  .rdata
			aximm_ruser                => CONNECTED_TO_aximm_ruser,                --                  .ruser
			aximm_rresp                => CONNECTED_TO_aximm_rresp,                --                  .rresp
			aximm_rready               => CONNECTED_TO_aximm_rready,               --                  .rready
			cxl_clk                    => CONNECTED_TO_cxl_clk,                    --         clock_cxl.clk
			cxl_rst_n                  => CONNECTED_TO_cxl_rst_n,                  --         reset_cxl.reset_n
			csr_rst_n                  => CONNECTED_TO_csr_rst_n,                  --         reset_csr.reset_n
			core_200m_rst_n            => CONNECTED_TO_core_200m_rst_n,            --          reset_mc.reset_n
			core_250m_rst_n            => CONNECTED_TO_core_250m_rst_n             --        reset_pcie.reset_n
		);

