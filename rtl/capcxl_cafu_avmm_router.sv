//------------------------------------------------------------------------------
// CapCXL CAFU Avalon-MM router and minimal HDM CSR shim
//------------------------------------------------------------------------------
// The imported CXL IP exposes host BAR CSR traffic on ip2cafu_avmm.  The
// Linux CXL stack programs the component HDM decoder through this path before
// it will register a CXL.mem endpoint.  CapCXL-specific CEU/SAT CSRs therefore
// must not consume the whole CAFU window.
//------------------------------------------------------------------------------

`timescale 1ns/1ps

module capcxl_cafu_avmm_router #(
  parameter bit PRIVATE_CSR_ENABLE = 1'b1
) (
  input  logic         clk,
  input  logic         rst_n,

  output logic [95:0]  cafu2ip_csr0_cfg_if,
  input  logic [6:0]   ip2cafu_csr0_cfg_if,

  input  logic [21:0]  ip_address,
  input  logic         ip_read,
  input  logic         ip_write,
  input  logic [63:0]  ip_writedata,
  input  logic [7:0]   ip_byteenable,
  output logic         ip_waitrequest,
  output logic [63:0]  ip_readdata,
  output logic         ip_readdatavalid,

  output logic [15:0]  ceu_address,
  output logic         ceu_read,
  output logic         ceu_write,
  output logic [63:0]  ceu_writedata,
  output logic [7:0]   ceu_byteenable,
  input  logic [63:0]  ceu_readdata,
  input  logic         ceu_readdatavalid,
  input  logic         ceu_waitrequest,

  output logic [15:0]  sat_address,
  output logic         sat_read,
  output logic         sat_write,
  output logic [63:0]  sat_writedata,
  input  logic [63:0]  sat_readdata,
  input  logic         sat_readdatavalid,
  input  logic         sat_waitrequest
);

  localparam logic [21:0] CXL_CM_CAP_BASE_LIVE = 22'h151000;
  localparam logic [21:0] CXL_HDM_BASE_LIVE    = 22'h151F00;
  localparam logic [21:0] CXL_CM_CAP_BASE_REF  = 22'h181000;
  localparam logic [21:0] CXL_HDM_BASE_REF     = 22'h181F00;

  localparam logic [21:0] CEU_BASE             = 22'h1C0000;
  localparam logic [21:0] SAT_BASE             = 22'h1C1000;
  localparam logic [21:0] LEGACY_CEU_BASE      = 22'h000000;
  localparam logic [21:0] LEGACY_SAT_BASE      = 22'h001000;
  localparam logic [15:0] SAT_CFG_BASE         = 16'h1000;

  localparam logic [21:0] CAPCXL_ID_ADDR       = 22'h1C0FF0;
  localparam logic [21:0] CAPCXL_CAPS_ADDR     = 22'h1C0FF8;
  localparam logic [63:0] CAPCXL_ID            = 64'h43415043584C0001;
  localparam logic [63:0] CAPCXL_CAPS          = PRIVATE_CSR_ENABLE ? 64'hF : 64'h0;

  localparam logic [31:0] CXL_CM_CAP_ARRAY_HDR = 32'h0111_0001;
  localparam logic [31:0] CXL_CM_HDM_CAP_ENTRY = 32'hF000_0005;
  localparam logic [31:0] CXL_HDM_CAP          = 32'h0000_0000;

  localparam logic [31:0] DVSEC_FBCAP_HDR2     = 32'hC2DF_0000;
  localparam logic [31:0] DVSEC_FBCTRL2_READY  = 32'h8000_0000;

  logic [31:0] hdm_gbl_ctrl;
  logic [31:0] hdm_base_low;
  logic [31:0] hdm_base_high;
  logic [31:0] hdm_size_low;
  logic [31:0] hdm_size_high;
  logic [31:0] hdm_ctrl;
  logic [31:0] hdm_dpa_low;
  logic [31:0] hdm_dpa_high;

  wire live_cap_sel = ip_address[21:4] == CXL_CM_CAP_BASE_LIVE[21:4];
  wire ref_cap_sel  = ip_address[21:4] == CXL_CM_CAP_BASE_REF[21:4];
  wire capcxl_id_sel = ip_address == CAPCXL_ID_ADDR;
  wire capcxl_caps_sel = ip_address == CAPCXL_CAPS_ADDR;
  wire hdm_sel      = (ip_address >= CXL_HDM_BASE_LIVE && ip_address < (CXL_HDM_BASE_LIVE + 22'h40)) ||
                      (ip_address >= CXL_HDM_BASE_REF  && ip_address < (CXL_HDM_BASE_REF  + 22'h40));
  wire cap_sel      = live_cap_sel || ref_cap_sel;
  wire ceu_sel      = PRIVATE_CSR_ENABLE && !capcxl_id_sel && !capcxl_caps_sel &&
                      ((ip_address >= CEU_BASE && ip_address < (CEU_BASE + 22'h1000)) ||
                       (ip_address >= LEGACY_CEU_BASE && ip_address < (LEGACY_CEU_BASE + 22'h1000)));
  wire sat_sel      = PRIVATE_CSR_ENABLE &&
                     ((ip_address >= SAT_BASE && ip_address < (SAT_BASE + 22'h1000)) ||
                      (ip_address >= LEGACY_SAT_BASE && ip_address < (LEGACY_SAT_BASE + 22'h1000)));

  wire [11:0] cap_off = live_cap_sel ?
                        ip_address[11:0] :
                        (ref_cap_sel ? ip_address[11:0] : 12'h000);
  wire [5:0] hdm_off = ip_address[5:0] -
                       (ip_address[21:12] == CXL_HDM_BASE_LIVE[21:12] ?
                        CXL_HDM_BASE_LIVE[5:0] : CXL_HDM_BASE_REF[5:0]);
  wire [15:0] ceu_offset = ip_address[15:0] -
                           (ip_address >= CEU_BASE ? CEU_BASE[15:0] :
                                                     LEGACY_CEU_BASE[15:0]);
  wire [15:0] sat_offset = ip_address[15:0] -
                           (ip_address >= SAT_BASE ? SAT_BASE[15:0] :
                                                     LEGACY_SAT_BASE[15:0]);

  wire [31:0] write32 = ((|ip_byteenable[7:4]) && !(|ip_byteenable[3:0])) ?
                        ip_writedata[63:32] : ip_writedata[31:0];

  wire [31:0] fbctrl_status = 32'h0000_0002 | {29'b0, hdm_gbl_ctrl[1], 2'b00};
  assign cafu2ip_csr0_cfg_if = {DVSEC_FBCAP_HDR2, DVSEC_FBCTRL2_READY, fbctrl_status};

  assign ceu_address    = ceu_offset;
  assign ceu_read       = ip_read  && ceu_sel;
  assign ceu_write      = ip_write && ceu_sel;
  assign ceu_writedata  = ip_writedata;
  assign ceu_byteenable = ip_byteenable;

  assign sat_address   = SAT_CFG_BASE + sat_offset;
  assign sat_read      = ip_read  && sat_sel;
  assign sat_write     = ip_write && sat_sel;
  assign sat_writedata = ip_writedata;

  assign ip_waitrequest = ceu_sel ? ceu_waitrequest :
                          sat_sel ? sat_waitrequest :
                          1'b0;

  always_comb begin
    ip_readdata = 64'h0;

    if (capcxl_id_sel) begin
      ip_readdata = CAPCXL_ID;
    end else if (capcxl_caps_sel) begin
      ip_readdata = CAPCXL_CAPS;
    end else if (cap_sel) begin
      unique case (cap_off[11:3])
        9'h000: ip_readdata = {CXL_CM_HDM_CAP_ENTRY, CXL_CM_CAP_ARRAY_HDR};
        default: ip_readdata = 64'h0;
      endcase
    end else if (hdm_sel) begin
      unique case (hdm_off[5:3])
        3'h0: ip_readdata = {hdm_gbl_ctrl, CXL_HDM_CAP};
        3'h2: ip_readdata = {hdm_base_high, hdm_base_low};
        3'h3: ip_readdata = {hdm_size_high, hdm_size_low};
        3'h4: ip_readdata = {hdm_dpa_low, hdm_ctrl};
        3'h5: ip_readdata = {32'h0, hdm_dpa_high};
        default: ip_readdata = 64'h0;
      endcase
    end else if (ceu_sel) begin
      ip_readdata = ceu_readdata;
    end else if (sat_sel) begin
      ip_readdata = sat_readdata;
    end
  end

  always_comb begin
    ip_readdatavalid = ip_read && !ip_waitrequest;
    if (ceu_sel)
      ip_readdatavalid = ceu_readdatavalid;
    else if (sat_sel)
      ip_readdatavalid = sat_readdatavalid;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      hdm_gbl_ctrl  <= 32'h0;
      hdm_base_low  <= 32'h0;
      hdm_base_high <= 32'h0;
      hdm_size_low  <= 32'h0;
      hdm_size_high <= 32'h0;
      hdm_ctrl      <= 32'h0;
      hdm_dpa_low   <= 32'h0;
      hdm_dpa_high  <= 32'h0;
    end else if (ip_write && hdm_sel && !ip_waitrequest) begin
      unique case (hdm_off)
        6'h04: hdm_gbl_ctrl <= {30'h0, write32[1], 1'b0};
        6'h10: hdm_base_low <= write32;
        6'h14: hdm_base_high <= write32;
        6'h18: hdm_size_low <= write32;
        6'h1C: hdm_size_high <= write32;
        6'h20: begin
          hdm_ctrl <= {19'h0, write32[12], 1'b0, write32[9] | hdm_ctrl[10],
                       write32[9], write32[8], write32[7:0]};
        end
        6'h24: hdm_dpa_low <= write32;
        6'h28: hdm_dpa_high <= write32;
        default: begin
        end
      endcase
    end
  end

endmodule
