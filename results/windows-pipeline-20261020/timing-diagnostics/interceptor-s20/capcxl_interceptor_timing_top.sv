// Registered timing shell for the full interceptor and SAT in board mode.
// No R-Tile, backend, or board I/O. Every internal path remains timed.
module capcxl_interceptor_timing_top
  import capcxl_pkg::*;
#(
  parameter int AXI_ADDR_WIDTH = 52,
  parameter int AXI_ID_WIDTH   = 8,
  parameter int AXI_LEN_WIDTH  = 10,
  parameter int AXI_DATA_WIDTH = 512,
  parameter int AXI_STRB_WIDTH = 64,
  // mc_top samples one cache line with AW and W together, not general AXI.
  parameter bit MC_SINGLE_BEAT = 1'b1
)(
  input  logic                          clk,
  input  logic                          rst_n,

  input logic memory_pause, memory_hdm_enable,
  input logic [63:0] memory_base, memory_size,
  input logic [255:0] memory_cap,
  output logic memory_idle,

  // --- CXL IP side (ip2hdm_aximm1) - master interface ---
  // Write address channel
  input  logic                          ip_awvalid,
  input  logic [AXI_ID_WIDTH-1:0]      ip_awid,
  input  logic [AXI_ADDR_WIDTH-1:0]    ip_awaddr,
  input  logic [AXI_LEN_WIDTH-1:0]     ip_awlen,
  input  logic [3:0]                    ip_awregion,
  input  logic                          ip_awuser,
  input  logic [2:0]                    ip_awsize,
  input  logic [1:0]                    ip_awburst,
  input  logic [2:0]                    ip_awprot,
  input  logic [3:0]                    ip_awqos,
  input  logic [3:0]                    ip_awcache,
  input  logic [1:0]                    ip_awlock,
  output logic                          ip_awready,

  // Write data channel (pass-through)
  input  logic                          ip_wvalid,
  input  logic [AXI_DATA_WIDTH-1:0]    ip_wdata,
  input  logic [AXI_STRB_WIDTH-1:0]    ip_wstrb,
  input  logic                          ip_wlast,
  input  logic                          ip_wuser,
  output logic                          ip_wready,

  // Write response channel
  output logic                          ip_bvalid,
  output logic [AXI_ID_WIDTH-1:0]      ip_bid,
  output logic                          ip_buser,
  output logic [1:0]                    ip_bresp,
  input  logic                          ip_bready,

  // Read address channel
  input  logic                          ip_arvalid,
  input  logic [AXI_ID_WIDTH-1:0]      ip_arid,
  input  logic [AXI_ADDR_WIDTH-1:0]    ip_araddr,
  input  logic [AXI_LEN_WIDTH-1:0]     ip_arlen,
  input  logic [3:0]                    ip_arregion,
  input  logic                          ip_aruser,
  input  logic [2:0]                    ip_arsize,
  input  logic [1:0]                    ip_arburst,
  input  logic [2:0]                    ip_arprot,
  input  logic [3:0]                    ip_arqos,
  input  logic [3:0]                    ip_arcache,
  input  logic [1:0]                    ip_arlock,
  output logic                          ip_arready,

  // Read response channel
  output logic                          ip_rvalid,
  output logic                          ip_rlast,
  output logic [AXI_ID_WIDTH-1:0]      ip_rid,
  output logic [AXI_DATA_WIDTH-1:0]    ip_rdata,
  output logic                          ip_ruser,
  output logic [1:0]                    ip_rresp,
  input  logic                          ip_rready,

  // --- DDR/mc_top side - slave interface ---
  output logic                          mc_awvalid,
  output logic [AXI_ID_WIDTH-1:0]      mc_awid,
  output logic [AXI_ADDR_WIDTH-1:0]    mc_awaddr,
  output logic [AXI_LEN_WIDTH-1:0]     mc_awlen,
  output logic [3:0]                    mc_awregion,
  output logic                          mc_awuser,
  output logic [2:0]                    mc_awsize,
  output logic [1:0]                    mc_awburst,
  output logic [2:0]                    mc_awprot,
  output logic [3:0]                    mc_awqos,
  output logic [3:0]                    mc_awcache,
  output logic [1:0]                    mc_awlock,
  input  logic                          mc_awready,

  output logic                          mc_wvalid,
  output logic [AXI_DATA_WIDTH-1:0]    mc_wdata,
  output logic [AXI_STRB_WIDTH-1:0]    mc_wstrb,
  output logic                          mc_wlast,
  output logic                          mc_wuser,
  input  logic                          mc_wready,

  input  logic                          mc_bvalid,
  input  logic [AXI_ID_WIDTH-1:0]      mc_bid,
  input  logic                          mc_buser,
  input  logic [1:0]                    mc_bresp,
  output logic                          mc_bready,

  output logic                          mc_arvalid,
  output logic [AXI_ID_WIDTH-1:0]      mc_arid,
  output logic [AXI_ADDR_WIDTH-1:0]    mc_araddr,
  output logic [AXI_LEN_WIDTH-1:0]     mc_arlen,
  output logic [3:0]                    mc_arregion,
  output logic                          mc_aruser,
  output logic [2:0]                    mc_arsize,
  output logic [1:0]                    mc_arburst,
  output logic [2:0]                    mc_arprot,
  output logic [3:0]                    mc_arqos,
  output logic [3:0]                    mc_arcache,
  output logic [1:0]                    mc_arlock,
  input  logic                          mc_arready,

  input  logic                          mc_rvalid,
  input  logic                          mc_rlast,
  input  logic [AXI_ID_WIDTH-1:0]      mc_rid,
  input  logic [AXI_DATA_WIDTH-1:0]    mc_rdata,
  input  logic                          mc_ruser,
  input  logic [1:0]                    mc_rresp,
  output logic                          mc_rready,

  // --- Host ID input (from CXL IP configuration) ---
  input  logic [15:0]                   host_id,

  // --- SAT MMIO configuration interface ---
  input  logic [15:0]                   sat_cfg_address,
  input  logic                          sat_cfg_read,
  input  logic                          sat_cfg_write,
  input  logic [63:0]                   sat_cfg_writedata,
  output logic [63:0]                   sat_cfg_readdata,
  output logic                          sat_cfg_readdatavalid,
  output logic                          sat_cfg_waitrequest,

  // --- Violation output ---
  output logic                          violation_irq
);
  logic memory_pause_q, memory_hdm_enable_q, memory_idle_d;
  logic [63:0] memory_base_q, memory_size_q;
  logic [255:0] memory_cap_q;
  always_ff @(posedge clk) begin
    memory_pause_q <= memory_pause;
    memory_hdm_enable_q <= memory_hdm_enable;
    memory_base_q <= memory_base;
    memory_size_q <= memory_size;
    memory_cap_q <= memory_cap;
    memory_idle <= memory_idle_d;
  end
  logic core_reset_n;
  capcxl_reset_sync u_reset_sync (
    .clk(clk), .async_reset_n(rst_n), .reset_n(core_reset_n)
  );
  logic  ip_awvalid_q;
  logic [AXI_ID_WIDTH-1:0] ip_awid_q;
  logic [AXI_ADDR_WIDTH-1:0] ip_awaddr_q;
  logic [AXI_LEN_WIDTH-1:0] ip_awlen_q;
  logic [3:0] ip_awregion_q;
  logic  ip_awuser_q;
  logic [2:0] ip_awsize_q;
  logic [1:0] ip_awburst_q;
  logic [2:0] ip_awprot_q;
  logic [3:0] ip_awqos_q;
  logic [3:0] ip_awcache_q;
  logic [1:0] ip_awlock_q;
  logic  ip_awready_q;
  logic  ip_awready_d;
  logic  ip_wvalid_q;
  logic [AXI_DATA_WIDTH-1:0] ip_wdata_q;
  logic [AXI_STRB_WIDTH-1:0] ip_wstrb_q;
  logic  ip_wlast_q;
  logic  ip_wuser_q;
  logic  ip_wready_q;
  logic  ip_wready_d;
  logic  ip_bvalid_q;
  logic  ip_bvalid_d;
  logic [AXI_ID_WIDTH-1:0] ip_bid_q;
  logic [AXI_ID_WIDTH-1:0] ip_bid_d;
  logic  ip_buser_q;
  logic  ip_buser_d;
  logic [1:0] ip_bresp_q;
  logic [1:0] ip_bresp_d;
  logic  ip_bready_q;
  logic  ip_arvalid_q;
  logic [AXI_ID_WIDTH-1:0] ip_arid_q;
  logic [AXI_ADDR_WIDTH-1:0] ip_araddr_q;
  logic [AXI_LEN_WIDTH-1:0] ip_arlen_q;
  logic [3:0] ip_arregion_q;
  logic  ip_aruser_q;
  logic [2:0] ip_arsize_q;
  logic [1:0] ip_arburst_q;
  logic [2:0] ip_arprot_q;
  logic [3:0] ip_arqos_q;
  logic [3:0] ip_arcache_q;
  logic [1:0] ip_arlock_q;
  logic  ip_arready_q;
  logic  ip_arready_d;
  logic  ip_rvalid_q;
  logic  ip_rvalid_d;
  logic  ip_rlast_q;
  logic  ip_rlast_d;
  logic [AXI_ID_WIDTH-1:0] ip_rid_q;
  logic [AXI_ID_WIDTH-1:0] ip_rid_d;
  logic [AXI_DATA_WIDTH-1:0] ip_rdata_q;
  logic [AXI_DATA_WIDTH-1:0] ip_rdata_d;
  logic  ip_ruser_q;
  logic  ip_ruser_d;
  logic [1:0] ip_rresp_q;
  logic [1:0] ip_rresp_d;
  logic  ip_rready_q;
  logic  mc_awvalid_q;
  logic  mc_awvalid_d;
  logic [AXI_ID_WIDTH-1:0] mc_awid_q;
  logic [AXI_ID_WIDTH-1:0] mc_awid_d;
  logic [AXI_ADDR_WIDTH-1:0] mc_awaddr_q;
  logic [AXI_ADDR_WIDTH-1:0] mc_awaddr_d;
  logic [AXI_LEN_WIDTH-1:0] mc_awlen_q;
  logic [AXI_LEN_WIDTH-1:0] mc_awlen_d;
  logic [3:0] mc_awregion_q;
  logic [3:0] mc_awregion_d;
  logic  mc_awuser_q;
  logic  mc_awuser_d;
  logic [2:0] mc_awsize_q;
  logic [2:0] mc_awsize_d;
  logic [1:0] mc_awburst_q;
  logic [1:0] mc_awburst_d;
  logic [2:0] mc_awprot_q;
  logic [2:0] mc_awprot_d;
  logic [3:0] mc_awqos_q;
  logic [3:0] mc_awqos_d;
  logic [3:0] mc_awcache_q;
  logic [3:0] mc_awcache_d;
  logic [1:0] mc_awlock_q;
  logic [1:0] mc_awlock_d;
  logic  mc_awready_q;
  logic  mc_wvalid_q;
  logic  mc_wvalid_d;
  logic [AXI_DATA_WIDTH-1:0] mc_wdata_q;
  logic [AXI_DATA_WIDTH-1:0] mc_wdata_d;
  logic [AXI_STRB_WIDTH-1:0] mc_wstrb_q;
  logic [AXI_STRB_WIDTH-1:0] mc_wstrb_d;
  logic  mc_wlast_q;
  logic  mc_wlast_d;
  logic  mc_wuser_q;
  logic  mc_wuser_d;
  logic  mc_wready_q;
  logic  mc_bvalid_q;
  logic [AXI_ID_WIDTH-1:0] mc_bid_q;
  logic  mc_buser_q;
  logic [1:0] mc_bresp_q;
  logic  mc_bready_q;
  logic  mc_bready_d;
  logic  mc_arvalid_q;
  logic  mc_arvalid_d;
  logic [AXI_ID_WIDTH-1:0] mc_arid_q;
  logic [AXI_ID_WIDTH-1:0] mc_arid_d;
  logic [AXI_ADDR_WIDTH-1:0] mc_araddr_q;
  logic [AXI_ADDR_WIDTH-1:0] mc_araddr_d;
  logic [AXI_LEN_WIDTH-1:0] mc_arlen_q;
  logic [AXI_LEN_WIDTH-1:0] mc_arlen_d;
  logic [3:0] mc_arregion_q;
  logic [3:0] mc_arregion_d;
  logic  mc_aruser_q;
  logic  mc_aruser_d;
  logic [2:0] mc_arsize_q;
  logic [2:0] mc_arsize_d;
  logic [1:0] mc_arburst_q;
  logic [1:0] mc_arburst_d;
  logic [2:0] mc_arprot_q;
  logic [2:0] mc_arprot_d;
  logic [3:0] mc_arqos_q;
  logic [3:0] mc_arqos_d;
  logic [3:0] mc_arcache_q;
  logic [3:0] mc_arcache_d;
  logic [1:0] mc_arlock_q;
  logic [1:0] mc_arlock_d;
  logic  mc_arready_q;
  logic  mc_rvalid_q;
  logic  mc_rlast_q;
  logic [AXI_ID_WIDTH-1:0] mc_rid_q;
  logic [AXI_DATA_WIDTH-1:0] mc_rdata_q;
  logic  mc_ruser_q;
  logic [1:0] mc_rresp_q;
  logic  mc_rready_q;
  logic  mc_rready_d;
  logic [15:0] host_id_q;
  logic [15:0] sat_cfg_address_q;
  logic  sat_cfg_read_q;
  logic  sat_cfg_write_q;
  logic [63:0] sat_cfg_writedata_q;
  logic [63:0] sat_cfg_readdata_q;
  logic [63:0] sat_cfg_readdata_d;
  logic  sat_cfg_readdatavalid_q;
  logic  sat_cfg_readdatavalid_d;
  logic  sat_cfg_waitrequest_q;
  logic  sat_cfg_waitrequest_d;
  logic  violation_irq_q;
  logic  violation_irq_d;
  always_ff @(posedge clk) begin
    ip_awvalid_q <= ip_awvalid;
    ip_awid_q <= ip_awid;
    ip_awaddr_q <= ip_awaddr;
    ip_awlen_q <= ip_awlen;
    ip_awregion_q <= ip_awregion;
    ip_awuser_q <= ip_awuser;
    ip_awsize_q <= ip_awsize;
    ip_awburst_q <= ip_awburst;
    ip_awprot_q <= ip_awprot;
    ip_awqos_q <= ip_awqos;
    ip_awcache_q <= ip_awcache;
    ip_awlock_q <= ip_awlock;
    ip_awready_q <= ip_awready_d;
    ip_wvalid_q <= ip_wvalid;
    ip_wdata_q <= ip_wdata;
    ip_wstrb_q <= ip_wstrb;
    ip_wlast_q <= ip_wlast;
    ip_wuser_q <= ip_wuser;
    ip_wready_q <= ip_wready_d;
    ip_bvalid_q <= ip_bvalid_d;
    ip_bid_q <= ip_bid_d;
    ip_buser_q <= ip_buser_d;
    ip_bresp_q <= ip_bresp_d;
    ip_bready_q <= ip_bready;
    ip_arvalid_q <= ip_arvalid;
    ip_arid_q <= ip_arid;
    ip_araddr_q <= ip_araddr;
    ip_arlen_q <= ip_arlen;
    ip_arregion_q <= ip_arregion;
    ip_aruser_q <= ip_aruser;
    ip_arsize_q <= ip_arsize;
    ip_arburst_q <= ip_arburst;
    ip_arprot_q <= ip_arprot;
    ip_arqos_q <= ip_arqos;
    ip_arcache_q <= ip_arcache;
    ip_arlock_q <= ip_arlock;
    ip_arready_q <= ip_arready_d;
    ip_rvalid_q <= ip_rvalid_d;
    ip_rlast_q <= ip_rlast_d;
    ip_rid_q <= ip_rid_d;
    ip_rdata_q <= ip_rdata_d;
    ip_ruser_q <= ip_ruser_d;
    ip_rresp_q <= ip_rresp_d;
    ip_rready_q <= ip_rready;
    mc_awvalid_q <= mc_awvalid_d;
    mc_awid_q <= mc_awid_d;
    mc_awaddr_q <= mc_awaddr_d;
    mc_awlen_q <= mc_awlen_d;
    mc_awregion_q <= mc_awregion_d;
    mc_awuser_q <= mc_awuser_d;
    mc_awsize_q <= mc_awsize_d;
    mc_awburst_q <= mc_awburst_d;
    mc_awprot_q <= mc_awprot_d;
    mc_awqos_q <= mc_awqos_d;
    mc_awcache_q <= mc_awcache_d;
    mc_awlock_q <= mc_awlock_d;
    mc_awready_q <= mc_awready;
    mc_wvalid_q <= mc_wvalid_d;
    mc_wdata_q <= mc_wdata_d;
    mc_wstrb_q <= mc_wstrb_d;
    mc_wlast_q <= mc_wlast_d;
    mc_wuser_q <= mc_wuser_d;
    mc_wready_q <= mc_wready;
    mc_bvalid_q <= mc_bvalid;
    mc_bid_q <= mc_bid;
    mc_buser_q <= mc_buser;
    mc_bresp_q <= mc_bresp;
    mc_bready_q <= mc_bready_d;
    mc_arvalid_q <= mc_arvalid_d;
    mc_arid_q <= mc_arid_d;
    mc_araddr_q <= mc_araddr_d;
    mc_arlen_q <= mc_arlen_d;
    mc_arregion_q <= mc_arregion_d;
    mc_aruser_q <= mc_aruser_d;
    mc_arsize_q <= mc_arsize_d;
    mc_arburst_q <= mc_arburst_d;
    mc_arprot_q <= mc_arprot_d;
    mc_arqos_q <= mc_arqos_d;
    mc_arcache_q <= mc_arcache_d;
    mc_arlock_q <= mc_arlock_d;
    mc_arready_q <= mc_arready;
    mc_rvalid_q <= mc_rvalid;
    mc_rlast_q <= mc_rlast;
    mc_rid_q <= mc_rid;
    mc_rdata_q <= mc_rdata;
    mc_ruser_q <= mc_ruser;
    mc_rresp_q <= mc_rresp;
    mc_rready_q <= mc_rready_d;
    host_id_q <= host_id;
    sat_cfg_address_q <= sat_cfg_address;
    sat_cfg_read_q <= sat_cfg_read;
    sat_cfg_write_q <= sat_cfg_write;
    sat_cfg_writedata_q <= sat_cfg_writedata;
    sat_cfg_readdata_q <= sat_cfg_readdata_d;
    sat_cfg_readdatavalid_q <= sat_cfg_readdatavalid_d;
    sat_cfg_waitrequest_q <= sat_cfg_waitrequest_d;
    violation_irq_q <= violation_irq_d;
  end
  assign ip_awready = ip_awready_q;
  assign ip_wready = ip_wready_q;
  assign ip_bvalid = ip_bvalid_q;
  assign ip_bid = ip_bid_q;
  assign ip_buser = ip_buser_q;
  assign ip_bresp = ip_bresp_q;
  assign ip_arready = ip_arready_q;
  assign ip_rvalid = ip_rvalid_q;
  assign ip_rlast = ip_rlast_q;
  assign ip_rid = ip_rid_q;
  assign ip_rdata = ip_rdata_q;
  assign ip_ruser = ip_ruser_q;
  assign ip_rresp = ip_rresp_q;
  assign mc_awvalid = mc_awvalid_q;
  assign mc_awid = mc_awid_q;
  assign mc_awaddr = mc_awaddr_q;
  assign mc_awlen = mc_awlen_q;
  assign mc_awregion = mc_awregion_q;
  assign mc_awuser = mc_awuser_q;
  assign mc_awsize = mc_awsize_q;
  assign mc_awburst = mc_awburst_q;
  assign mc_awprot = mc_awprot_q;
  assign mc_awqos = mc_awqos_q;
  assign mc_awcache = mc_awcache_q;
  assign mc_awlock = mc_awlock_q;
  assign mc_wvalid = mc_wvalid_q;
  assign mc_wdata = mc_wdata_q;
  assign mc_wstrb = mc_wstrb_q;
  assign mc_wlast = mc_wlast_q;
  assign mc_wuser = mc_wuser_q;
  assign mc_bready = mc_bready_q;
  assign mc_arvalid = mc_arvalid_q;
  assign mc_arid = mc_arid_q;
  assign mc_araddr = mc_araddr_q;
  assign mc_arlen = mc_arlen_q;
  assign mc_arregion = mc_arregion_q;
  assign mc_aruser = mc_aruser_q;
  assign mc_arsize = mc_arsize_q;
  assign mc_arburst = mc_arburst_q;
  assign mc_arprot = mc_arprot_q;
  assign mc_arqos = mc_arqos_q;
  assign mc_arcache = mc_arcache_q;
  assign mc_arlock = mc_arlock_q;
  assign mc_rready = mc_rready_q;
  assign sat_cfg_readdata = sat_cfg_readdata_q;
  assign sat_cfg_readdatavalid = sat_cfg_readdatavalid_q;
  assign sat_cfg_waitrequest = sat_cfg_waitrequest_q;
  assign violation_irq = violation_irq_q;
  capcxl_sat_interceptor #(
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH), .AXI_ID_WIDTH(AXI_ID_WIDTH),
    .AXI_LEN_WIDTH(AXI_LEN_WIDTH), .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_STRB_WIDTH(AXI_STRB_WIDTH), .MC_SINGLE_BEAT(MC_SINGLE_BEAT), .MEMORY_POLICY(1)
  ) u_interceptor (
    .memory_pause(memory_pause_q), .memory_hdm_enable(memory_hdm_enable_q),
    .memory_base(memory_base_q), .memory_size(memory_size_q),
    .memory_cap(memory_cap_q), .memory_idle(memory_idle_d),
    .clk(clk),
    .rst_n(core_reset_n),
    .ip_awvalid(ip_awvalid_q),
    .ip_awid(ip_awid_q),
    .ip_awaddr(ip_awaddr_q),
    .ip_awlen(ip_awlen_q),
    .ip_awregion(ip_awregion_q),
    .ip_awuser(ip_awuser_q),
    .ip_awsize(ip_awsize_q),
    .ip_awburst(ip_awburst_q),
    .ip_awprot(ip_awprot_q),
    .ip_awqos(ip_awqos_q),
    .ip_awcache(ip_awcache_q),
    .ip_awlock(ip_awlock_q),
    .ip_awready(ip_awready_d),
    .ip_wvalid(ip_wvalid_q),
    .ip_wdata(ip_wdata_q),
    .ip_wstrb(ip_wstrb_q),
    .ip_wlast(ip_wlast_q),
    .ip_wuser(ip_wuser_q),
    .ip_wready(ip_wready_d),
    .ip_bvalid(ip_bvalid_d),
    .ip_bid(ip_bid_d),
    .ip_buser(ip_buser_d),
    .ip_bresp(ip_bresp_d),
    .ip_bready(ip_bready_q),
    .ip_arvalid(ip_arvalid_q),
    .ip_arid(ip_arid_q),
    .ip_araddr(ip_araddr_q),
    .ip_arlen(ip_arlen_q),
    .ip_arregion(ip_arregion_q),
    .ip_aruser(ip_aruser_q),
    .ip_arsize(ip_arsize_q),
    .ip_arburst(ip_arburst_q),
    .ip_arprot(ip_arprot_q),
    .ip_arqos(ip_arqos_q),
    .ip_arcache(ip_arcache_q),
    .ip_arlock(ip_arlock_q),
    .ip_arready(ip_arready_d),
    .ip_rvalid(ip_rvalid_d),
    .ip_rlast(ip_rlast_d),
    .ip_rid(ip_rid_d),
    .ip_rdata(ip_rdata_d),
    .ip_ruser(ip_ruser_d),
    .ip_rresp(ip_rresp_d),
    .ip_rready(ip_rready_q),
    .mc_awvalid(mc_awvalid_d),
    .mc_awid(mc_awid_d),
    .mc_awaddr(mc_awaddr_d),
    .mc_awlen(mc_awlen_d),
    .mc_awregion(mc_awregion_d),
    .mc_awuser(mc_awuser_d),
    .mc_awsize(mc_awsize_d),
    .mc_awburst(mc_awburst_d),
    .mc_awprot(mc_awprot_d),
    .mc_awqos(mc_awqos_d),
    .mc_awcache(mc_awcache_d),
    .mc_awlock(mc_awlock_d),
    .mc_awready(mc_awready_q),
    .mc_wvalid(mc_wvalid_d),
    .mc_wdata(mc_wdata_d),
    .mc_wstrb(mc_wstrb_d),
    .mc_wlast(mc_wlast_d),
    .mc_wuser(mc_wuser_d),
    .mc_wready(mc_wready_q),
    .mc_bvalid(mc_bvalid_q),
    .mc_bid(mc_bid_q),
    .mc_buser(mc_buser_q),
    .mc_bresp(mc_bresp_q),
    .mc_bready(mc_bready_d),
    .mc_arvalid(mc_arvalid_d),
    .mc_arid(mc_arid_d),
    .mc_araddr(mc_araddr_d),
    .mc_arlen(mc_arlen_d),
    .mc_arregion(mc_arregion_d),
    .mc_aruser(mc_aruser_d),
    .mc_arsize(mc_arsize_d),
    .mc_arburst(mc_arburst_d),
    .mc_arprot(mc_arprot_d),
    .mc_arqos(mc_arqos_d),
    .mc_arcache(mc_arcache_d),
    .mc_arlock(mc_arlock_d),
    .mc_arready(mc_arready_q),
    .mc_rvalid(mc_rvalid_q),
    .mc_rlast(mc_rlast_q),
    .mc_rid(mc_rid_q),
    .mc_rdata(mc_rdata_q),
    .mc_ruser(mc_ruser_q),
    .mc_rresp(mc_rresp_q),
    .mc_rready(mc_rready_d),
    .host_id(host_id_q),
    .sat_cfg_address(sat_cfg_address_q),
    .sat_cfg_read(sat_cfg_read_q),
    .sat_cfg_write(sat_cfg_write_q),
    .sat_cfg_writedata(sat_cfg_writedata_q),
    .sat_cfg_readdata(sat_cfg_readdata_d),
    .sat_cfg_readdatavalid(sat_cfg_readdatavalid_d),
    .sat_cfg_waitrequest(sat_cfg_waitrequest_d),
    .violation_irq(violation_irq_d)
  );
endmodule
