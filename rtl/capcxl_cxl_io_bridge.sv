//------------------------------------------------------------------------------
// CapCXL CXL.io bridge for the imported cxl_t3_2slice endpoint
//------------------------------------------------------------------------------
// The Intel Type3 example design wires the UIO AVST path through the reused
// CXL PIO/default-config blocks. CapCXL only needs that enumeration/completion
// path here; the larger Type3 AFU/MWA test engine stays out of this design.
//------------------------------------------------------------------------------

`include "avst4to1_pld_if.svh.iv"

module capcxl_cxl_io_bridge
  import intel_cxl_pio_parameters::*;
(
  input  logic                         clk,
  input  logic                         rst_n,

  input  logic                         pf0_memory_access_en,
  input  logic                         pf1_memory_access_en,

  input  logic                         tx_ready,
  output logic [3:0]                   tx_dvalid,
  output logic [3:0]                   tx_sop,
  output logic [3:0]                   tx_eop,
  output logic [3:0][255:0]            tx_data,
  output logic [3:0][7:0]              tx_data_parity,
  output logic [3:0][127:0]            tx_hdr,
  output logic [3:0][3:0]              tx_hdr_parity,
  output logic [3:0]                   tx_hvalid,
  output logic [3:0][31:0]             tx_prefix,
  output logic [3:0]                   tx_prefix_parity,
  output logic [3:0]                   tx_pvalid,
  output logic [3:0][2:0]              tx_empty,
  output logic [3:0]                   tx_misc_parity,

  input  logic [2:0]                   tx_hcrdt_update,
  input  logic [5:0]                   tx_hcrdt_update_cnt,
  input  logic [2:0]                   tx_hcrdt_init,
  output logic [2:0]                   tx_hcrdt_init_ack,
  input  logic [2:0]                   tx_dcrdt_update,
  input  logic [11:0]                  tx_dcrdt_update_cnt,
  input  logic [2:0]                   tx_dcrdt_init,
  output logic [2:0]                   tx_dcrdt_init_ack,

  input  logic [3:0]                   rx_dvalid,
  input  logic [3:0]                   rx_sop,
  input  logic [3:0]                   rx_eop,
  input  logic [3:0]                   rx_passthrough,
  input  logic [3:0][255:0]            rx_data,
  input  logic [3:0][7:0]              rx_data_parity,
  input  logic [3:0][127:0]            rx_hdr,
  input  logic [3:0][3:0]              rx_hdr_parity,
  input  logic [3:0]                   rx_hvalid,
  input  logic [3:0][31:0]             rx_prefix,
  input  logic [3:0]                   rx_prefix_parity,
  input  logic [3:0]                   rx_pvalid,
  input  logic [3:0][2:0]              rx_bar,
  input  logic [3:0][2:0]              rx_pfnum,
  input  logic [3:0]                   rx_misc_parity,
  input  logic [3:0][2:0]              rx_empty,

  output logic [2:0]                   rx_hcrdt_update,
  output logic [5:0]                   rx_hcrdt_update_cnt,
  output logic [2:0]                   rx_hcrdt_init,
  input  logic [2:0]                   rx_hcrdt_init_ack,
  output logic [2:0]                   rx_dcrdt_update,
  output logic [11:0]                  rx_dcrdt_update_cnt,
  output logic [2:0]                   rx_dcrdt_init,
  input  logic [2:0]                   rx_dcrdt_init_ack,

  input  logic [7:0]                   bus_number,
  input  logic [4:0]                   device_number,

  output logic [63:0] bar_avmm_address,
  output logic        bar_avmm_read,
  input  logic [255:0] bar_avmm_readdata,
  input  logic        bar_avmm_readdatavalid,
  output logic        bar_avmm_write,
  output logic [255:0] bar_avmm_writedata,
  output logic [31:0] bar_avmm_byteenable,
  output logic [4:0]  bar_avmm_burstcount,
  input  logic        bar_avmm_waitrequest,
  input  logic [1:0]  bar_avmm_response,
  input  logic        bar_avmm_writeresponsevalid,

  output logic                         app_err_valid,
  output logic [31:0]                  app_err_hdr,
  output logic [13:0]                  app_err_info,
  output logic [2:0]                   app_err_func_num,
  input  logic                         app_err_ready
`ifdef CAPCXL_PCIE_TRACE
  , output logic [319:0]               trace_bridge_data
