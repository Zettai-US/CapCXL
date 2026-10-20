module miter(input clk,input [15:0] avmm_address,output equal);
 parameter PIPELINE_MMIO=1;
 localparam SHADOW_REG_COUNT=64;
  localparam int MMIO_CEU_CMD       = 32'h0000_0000;
  localparam int MMIO_CEU_STATUS    = 32'h0000_0008;
  localparam int MMIO_CEU_TOKEN_IN  = 32'h0000_0010;
  localparam int MMIO_CEU_TOKEN_OUT = 32'h0000_0018;
  localparam int MMIO_CEU_ADDR_IN   = 32'h0000_0020;
  localparam int MMIO_CEU_ADDR_OUT  = 32'h0000_0028;
  localparam int MMIO_CEU_KEY       = 32'h0000_0030;
  localparam int MMIO_FAULT_ADDR    = 32'h0000_0038;
  localparam int MMIO_FAULT_INFO    = 32'h0000_0040;
  localparam int MMIO_REVOKE_BITMAP = 32'h0000_0080;
  localparam int MMIO_SHADOW_BASE   = 32'h0000_0100;
  localparam int MMIO_META_PAGE     = 32'h0000_0300;
  localparam int MMIO_META_BASE     = 32'h0000_0308;
  localparam int MMIO_META_BOUND    = 32'h0000_0310;
  localparam int MMIO_META_CTRL     = 32'h0000_0318;
  localparam int MMIO_META_CFG      = 32'h0000_0320;
  localparam int MMIO_SAT_BASE      = 32'h0000_1000;
 logic [15:0] csr_address;
 logic started=0;
 always @(posedge clk) started<=1;
 generate if (PIPELINE_MMIO) begin
  always @(posedge clk) csr_address<=avmm_address;
 end else begin
  assign csr_address=avmm_address;
 end endgenerate
  function automatic logic shadow_read_hit(input logic [15:0] a, input int idx);
      shadow_read_hit = a[15:5] ==
          (11'(MMIO_SHADOW_BASE >> 5) + 11'(idx));
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_CMD >> 5))
        shadow_read_hit &= a != MMIO_CEU_CMD[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_STATUS >> 5))
        shadow_read_hit &= a != MMIO_CEU_STATUS[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_IN >> 5))
        shadow_read_hit &= a != MMIO_CEU_TOKEN_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_OUT >> 5))
        shadow_read_hit &= a != MMIO_CEU_TOKEN_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_IN >> 5))
        shadow_read_hit &= a != MMIO_CEU_ADDR_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_OUT >> 5))
        shadow_read_hit &= a != MMIO_CEU_ADDR_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_ADDR >> 5))
        shadow_read_hit &= a != MMIO_FAULT_ADDR[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_INFO >> 5))
        shadow_read_hit &= a != MMIO_FAULT_INFO[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_REVOKE_BITMAP >> 5))
        shadow_read_hit &= a != MMIO_REVOKE_BITMAP[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_CFG >> 5))
        shadow_read_hit &= a != MMIO_META_CFG[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_PAGE >> 5))
        shadow_read_hit &= a != MMIO_META_PAGE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BASE >> 5))
        shadow_read_hit &= a != MMIO_META_BASE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BOUND >> 5))
        shadow_read_hit &= a != MMIO_META_BOUND[15:0];
  endfunction
  function automatic logic [12:0] dedicated_read_decode(input logic [15:0] a);
    dedicated_read_decode[0] = a == MMIO_CEU_CMD[15:0];
    dedicated_read_decode[1] = a == MMIO_CEU_STATUS[15:0];
    dedicated_read_decode[2] = a == MMIO_CEU_TOKEN_IN[15:0];
    dedicated_read_decode[3] = a == MMIO_CEU_TOKEN_OUT[15:0];
    dedicated_read_decode[4] = a == MMIO_CEU_ADDR_IN[15:0];
    dedicated_read_decode[5] = a == MMIO_CEU_ADDR_OUT[15:0];
    dedicated_read_decode[6] = a == MMIO_FAULT_ADDR[15:0];
    dedicated_read_decode[7] = a == MMIO_FAULT_INFO[15:0];
    dedicated_read_decode[8] = a == MMIO_REVOKE_BITMAP[15:0];
    dedicated_read_decode[9] = a == MMIO_META_CFG[15:0];
    dedicated_read_decode[10] = a == MMIO_META_PAGE[15:0];
    dedicated_read_decode[11] = a == MMIO_META_BASE[15:0];
    dedicated_read_decode[12] = a == MMIO_META_BOUND[15:0];
  endfunction
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [SHADOW_REG_COUNT-1:0] shadow_base_select, shadow_bound_select, shadow_meta_select;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [12:0] dedicated_select;
  if (PIPELINE_MMIO) begin : g_read_predecode
    always_ff @(posedge clk) begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd0;
        shadow_bound_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd1;
        shadow_meta_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd2;
      end
      dedicated_select <= dedicated_read_decode(avmm_address);
    end
  end else begin : g_read_decode_direct
    always_comb begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd0;
        shadow_bound_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd1;
        shadow_meta_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd2;
      end
      dedicated_select = dedicated_read_decode(csr_address);
    end
  end

 logic [SHADOW_REG_COUNT-1:0] shadow_read_select;
 always @* begin
    for (int idx = 0; idx < SHADOW_REG_COUNT; idx++) begin
      shadow_read_select[idx] = csr_address[15:5] ==
          (11'(MMIO_SHADOW_BASE >> 5) + 11'(idx));
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_CMD >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_CMD[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_STATUS >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_STATUS[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_IN >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_TOKEN_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_TOKEN_OUT >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_TOKEN_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_IN >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_ADDR_IN[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_CEU_ADDR_OUT >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_CEU_ADDR_OUT[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_ADDR >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_FAULT_ADDR[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_FAULT_INFO >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_FAULT_INFO[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_REVOKE_BITMAP >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_REVOKE_BITMAP[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_CFG >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_META_CFG[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_PAGE >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_META_PAGE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BASE >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_META_BASE[15:0];
      if ((11'(MMIO_SHADOW_BASE >> 5) + 11'(idx)) == 11'(MMIO_META_BOUND >> 5))
        shadow_read_select[idx] &= csr_address != MMIO_META_BOUND[15:0];
    end
 end
 wire [12:0] expected_dedicated;
 assign expected_dedicated[0] = csr_address==MMIO_CEU_CMD[15:0];
 assign expected_dedicated[1] = csr_address==MMIO_CEU_STATUS[15:0];
 assign expected_dedicated[2] = csr_address==MMIO_CEU_TOKEN_IN[15:0];
 assign expected_dedicated[3] = csr_address==MMIO_CEU_TOKEN_OUT[15:0];
 assign expected_dedicated[4] = csr_address==MMIO_CEU_ADDR_IN[15:0];
 assign expected_dedicated[5] = csr_address==MMIO_CEU_ADDR_OUT[15:0];
 assign expected_dedicated[6] = csr_address==MMIO_FAULT_ADDR[15:0];
 assign expected_dedicated[7] = csr_address==MMIO_FAULT_INFO[15:0];
 assign expected_dedicated[8] = csr_address==MMIO_REVOKE_BITMAP[15:0];
 assign expected_dedicated[9] = csr_address==MMIO_META_CFG[15:0];
 assign expected_dedicated[10] = csr_address==MMIO_META_PAGE[15:0];
 assign expected_dedicated[11] = csr_address==MMIO_META_BASE[15:0];
 assign expected_dedicated[12] = csr_address==MMIO_META_BOUND[15:0];

 assign equal = (PIPELINE_MMIO && !started) || (
 shadow_base_select == (shadow_read_select & {64{csr_address[4:3]==2'd0}}) &&
 shadow_bound_select == (shadow_read_select & {64{csr_address[4:3]==2'd1}}) &&
 shadow_meta_select == (shadow_read_select & {64{csr_address[4:3]==2'd2}}) &&
 dedicated_select == expected_dedicated);
endmodule
