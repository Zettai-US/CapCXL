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
  parameter bit NATIVE_MEMORY = 1'b0,
  parameter bit OBJECT_DIRECTORY = 1'b0,
  parameter bit MAPPING_WINDOWS = 1'b0,
  parameter logic [63:0] MEMORY_BYTES = 64'h1_0000_0000
) (
  input  logic         clk,
  input  logic         rst_n,

  input logic memory_ready, memory_idle,
  input logic [9:0] memory_status,
  input logic [63:0] cafu_trace,
  output logic memory_pause, memory_hdm_enable,
  output logic [63:0] memory_base, memory_size,
  output logic [255:0] memory_cap,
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
  localparam logic [21:0] SAT_CFG_BYTES        = 22'h2000; // 256 x 32-byte entries

  localparam logic [21:0] CAPCXL_ID_ADDR       = 22'h1C0FF0;
  localparam logic [21:0] CAPCXL_CAPS_ADDR     = 22'h1C0FF8;
  localparam logic [63:0] CAPCXL_ID            = 64'h43415043584C0001;
  localparam logic [63:0] CAPCXL_CAPS          = 64'h000000000000000F;

  localparam logic [31:0] CXL_CM_CAP_ARRAY_HDR = 32'h0111_0001;
  localparam logic [31:0] CXL_CM_HDM_CAP_ENTRY = 32'hF000_0005;
  localparam logic [31:0] CXL_HDM_CAP          = 32'h0000_0000;

  localparam logic [31:0] DVSEC_FBCAP_HDR2     = 32'hC2DF_0000;
  localparam logic [31:0] DVSEC_FBCTRL2_READY  = 32'h8000_0000;

  // Native CXL device capability at the next pointer supplied by R-tile.
  // Mem/IO, one legacy range, software init; no unsupported cache/reset claims.
  localparam logic [31:0] NATIVE_DVSEC_CAP = 32'h0016_0000;
  logic [31:0] dvsec_control, dvsec_base_low, dvsec_base_high;
  logic dvsec_lock, policy_write_error;
  wire dvsec_sel = NATIVE_MEMORY && ip_address >= 22'hf00 && ip_address < 22'hf38;
  wire policy_sel = NATIVE_MEMORY && ip_address >= 22'h1c3000 && ip_address < 22'h1c3040;
  wire policy_mutable = memory_pause && memory_idle;
  // Qualify a policy write against the live drain condition at acceptance,
  // then commit through local byte enables. This keeps backend-idle reduction
  // out of the 256-bit capability register's enable fanout. A subsequent
  // resume cannot admit traffic before this one-cycle commit has completed.
  logic [31:0] policy_cap_we_q;
  logic [63:0] policy_cap_data_q;
  logic [255:0] policy_cap_readback;
  always_ff @(posedge clk) policy_cap_data_q <= ip_writedata;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      policy_cap_we_q <= '0;
      memory_cap <= '0;
    end else begin
      for (int byte_index=0; byte_index<32; byte_index++) begin
        policy_cap_we_q[byte_index] <= NATIVE_MEMORY && ip_write && policy_sel &&
          ip_address[5] && policy_mutable && ip_address[4:3] == 2'(byte_index/8) &&
          ip_byteenable[byte_index%8];
        if (policy_cap_we_q[byte_index])
          memory_cap[byte_index*8 +: 8] <= policy_cap_data_q[(byte_index%8)*8 +: 8];
      end
    end
  end
  always_comb begin
    // Read-after-write observes an already accepted pending write; a read
    // simultaneous with a new write still observes the previous value.
    policy_cap_readback = memory_cap;
    for (int byte_index=0; byte_index<32; byte_index++)
      if (policy_cap_we_q[byte_index])
        policy_cap_readback[byte_index*8 +: 8] = policy_cap_data_q[(byte_index%8)*8 +: 8];
  end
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
`ifdef CAPCXL_DAX_ABLATION
  localparam logic [63:0] LAB_DAX_CAPS = 64'h100;
`else
  localparam logic [63:0] LAB_DAX_CAPS = 64'h0;
`endif
  wire hdm_sel      = (ip_address >= CXL_HDM_BASE_LIVE && ip_address < (CXL_HDM_BASE_LIVE + 22'h40)) ||
                      (ip_address >= CXL_HDM_BASE_REF  && ip_address < (CXL_HDM_BASE_REF  + 22'h40));
  wire cap_sel      = live_cap_sel || ref_cap_sel;
  wire ceu_sel      = !dvsec_sel && !capcxl_id_sel && !capcxl_caps_sel &&
                      ((ip_address >= CEU_BASE && ip_address < (CEU_BASE + 22'h1000)) ||
                       (ip_address >= LEGACY_CEU_BASE && ip_address < (LEGACY_CEU_BASE + 22'h1000)));
  wire sat_sel      = (ip_address >= SAT_BASE && ip_address < (SAT_BASE + SAT_CFG_BYTES)) ||
                      (ip_address >= LEGACY_SAT_BASE && ip_address < (LEGACY_SAT_BASE + SAT_CFG_BYTES));

  wire [11:0] cap_off = live_cap_sel ?
                        ip_address[11:0] :
                        (ref_cap_sel ? ip_address[11:0] : 12'h000);
  wire [5:0] hdm_off = ip_address[5:0] -
                       (ip_address[21:12] == CXL_HDM_BASE_LIVE[21:12] ?
                        CXL_HDM_BASE_LIVE[5:0] : CXL_HDM_BASE_REF[5:0]);

  // Respect each byte lane. A normal aligned 32-bit access to +4 arrives
  // at +0 with byteenable=f0 and its data in bits 63:32 (Intel AVMM contract).
  // Full-width accesses update both dwords; disabled bytes retain their value.
  function automatic logic [31:0] merge_hdm_write(
    input logic [31:0] old_value, input logic [5:0] word_offset,
    input logic [5:0] access_offset, input logic [63:0] data, input logic [7:0] be
  );
    logic [31:0] value;
    value = old_value;
    for (int b = 0; b < 4; b++) begin
      if (access_offset == word_offset && be[b])
        value[b*8 +: 8] = data[b*8 +: 8];
      if (({1'b0, access_offset} + 7'd4) == {1'b0, word_offset} && be[b+4])
        value[b*8 +: 8] = data[(b+4)*8 +: 8];
    end
    return value;
  endfunction
  wire [31:0] gbl_write = merge_hdm_write(hdm_gbl_ctrl, 6'h04, hdm_off, ip_writedata, ip_byteenable);
  wire [31:0] ctrl_write = merge_hdm_write(hdm_ctrl, 6'h20, hdm_off, ip_writedata, ip_byteenable);

  wire [31:0] fbctrl_status = NATIVE_MEMORY ? dvsec_control :
    (32'h0000_0002 | {29'b0, hdm_gbl_ctrl[1], 2'b00});
  assign cafu2ip_csr0_cfg_if = NATIVE_MEMORY ?
    {NATIVE_DVSEC_CAP, 32'h8000_0000, fbctrl_status} :
    {DVSEC_FBCAP_HDR2, DVSEC_FBCTRL2_READY, fbctrl_status};
  assign memory_base = hdm_gbl_ctrl[1] ? {hdm_base_high, hdm_base_low} :
    {dvsec_base_high, dvsec_base_low};
  assign memory_size = hdm_gbl_ctrl[1] ? {hdm_size_high, hdm_size_low} : MEMORY_BYTES;
  assign memory_hdm_enable = NATIVE_MEMORY && memory_ready && dvsec_control[2] &&
    (hdm_gbl_ctrl[1] ? hdm_ctrl[10] : (memory_base != 0));
  wire [31:0] dvsec_write_control = merge_hdm_write(dvsec_control, 6'h0c,
    ip_address[5:0], ip_writedata, ip_byteenable);
  wire [31:0] dvsec_write_lock = merge_hdm_write({31'b0,dvsec_lock}, 6'h14,
    ip_address[5:0], ip_writedata, ip_byteenable);
  wire [64:0] programmed_limit = {1'b0,hdm_base_high,hdm_base_low} +
    {1'b0,hdm_size_high,hdm_size_low};
  wire commit_legal = hdm_base_low[27:0] == 0 && hdm_size_low[27:0] == 0 &&
    {hdm_size_high,hdm_size_low} != 0 && {hdm_size_high,hdm_size_low} <= MEMORY_BYTES &&
    hdm_base_high[31:20] == 0 && programmed_limit <= (65'd1 << 52) &&
    ctrl_write[7:0] == 0 && {hdm_dpa_high,hdm_dpa_low} == 0;

  // CEU occupies 4 KiB. SAT occupies 8 KiB at local 0x1000..0x2fff:
  // preserve both page bits so entries 128..255 do not alias entries 0..127.
  // Both host aliases have the same low 14 address bits. The selected slave
  // consumes the address only when its read or write strobe is asserted.
  assign ceu_address    = {4'b0000, ip_address[11:0]};
  assign ceu_read       = ip_read  && ceu_sel;
  assign ceu_write      = ip_write && ceu_sel;
  assign ceu_writedata  = ip_writedata;
  assign ceu_byteenable = ip_byteenable;

  assign sat_address   = {2'b00, ip_address[13:0]};
  assign sat_read      = ip_read  && sat_sel;
  assign sat_write     = ip_write && sat_sel && (!NATIVE_MEMORY || policy_mutable);
  assign sat_writedata = ip_writedata;

  assign ip_waitrequest = ceu_sel ? ceu_waitrequest :
                          sat_sel ? sat_waitrequest :
                          1'b0;

  always_comb begin
    ip_readdata = 64'h0;

    if (dvsec_sel) begin
      case (ip_address[5:3])
        0: ip_readdata = {32'h0381_1e98, 32'h0001_0023}; // DVSEC ID 0, end of chain
        1: ip_readdata = {dvsec_control, NATIVE_DVSEC_CAP};
        2: ip_readdata = {31'b0,dvsec_lock,32'h8000_0000};
        3: ip_readdata = {MEMORY_BYTES[31:28],26'b0,memory_ready,1'b1,MEMORY_BYTES[63:32]};
        4: ip_readdata = {dvsec_base_low,dvsec_base_high};
        default: ip_readdata = 0;
      endcase
    end else if (policy_sel) begin
      case (ip_address[5:3])
        0: ip_readdata = {59'b0,memory_hdm_enable,memory_ready,policy_write_error,memory_idle,memory_pause};
        1: ip_readdata = MEMORY_BYTES;
        2: ip_readdata = memory_base;
        3: ip_readdata = memory_size;
        4: ip_readdata = policy_cap_readback[63:0];
        5: ip_readdata = policy_cap_readback[127:64];
        6: ip_readdata = policy_cap_readback[191:128];
        7: ip_readdata = policy_cap_readback[255:192];
      endcase
    end else if (NATIVE_MEMORY && ip_address == 22'h1c3040) begin
      // Read-only diagnostic revision 1. Each five-bit channel is the
      // actual mc_top status: fail, success, reset, PLL locked, RAM init.
      ip_readdata = {32'h20261011, 16'h0001, 6'b0, memory_status};
    end else if (NATIVE_MEMORY && ip_address == 22'h1c3048) begin
      ip_readdata = cafu_trace;
    end else if (capcxl_id_sel) begin
      ip_readdata = NATIVE_MEMORY ? (MAPPING_WINDOWS ? 64'h43415043584c0004 :
        (OBJECT_DIRECTORY ? 64'h43415043584c0003 : 64'h43415043584c0002)) : CAPCXL_ID;
    end else if (capcxl_caps_sel) begin
`ifdef CAPCXL_CEU_ABLATION
      // Bit 5 advertises the lab-only CEU comparison switch (cap bit 198).
      ip_readdata = NATIVE_MEMORY ? ((OBJECT_DIRECTORY ? 64'h7f : 64'h3f) |
        (MAPPING_WINDOWS ? 64'h80 : 64'h0) | LAB_DAX_CAPS) : CAPCXL_CAPS;
`else
      ip_readdata = NATIVE_MEMORY ? ((OBJECT_DIRECTORY ? 64'h5f : 64'h1f) |
        (MAPPING_WINDOWS ? 64'h80 : 64'h0) | LAB_DAX_CAPS) : CAPCXL_CAPS;
`endif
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

  // The HDM windows cannot select either stalled external slave.
  // Keep external waitrequest decoding out of the local write-enable path.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      hdm_gbl_ctrl  <= 32'h0;
      hdm_base_low  <= 32'h0;
      hdm_base_high <= 32'h0;
      hdm_size_low  <= 32'h0;
      hdm_size_high <= 32'h0;
      hdm_ctrl      <= NATIVE_MEMORY ? 32'h1000 : 32'h0;
      hdm_dpa_low   <= 32'h0;
      hdm_dpa_high  <= 32'h0;
    end else if (ip_write && hdm_sel && (!NATIVE_MEMORY || policy_mutable)) begin
      hdm_gbl_ctrl <= {30'h0, gbl_write[1], 1'b0};
      if (!NATIVE_MEMORY || !hdm_ctrl[10]) begin
        hdm_base_low <= merge_hdm_write(hdm_base_low, 6'h10, hdm_off, ip_writedata, ip_byteenable);
        hdm_base_high <= merge_hdm_write(hdm_base_high, 6'h14, hdm_off, ip_writedata, ip_byteenable);
        hdm_size_low <= merge_hdm_write(hdm_size_low, 6'h18, hdm_off, ip_writedata, ip_byteenable);
        hdm_size_high <= merge_hdm_write(hdm_size_high, 6'h1c, hdm_off, ip_writedata, ip_byteenable);
        hdm_dpa_low <= merge_hdm_write(hdm_dpa_low, 6'h24, hdm_off, ip_writedata, ip_byteenable);
        hdm_dpa_high <= merge_hdm_write(hdm_dpa_high, 6'h28, hdm_off, ip_writedata, ip_byteenable);
      end
      if (!NATIVE_MEMORY)
        hdm_ctrl <= {19'h0, ctrl_write[12], 1'b0, ctrl_write[9], ctrl_write[9:0]};
      else if (!(hdm_ctrl[10] && hdm_ctrl[8]) &&
               ((hdm_off == 6'h20 && |ip_byteenable[3:0]) ||
                (hdm_off == 6'h1c && |ip_byteenable[7:4]))) begin
        if (!hdm_ctrl[10])
          hdm_ctrl <= {19'b0, 1'b1, ctrl_write[9] && !commit_legal,
                       ctrl_write[9] && commit_legal, ctrl_write[9:0]};
        else if (!ctrl_write[9])
          hdm_ctrl <= hdm_ctrl & ~32'h600;
      end
    end
  end

  // Management CSR is privileged by host ownership of the PCI BAR. There is
  // one physical host on this endpoint; this is not a per-process identity.
  // Pause -> drain BOTH slices -> update -> resume. Rejected updates latch an
  // error, rather than racing live requests or silently widening authority.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      memory_pause <= 1;
      policy_write_error <= 0;
      dvsec_control <= 32'h2;
      dvsec_lock <= 0;
      dvsec_base_low <= 0;
      dvsec_base_high <= 0;
    end else if (NATIVE_MEMORY && ip_write) begin
      if (policy_sel && ip_address[5:3] == 0 && ip_byteenable[0]) begin
        memory_pause <= ip_writedata[0];
        if (ip_writedata[2]) policy_write_error <= 0;
      end
      if (policy_sel && ip_address[5]) begin
        if (!policy_mutable) policy_write_error <= 1;
      end
      if ((sat_sel || hdm_sel) && !policy_mutable) policy_write_error <= 1;
      if (dvsec_sel) begin
        // Config Lock is sticky until reset, including Mem Enable and range.
        if (!dvsec_lock) begin
          dvsec_control <= 32'h2 | (dvsec_write_control & 32'h4);
          dvsec_lock <= dvsec_write_lock[0];
          dvsec_base_high <= merge_hdm_write(dvsec_base_high,6'h20,ip_address[5:0],ip_writedata,ip_byteenable) & 32'h000f_ffff;
          dvsec_base_low <= merge_hdm_write(dvsec_base_low,6'h24,ip_address[5:0],ip_writedata,ip_byteenable) & 32'hf000_0000;
        end
      end
    end
  end
endmodule