`endif
);

  localparam int PF1_BAR01_SIZE_VALUE = 21;

  avst4to1_if pld_if();

  logic        rx_data_avail[1];
  logic        rx_hdr_avail[1];
  logic        rx_nph_hdr_avail[1];
  logic        avst_rx_sop[1];
  logic        avst_rx_eop[1];
  logic        avst_rx_passthrough[1];
  logic        avst_rx_prefix_valid[1];
  logic [127:0] avst_rx_hdr[1];
  logic [31:0]  avst_rx_prefix[1];
  logic [511:0] avst_rx_payload[1];
  logic [15:0]  avst_rx_dw_valid[1];
  logic         avst4to1_np_hdr_crd_pop;

  logic         rx_hvalid_1;
  logic         rx_valid_1;
  logic [127:0] rx_hdr_reordered;

  logic [2:0]   default_config_rx_bar;
  logic         default_config_rx_eop;
  logic [127:0] default_config_rx_header;
  logic [255:0] default_config_rx_payload;
  logic [1023:0] default_config_rx_payload_ext;
  logic         default_config_rx_sop;
  logic         default_config_rx_hvalid;
  logic         default_config_rx_dvalid;
  logic         default_config_rx_passthrough;
  logic         default_config_rx_ready;
  logic [127:0] default_config_txc_header;
  logic [127:0] default_config_txc_header_update;
  logic [1023:0] default_config_txc_payload_wide;
  logic         default_config_txc_eop;
  logic         default_config_txc_sop;
  logic         default_config_txc_valid;
  logic         default_config_tx_st0_passthrough;

  logic [2:0]   pio_rx_bar;
  logic         pio_rx_eop;
  logic [127:0] pio_rx_header;
  logic [255:0] pio_rx_payload;
  logic         pio_rx_sop;
  logic         pio_rx_hvalid;
  logic         pio_rx_dvalid;
  logic         pio_rx_pvalid;
  logic [31:0]  pio_rx_prefix;
  logic         pio_rx_passthrough;
  logic         pio_rx_ready;
  logic         pio_to_send_cpl;
  logic         pio_txc_ready;
  logic         pio_txc_eop;
  logic         pio_txc_sop;
  logic [127:0] pio_txc_header;
  logic [127:0] pio_txc_header_update;
  logic [255:0] pio_txc_payload;
  logic         pio_txc_valid;

  logic         aer_rx_sop;
  logic         aer_rx_eop;
  logic         aer_rx_hvalid;
  logic         aer_rx_dvalid;
  logic         aer_rx_pvalid;
  logic [127:0] aer_rx_header;
  logic [255:0] aer_rx_payload;
  logic [31:0]  aer_rx_prefix;
  logic         np_ca_rx_sop;
  logic         np_ca_rx_eop;
  logic         np_ca_rx_hvalid;
  logic         np_ca_rx_dvalid;
  logic [127:0] np_ca_rx_header;
  logic [255:0] np_ca_rx_data;

  logic [15:0]  tx_p_data_counter;
  logic [15:0]  tx_np_data_counter;
  logic [15:0]  tx_cpl_data_counter;
  logic [12:0]  tx_p_header_counter;
  logic [12:0]  tx_np_header_counter;
  logic [12:0]  tx_cpl_header_counter;
  logic [9:0]   tx_hdr_len;
  logic [7:0]   tx_hdr_type;
  logic         tx_hdr_valid;

  logic         wr_tlp_fifo_empty;
  logic         wr_tlp_fifo_almost_full;
  logic         rd_tlp_fifo_almost_full;

  logic [1:0]   tx_pvalid_pair[4];
  logic [3:0]   tx_prefix_nibble0;
  logic [3:0]   tx_prefix_nibble1;
  logic         tx_prefix_bit2;
  logic [3:0]   tx_prefix_nibble3;

`ifdef CAPCXL_PCIE_TRACE
  logic [15:0] trace_rx_count, trace_completion_count;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      trace_rx_count <= 0;
      trace_completion_count <= 0;
    end else begin
      if (rx_hvalid_1) trace_rx_count <= trace_rx_count + 1'b1;
      if (default_config_txc_valid || pio_txc_valid)
        trace_completion_count <= trace_completion_count + 1'b1;
    end
  end
  always_comb begin
    trace_bridge_data = '0;
    trace_bridge_data[0] = rx_hvalid_1;
    trace_bridge_data[1] = rx_valid_1;
    trace_bridge_data[2] = avst_rx_passthrough[0];
    trace_bridge_data[3] = default_config_rx_hvalid;
    trace_bridge_data[4] = default_config_rx_ready;
    trace_bridge_data[5] = default_config_txc_valid;
    trace_bridge_data[6] = pio_txc_ready;
    trace_bridge_data[7] = pio_rx_hvalid;
    trace_bridge_data[8] = pio_rx_ready;
    trace_bridge_data[9] = pio_txc_valid;
    trace_bridge_data[10] = wr_tlp_fifo_empty;
    trace_bridge_data[11] = wr_tlp_fifo_almost_full;
    trace_bridge_data[12] = rd_tlp_fifo_almost_full;
    trace_bridge_data[13] = rst_n;
    trace_bridge_data[14] = tx_cpl_header_counter > 13'd3;
    trace_bridge_data[15] = tx_cpl_data_counter > 16'd6;
    trace_bridge_data[28:16] = tx_cpl_header_counter;
    trace_bridge_data[29] = default_config_txc_valid && pio_txc_valid;
    trace_bridge_data[30] = np_ca_rx_hvalid;
    trace_bridge_data[31] = tx_ready;
    trace_bridge_data[32 +: 128] = rx_hdr_reordered;
    trace_bridge_data[160 +: 128] = default_config_txc_valid ?
        default_config_txc_header : pio_txc_header;
    trace_bridge_data[288 +: 32] = {trace_completion_count, trace_rx_count};
  end
`endif

  assign rx_data_avail[0]    = 1'b1;
  assign rx_hdr_avail[0]     = 1'b1;
  assign rx_nph_hdr_avail[0] = 1'b1;

  assign pld_if.rx_st_sop_s0_o                 = rx_sop[0];
  assign pld_if.rx_st_sop_s1_o                 = rx_sop[1];
  assign pld_if.rx_st_sop_s2_o                 = rx_sop[2];
  assign pld_if.rx_st_sop_s3_o                 = rx_sop[3];
  assign pld_if.rx_st_eop_s0_o                 = rx_eop[0];
  assign pld_if.rx_st_eop_s1_o                 = rx_eop[1];
  assign pld_if.rx_st_eop_s2_o                 = rx_eop[2];
  assign pld_if.rx_st_eop_s3_o                 = rx_eop[3];
  assign pld_if.rx_st_empty_s0_o               = rx_empty[0];
  assign pld_if.rx_st_empty_s1_o               = rx_empty[1];
  assign pld_if.rx_st_empty_s2_o               = rx_empty[2];
  assign pld_if.rx_st_empty_s3_o               = rx_empty[3];
  assign pld_if.rx_st_data_s0_o                = rx_data[0];
  assign pld_if.rx_st_data_s1_o                = rx_data[1];
  assign pld_if.rx_st_data_s2_o                = rx_data[2];
  assign pld_if.rx_st_data_s3_o                = rx_data[3];
  assign pld_if.rx_st_data_par_s0_o            = rx_data_parity[0];
  assign pld_if.rx_st_data_par_s1_o            = rx_data_parity[1];
  assign pld_if.rx_st_data_par_s2_o            = rx_data_parity[2];
  assign pld_if.rx_st_data_par_s3_o            = rx_data_parity[3];
  assign pld_if.rx_st_dvalid_s0_o              = rx_dvalid[0];
  assign pld_if.rx_st_dvalid_s1_o              = rx_dvalid[1];
  assign pld_if.rx_st_dvalid_s2_o              = rx_dvalid[2];
  assign pld_if.rx_st_dvalid_s3_o              = rx_dvalid[3];
  assign pld_if.rx_st_hdr_s0_o                 = rx_hdr[0];
  assign pld_if.rx_st_hdr_s1_o                 = rx_hdr[1];
  assign pld_if.rx_st_hdr_s2_o                 = rx_hdr[2];
  assign pld_if.rx_st_hdr_s3_o                 = rx_hdr[3];
  assign pld_if.rx_st_hdr_par_s0_o             = rx_hdr_parity[0];
  assign pld_if.rx_st_hdr_par_s1_o             = rx_hdr_parity[1];
  assign pld_if.rx_st_hdr_par_s2_o             = rx_hdr_parity[2];
  assign pld_if.rx_st_hdr_par_s3_o             = rx_hdr_parity[3];
  assign pld_if.rx_st_hvalid_s0_o              = rx_hvalid[0];
  assign pld_if.rx_st_hvalid_s1_o              = rx_hvalid[1];
  assign pld_if.rx_st_hvalid_s2_o              = rx_hvalid[2];
  assign pld_if.rx_st_hvalid_s3_o              = rx_hvalid[3];
  assign pld_if.rx_st_tlp_prfx_s0_o            = rx_prefix[0];
  assign pld_if.rx_st_tlp_prfx_s1_o            = rx_prefix[1];
  assign pld_if.rx_st_tlp_prfx_s2_o            = rx_prefix[2];
  assign pld_if.rx_st_tlp_prfx_s3_o            = rx_prefix[3];
  assign pld_if.rx_st_tlp_prfx_par_s0_o        = 1'b0;
  assign pld_if.rx_st_tlp_prfx_par_s1_o        = 1'b0;
  assign pld_if.rx_st_tlp_prfx_par_s2_o        = 1'b0;
  assign pld_if.rx_st_tlp_prfx_par_s3_o        = 1'b0;
  assign pld_if.rx_st_pvalid_s0_o              = rx_pvalid[0];
  assign pld_if.rx_st_pvalid_s1_o              = rx_pvalid[1];
  assign pld_if.rx_st_pvalid_s2_o              = rx_pvalid[2];
  assign pld_if.rx_st_pvalid_s3_o              = rx_pvalid[3];
  assign pld_if.rx_st_bar_s0_o                 = rx_bar[0];
  assign pld_if.rx_st_bar_s1_o                 = rx_bar[1];
  assign pld_if.rx_st_bar_s2_o                 = rx_bar[2];
  assign pld_if.rx_st_bar_s3_o                 = rx_bar[3];
  assign pld_if.rx_st_passthrough_s0_o         = rx_passthrough[0];
  assign pld_if.rx_st_passthrough_s1_o         = rx_passthrough[1];
  assign pld_if.rx_st_passthrough_s2_o         = rx_passthrough[2];
  assign pld_if.rx_st_passthrough_s3_o         = rx_passthrough[3];
  assign pld_if.rx_st_tlp_RSSAI_prfx_s0_o      = 12'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_s1_o      = 12'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_s2_o      = 12'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_s3_o      = 12'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_par_s0_o  = 1'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_par_s1_o  = 1'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_par_s2_o  = 1'b0;
  assign pld_if.rx_st_tlp_RSSAI_prfx_par_s3_o  = 1'b0;
  assign pld_if.rx_st_vfactive_s0_o            = 1'b0;
  assign pld_if.rx_st_vfactive_s1_o            = 1'b0;
  assign pld_if.rx_st_vfactive_s2_o            = 1'b0;
  assign pld_if.rx_st_vfactive_s3_o            = 1'b0;
  assign pld_if.rx_st_vfnum_s0_o               = 11'b0;
  assign pld_if.rx_st_vfnum_s1_o               = 11'b0;
  assign pld_if.rx_st_vfnum_s2_o               = 11'b0;
  assign pld_if.rx_st_vfnum_s3_o               = 11'b0;
  assign pld_if.rx_st_pfnum_s0_o               = rx_pfnum[0];
  assign pld_if.rx_st_pfnum_s1_o               = rx_pfnum[1];
  assign pld_if.rx_st_pfnum_s2_o               = rx_pfnum[2];
  assign pld_if.rx_st_pfnum_s3_o               = rx_pfnum[3];

  assign pld_if.rx_Hcrdt_init_ack              = rx_hcrdt_init_ack;
  assign pld_if.rx_Dcrdt_init_ack              = rx_dcrdt_init_ack;
  assign rx_hcrdt_update_cnt                   = pld_if.rx_Hcrdt_update_cnt;
  assign rx_hcrdt_update                       = pld_if.rx_Hcrdt_update;
  assign rx_hcrdt_init                         = pld_if.rx_Hcrdt_init;
  assign rx_dcrdt_update_cnt                   = pld_if.rx_Dcrdt_update_cnt;
  assign rx_dcrdt_update                       = pld_if.rx_Dcrdt_update;
  assign rx_dcrdt_init                         = pld_if.rx_Dcrdt_init;

  assign rx_hvalid_1 = avst_rx_sop[0] & (|avst_rx_hdr[0]);
  assign rx_valid_1  = |avst_rx_dw_valid[0];
  assign rx_hdr_reordered = {avst_rx_hdr[0][103:96], avst_rx_hdr[0][111:104],
                             avst_rx_hdr[0][119:112], avst_rx_hdr[0][127:120],
                             avst_rx_hdr[0][71:64], avst_rx_hdr[0][79:72],
                             avst_rx_hdr[0][87:80], avst_rx_hdr[0][95:88],
                             avst_rx_hdr[0][39:32], avst_rx_hdr[0][47:40],
                             avst_rx_hdr[0][55:48], avst_rx_hdr[0][63:56],
                             avst_rx_hdr[0][7:0], avst_rx_hdr[0][15:8],
                             avst_rx_hdr[0][23:16], avst_rx_hdr[0][31:24]};

  assign pio_txc_header_update = {pio_txc_header[31:0], pio_txc_header[63:32],
                                  pio_txc_header[95:64], pio_txc_header[127:96]};
  assign default_config_txc_header_update =
      {default_config_txc_header[31:0], default_config_txc_header[63:32],
       default_config_txc_header[95:64], default_config_txc_header[127:96]};
  assign default_config_rx_payload_ext = {768'b0, default_config_rx_payload};

  assign tx_hdr_len   = tx_hvalid[0] ? tx_hdr[0][105:96] : 10'h0;
  assign tx_hdr_valid = tx_hvalid[0];
  assign tx_hdr_type  = tx_hvalid[0] ? tx_hdr[0][127:120] : 8'h0;

  assign tx_prefix[0] = {28'b0, tx_prefix_nibble0};
  assign tx_prefix[1] = {28'b0, tx_prefix_nibble1};
  assign tx_prefix[2] = {31'b0, tx_prefix_bit2};
  assign tx_prefix[3] = {28'b0, tx_prefix_nibble3};
  assign tx_pvalid[0] = tx_pvalid_pair[0][0];
  assign tx_pvalid[1] = tx_pvalid_pair[1][0];
  assign tx_pvalid[2] = tx_pvalid_pair[2][0];
  assign tx_pvalid[3] = tx_pvalid_pair[3][0];

  cxl_ed_avst_4to1_rx_side #(
    .APP_CORES             (1),
    .P_HDR_CRDT            (8),
    .NP_HDR_CRDT           (8),
    .CPL_HDR_CRDT          (8),
    .P_DATA_CRDT           (32),
    .NP_DATA_CRDT          (32),
    .CPL_DATA_CRDT         (32),
    .DATA_FIFO_ADDR_WIDTH  (5)
  ) u_rx_side (
    .pld_clk                         (clk),
    .pld_rst_n                       (rst_n),
    .pld_init_done_rst_n             (rst_n),
    .pld_rx                          (pld_if.rx),
    .pld_rx_crd                      (pld_if.rx_crd),
    .crd_prim_rst_n                  (rst_n),
    .avst4to1_prim_clk               (clk),
    .avst4to1_prim_rst_n             (rst_n),
    .avst4to1_core_max_payload       (2'b00),
    .tx_init                         (tx_hcrdt_init),
    .avst4to1_rx_sop                 (avst_rx_sop),
    .avst4to1_rx_eop                 (avst_rx_eop),
    .avst4to1_rx_hdr                 (avst_rx_hdr),
    .avst4to1_rx_passthrough         (avst_rx_passthrough),
    .avst4to1_rx_data                (avst_rx_payload),
    .avst4to1_rx_data_dw_valid       (avst_rx_dw_valid),
    .avst4to1_rx_prefix              (avst_rx_prefix),
    .avst4to1_rx_prefix_valid        (avst_rx_prefix_valid),
    .avst4to1_rx_RSSAI_prefix        (),
    .avst4to1_rx_RSSAI_prefix_valid  (),
    .avst4to1_vf_active              (),
    .avst4to1_vf_num                 (),
    .avst4to1_pf_num                 (),
    .avst4to1_bar_range              (),
    .avst4to1_rx_tlp_abort           (),
    .avst4to1_np_hdr_crd_pop         (avst4to1_np_hdr_crd_pop),
    .avst4to1_rx_data_avail          (rx_data_avail),
    .avst4to1_rx_hdr_avail           (rx_hdr_avail),
    .avst4to1_rx_nph_hdr_avail       (rx_nph_hdr_avail)
  );

  intel_cxl_pf_checker u_pf_checker (
    .clk                                         (clk),
    .ed_rx_st_bar_i                             (3'b0),
    .ed_rx_st_eop_i                             (avst_rx_eop[0]),
    .ed_rx_st_header_i                          (rx_hdr_reordered),
    .ed_rx_st_payload_i                         (avst_rx_payload[0]),
    .ed_rx_st_sop_i                             (avst_rx_sop[0]),
    .ed_rx_st_hvalid_i                          (rx_hvalid_1),
    .ed_rx_st_dvalid_i                          (rx_valid_1),
    .ed_rx_st_pvalid_i                          (avst_rx_prefix_valid[0]),
    .ed_rx_st_empty_i                           (3'b0),
    .ed_rx_st_pfnum_i                           (3'b0),
    .ed_rx_st_tlp_prfx_i                        (avst_rx_prefix[0]),
    .ed_rx_st_data_parity_i                     (8'b0),
    .ed_rx_st_hdr_parity_i                      (4'b0),
    .ed_rx_st_tlp_prfx_parity_i                 (1'b0),
    .ed_rx_st_rssai_prefix_i                    (12'b0),
    .ed_rx_st_rssai_prefix_parity_i             (1'b0),
    .ed_rx_st_vfactive_i                        (1'b0),
    .ed_rx_st_vfnum_i                           (11'b0),
    .ed_rx_st_chnum_i                           (3'b0),
    .ed_rx_st_misc_parity_i                     (1'b0),
    .ed_rx_st_passthrough_i                     (avst_rx_passthrough[0]),
    .ed_rx_st_ready_o                           (),
    .pf0_memory_access_en                       (pf0_memory_access_en),
    .pf1_memory_access_en                       (pf1_memory_access_en),
    .default_config_rx_st_bar_o                 (default_config_rx_bar),
    .default_config_rx_st_eop_o                 (default_config_rx_eop),
    .default_config_rx_st_header_o              (default_config_rx_header),
    .default_config_rx_st_payload_o             (default_config_rx_payload),
    .default_config_rx_st_sop_o                 (default_config_rx_sop),
    .default_config_rx_st_hvalid_o              (default_config_rx_hvalid),
    .default_config_rx_st_dvalid_o              (default_config_rx_dvalid),
    .default_config_rx_st_pvalid_o              (),
    .default_config_rx_st_empty_o               (),
    .default_config_rx_st_pfnum_o               (),
    .default_config_rx_st_tlp_prfx_o            (),
    .default_config_rx_st_data_parity_o         (),
    .default_config_rx_st_hdr_parity_o          (),
    .default_config_rx_st_tlp_prfx_parity_o     (),
    .default_config_rx_st_rssai_prefix_o        (),
    .default_config_rx_st_rssai_prefix_parity_o (),
    .default_config_rx_st_vfactive_o            (),
    .default_config_rx_st_vfnum_o               (),
    .default_config_rx_st_chnum_o               (),
    .default_config_rx_st_misc_parity_o         (),
    .default_config_rx_st_passthrough_o         (default_config_rx_passthrough),
    .default_config_rx_st_ready_i               (default_config_rx_ready),
    .pio_rx_st_bar_o                            (pio_rx_bar),
    .pio_rx_st_eop_o                            (aer_rx_eop),
    .pio_rx_st_header_o                         (aer_rx_header),
    .pio_rx_st_payload_o                        (aer_rx_payload),
    .pio_rx_st_sop_o                            (aer_rx_sop),
    .pio_rx_st_hvalid_o                         (aer_rx_hvalid),
    .pio_rx_st_dvalid_o                         (aer_rx_dvalid),
    .pio_rx_st_pvalid_o                         (aer_rx_pvalid),
    .pio_rx_st_empty_o                          (),
    .pio_rx_st_pfnum_o                          (),
    .pio_rx_st_tlp_prfx_o                       (aer_rx_prefix),
    .pio_rx_st_data_parity_o                    (),
    .pio_rx_st_hdr_parity_o                     (),
    .pio_rx_st_tlp_prfx_parity_o                (),
    .pio_rx_st_rssai_prefix_o                   (),
    .pio_rx_st_rssai_prefix_parity_o            (),
    .pio_rx_st_vfactive_o                       (),
    .pio_rx_st_vfnum_o                          (),
    .pio_rx_st_chnum_o                          (),
    .pio_rx_st_misc_parity_o                    (),
    .pio_rx_st_passthrough_o                    (pio_rx_passthrough),
    .pio_rx_st_ready_i                          (pio_rx_ready),
    .afu_rx_st_bar_o                            (),
    .afu_rx_st_eop_o                            (),
    .afu_rx_st_header_o                         (),
    .afu_rx_st_payload_o                        (),
    .afu_rx_st_sop_o                            (),
    .afu_rx_st_hvalid_o                         (),
    .afu_rx_st_dvalid_o                         (),
    .afu_rx_st_pvalid_o                         (),
    .afu_rx_st_empty_o                          (),
    .afu_rx_st_pfnum_o                          (),
    .afu_rx_st_tlp_prfx_o                       (),
    .afu_rx_st_data_parity_o                    (),
    .afu_rx_st_hdr_parity_o                     (),
    .afu_rx_st_tlp_prfx_parity_o                (),
    .afu_rx_st_rssai_prefix_o                   (),
    .afu_rx_st_rssai_prefix_parity_o            (),
    .afu_rx_st_vfactive_o                       (),
    .afu_rx_st_vfnum_o                          (),
    .afu_rx_st_chnum_o                          (),
    .afu_rx_st_misc_parity_o                    (),
    .afu_rx_st_passthrough_o                    (),
    .afu_rx_st_ready_i                          (1'b0),
    .afu_pio_select                             (1'b0),
    .rstn                                       (rst_n)
  );

  intel_cxl_default_config u_default_config (
    .clk                                (clk),
    .rst_n                              (rst_n),
    .default_config_rx_bar              (default_config_rx_bar),
    .default_config_rx_sop_i            (default_config_rx_sop),
    .default_config_rx_eop_i            (default_config_rx_eop),
    .default_config_rx_header_i         (default_config_rx_header),
    .default_config_rx_payload_i        (default_config_rx_payload_ext),
    .default_config_rx_valid_i          (default_config_rx_hvalid),
    .default_config_rx_st_ready_o       (default_config_rx_ready),
    .default_config_tx_st_ready_i       (pio_txc_ready),
    .default_config_rx_bus_number       (bus_number),
    .default_config_rx_device_number    (device_number),
    .default_config_rx_function_number  (3'd1),
    .default_config_txc_eop             (default_config_txc_eop),
    .default_config_txc_header          (default_config_txc_header),
    .default_config_txc_payload         (default_config_txc_payload_wide),
    .default_config_txc_sop             (default_config_txc_sop),
    .default_config_txc_valid           (default_config_txc_valid),
    .ed_tx_st0_passthrough_o            (default_config_tx_st0_passthrough)
  );

  intel_cxl_aer u_aer (
    .clk               (clk),
    .rst               (rst_n),
    .rx_sop            (aer_rx_sop),
    .rx_eop            (aer_rx_eop),
    .rx_hvalid         (aer_rx_hvalid),
    .rx_dvalid         (aer_rx_dvalid),
    .rx_header         (aer_rx_header),
    .rx_data           (aer_rx_payload),
    .rx_prefix         (aer_rx_prefix),
    .rx_pvalid         (aer_rx_pvalid),
    .rx_bus_number     (bus_number),
    .rx_device_number  (device_number),
    .pio_to_send_cpl   (pio_to_send_cpl),
    .no_err_rx_sop     (pio_rx_sop),
    .no_err_rx_eop     (pio_rx_eop),
    .no_err_rx_hvalid  (pio_rx_hvalid),
    .no_err_rx_dvalid  (pio_rx_dvalid),
    .no_err_rx_header  (pio_rx_header),
    .no_err_rx_data    (pio_rx_payload),
    .np_ca_rx_sop      (np_ca_rx_sop),
    .np_ca_rx_eop      (np_ca_rx_eop),
    .np_ca_rx_hvalid   (np_ca_rx_hvalid),
    .np_ca_rx_dvalid   (np_ca_rx_dvalid),
    .np_ca_rx_header   (np_ca_rx_header),
    .np_ca_rx_data     (np_ca_rx_data),
    .app_err_ready     (app_err_ready),
    .app_err_valid     (app_err_valid),
    .app_err_hdr       (app_err_hdr),
    .app_err_info      (app_err_info),
    .app_err_func_num  (app_err_func_num)
  );

  capcxl_cxl_pio_ed_top #(
    .PF1_BAR01_SIZE_VALUE (PF1_BAR01_SIZE_VALUE),
    .PIO_DATA_WIDTH       (256)
  ) u_pio (
    .Clk_i                (clk),
    .Rstn_i               (rst_n),
    .pio_rx_bar           (pio_rx_bar),
    .pio_rx_eop           (pio_rx_eop),
    .pio_rx_header        (pio_rx_header),
    .pio_rx_payload       (pio_rx_payload),
    .pio_rx_sop           (pio_rx_sop),
    .pio_rx_valid         (pio_rx_hvalid),
    .pio_rx_ready         (pio_rx_ready),
    .pio_txc_ready        (pio_txc_ready),
    .pio_txc_eop          (pio_txc_eop),
    .pio_txc_header       (pio_txc_header),
    .pio_txc_payload      (pio_txc_payload),
    .pio_txc_sop          (pio_txc_sop),
    .pio_txc_valid        (pio_txc_valid),
    .pio_to_send_cpl      (pio_to_send_cpl),
    .ed_rx_bus_number     (bus_number),
    .ed_rx_device_number  (device_number),
    .bar_avmm_address     (bar_avmm_address),
    .bar_avmm_read        (bar_avmm_read),
    .bar_avmm_readdata    (bar_avmm_readdata),
    .bar_avmm_readdatavalid (bar_avmm_readdatavalid),
    .bar_avmm_write       (bar_avmm_write),
    .bar_avmm_writedata   (bar_avmm_writedata),
    .bar_avmm_byteenable  (bar_avmm_byteenable),
    .bar_avmm_burstcount  (bar_avmm_burstcount),
    .bar_avmm_waitrequest (bar_avmm_waitrequest),
    .bar_avmm_response    (bar_avmm_response),
    .bar_avmm_writeresponsevalid (bar_avmm_writeresponsevalid)
  );

  intel_cxl_tx_crdt_intf u_tx_crdt (
    .clk                       (clk),
    .rst_n                     (rst_n),
    .tx_st_hcrdt_update_i      (tx_hcrdt_update),
    .tx_st_hcrdt_update_cnt_i  (tx_hcrdt_update_cnt),
    .tx_st_hcrdt_init_i        (tx_hcrdt_init),
    .tx_st_hcrdt_init_ack_o    (tx_hcrdt_init_ack),
    .tx_st_dcrdt_update_i      (tx_dcrdt_update),
    .tx_st_dcrdt_update_cnt_i  (tx_dcrdt_update_cnt),
    .tx_st_dcrdt_init_i        (tx_dcrdt_init),
    .tx_st_dcrdt_init_ack_o    (tx_dcrdt_init_ack),
    .pio_tx_st_ready_i         (tx_ready),
    .bam_tx_signal_ready_o     (pio_txc_ready),
    .tx_hdr_i                  (tx_hdr_len),
    .tx_hdr_valid_i            (tx_hdr_valid),
    .tx_hdr_type_i             (tx_hdr_type),
    .dc_tx_hdr_valid_i         (1'b0),
    .tx_p_data_counter         (tx_p_data_counter),
    .tx_np_data_counter        (tx_np_data_counter),
    .tx_cpl_data_counter       (tx_cpl_data_counter),
    .tx_p_header_counter       (tx_p_header_counter),
    .tx_np_header_counter      (tx_np_header_counter),
    .tx_cpl_header_counter     (tx_cpl_header_counter)
  );

  intel_cxl_tx_tlp_fifos u_tx_tlp_fifos (
    .clk                         (clk),
    .rst                         (rst_n),
    .ip_tx_ready                 (tx_ready),
    .afu_pio_select              (1'b0),
    .afu_tx_st_dvalid            (1'b0),
    .afu_tx_st_sop               (1'b0),
    .afu_tx_st_eop               (1'b0),
    .afu_tx_st_passthrough       (1'b0),
    .afu_tx_st_data              (512'b0),
    .afu_tx_st_hdr               (128'b0),
    .wr_last                     (1'b0),
    .afu_tx_st_hvalid            (1'b0),
    .default_config_txc_eop      (default_config_txc_eop),
    .default_config_txc_header   (default_config_txc_header_update),
    .default_config_txc_payload  (default_config_txc_payload_wide[255:0]),
    .default_config_txc_sop      (default_config_txc_sop),
    .default_config_txc_valid    (default_config_txc_valid),
    .pio_txc_eop                 (pio_txc_eop),
    .pio_txc_header              (pio_txc_header_update),
    .pio_txc_payload             (pio_txc_payload),
    .pio_txc_sop                 (pio_txc_sop),
    .pio_txc_valid               (pio_txc_valid),
    .np_ca_rx_sop                (np_ca_rx_sop),
    .np_ca_rx_eop                (np_ca_rx_eop),
    .np_ca_rx_hvalid             (np_ca_rx_hvalid),
    .np_ca_rx_dvalid             (np_ca_rx_dvalid),
    .np_ca_rx_header             (np_ca_rx_header),
    .np_ca_rx_data               (np_ca_rx_data),
    .tx_p_data_counter           (tx_p_data_counter),
    .tx_np_data_counter          (tx_np_data_counter),
    .tx_cpl_data_counter         (tx_cpl_data_counter),
    .tx_p_header_counter         (tx_p_header_counter),
    .tx_np_header_counter        (tx_np_header_counter),
    .tx_cpl_header_counter       (tx_cpl_header_counter),
    .p_tlp_sent_tag              (),
    .p_tlp_sent_tag_valid        (),
    .wr_tlp_fifo_empty           (wr_tlp_fifo_empty),
    .wr_tlp_fifo_almost_full     (wr_tlp_fifo_almost_full),
    .rd_tlp_fifo_almost_full     (rd_tlp_fifo_almost_full),
    .avst4to1_np_hdr_crd_pop     (avst4to1_np_hdr_crd_pop),
    .tx_st0_dvalid               (tx_dvalid[0]),
    .tx_st0_sop                  (tx_sop[0]),
    .tx_st0_eop                  (tx_eop[0]),
    .tx_st0_passthrough          (),
    .tx_st0_data                 (tx_data[0]),
    .tx_st0_data_parity          (tx_data_parity[0]),
    .tx_st0_hdr                  (tx_hdr[0]),
    .tx_st0_hdr_parity           (tx_hdr_parity[0]),
    .tx_st0_hvalid               (tx_hvalid[0]),
    .tx_st0_prefix               (tx_prefix_nibble0),
    .tx_st0_prefix_parity        (tx_prefix_parity[0]),
    .tx_st0_RSSAI_prefix         (),
    .tx_st0_RSSAI_prefix_parity  (),
    .tx_st0_pvalid               (tx_pvalid_pair[0]),
    .tx_st0_vfactive             (),
    .tx_st0_vfnum                (),
    .tx_st0_pfnum                (),
    .tx_st0_chnum                (),
    .tx_st0_empty                (tx_empty[0]),
    .tx_st0_misc_parity          (tx_misc_parity[0]),
    .tx_st1_dvalid               (tx_dvalid[1]),
    .tx_st1_sop                  (tx_sop[1]),
    .tx_st1_eop                  (tx_eop[1]),
    .tx_st1_passthrough          (),
    .tx_st1_data                 (tx_data[1]),
    .tx_st1_data_parity          (tx_data_parity[1]),
    .tx_st1_hdr                  (tx_hdr[1]),
    .tx_st1_hdr_parity           (tx_hdr_parity[1]),
    .tx_st1_hvalid               (tx_hvalid[1]),
    .tx_st1_prefix               (tx_prefix_nibble1),
    .tx_st1_prefix_parity        (tx_prefix_parity[1]),
    .tx_st1_RSSAI_prefix         (),
    .tx_st1_RSSAI_prefix_parity  (),
    .tx_st1_pvalid               (tx_pvalid_pair[1]),
    .tx_st1_vfactive             (),
    .tx_st1_vfnum                (),
    .tx_st1_pfnum                (),
    .tx_st1_chnum                (),
    .tx_st1_empty                (tx_empty[1]),
    .tx_st1_misc_parity          (tx_misc_parity[1]),
    .tx_st2_dvalid               (tx_dvalid[2]),
    .tx_st2_sop                  (tx_sop[2]),
    .tx_st2_eop                  (tx_eop[2]),
    .tx_st2_passthrough          (),
    .tx_st2_data                 (tx_data[2]),
    .tx_st2_data_parity          (tx_data_parity[2]),
    .tx_st2_hdr                  (tx_hdr[2]),
    .tx_st2_hdr_parity           (tx_hdr_parity[2]),
    .tx_st2_hvalid               (tx_hvalid[2]),
    .tx_st2_prefix               (tx_prefix_bit2),
    .tx_st2_prefix_parity        (tx_prefix_parity[2]),
    .tx_st2_RSSAI_prefix         (),
    .tx_st2_RSSAI_prefix_parity  (),
    .tx_st2_pvalid               (tx_pvalid_pair[2]),
    .tx_st2_vfactive             (),
    .tx_st2_vfnum                (),
    .tx_st2_pfnum                (),
    .tx_st2_chnum                (),
    .tx_st2_empty                (tx_empty[2]),
    .tx_st2_misc_parity          (tx_misc_parity[2]),
    .tx_st3_dvalid               (tx_dvalid[3]),
    .tx_st3_sop                  (tx_sop[3]),
    .tx_st3_eop                  (tx_eop[3]),
    .tx_st3_passthrough          (),
    .tx_st3_data                 (tx_data[3]),
    .tx_st3_data_parity          (tx_data_parity[3]),
    .tx_st3_hdr                  (tx_hdr[3]),
    .tx_st3_hdr_parity           (tx_hdr_parity[3]),
    .tx_st3_hvalid               (tx_hvalid[3]),
    .tx_st3_prefix               (tx_prefix_nibble3),
    .tx_st3_prefix_parity        (tx_prefix_parity[3]),
    .tx_st3_RSSAI_prefix         (),
    .tx_st3_RSSAI_prefix_parity  (),
    .tx_st3_pvalid               (tx_pvalid_pair[3]),
    .tx_st3_vfactive             (),
    .tx_st3_vfnum                (),
    .tx_st3_pfnum                (),
    .tx_st3_chnum                (),
    .tx_st3_empty                (tx_empty[3]),
    .tx_st3_misc_parity          (tx_misc_parity[3])
  );

endmodule
