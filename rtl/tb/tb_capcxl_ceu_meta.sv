`timescale 1ns/1ps
// CEU metadata tag-table + token-indexed shadow file testbench.
// Final line on success: "PASS: capcxl_ceu_meta"
module tb_capcxl_ceu_meta;
  import capcxl_pkg::*;

  logic                        clk;
  logic                        rst_n;

  logic                        req_valid;
  logic [PHYS_ADDR_WIDTH-1:0] req_addr;
  logic                        req_is_cxl;
  logic [2:0]                  req_access_type;
  logic                        req_ready;
  logic                        rsp_valid;
  logic [PHYS_ADDR_WIDTH-1:0] rsp_addr;
  logic                        rsp_fault;
  ceu_status_t                 rsp_status;
  logic                        rsp_ready;

  logic [15:0]                 avmm_address;
  logic                        avmm_read;
  logic                        avmm_write;
  logic [63:0]                 avmm_writedata;
  logic [7:0]                  avmm_byteenable;
  logic [63:0]                 avmm_readdata;
  logic                        avmm_readdatavalid;
  logic                        avmm_waitrequest;

  logic [XOR_KEY_WIDTH-1:0]   spdm_derived_key;
  logic                        spdm_key_valid;
  logic                        fault_irq;

  shadow_reg_entry_t           shadow_regs [SHADOW_REG_COUNT];

  int pass_count;
  int fail_count;

  // Scenario constants
  localparam logic [5:0]  TOKEN  = 6'd9;
  localparam logic [5:0]  KEY    = 6'h15;
  localparam logic [5:0]  LAMVAL = TOKEN ^ KEY;
  localparam logic [63:0] OBJ    = 64'h0000_0001_0000_1000;
  localparam logic [63:0] OBJEND = OBJ + 64'h400;
  localparam logic [63:0] PAGE   = OBJ & ~64'hfff;

  // Hash of the 4KB page number - must match the CEU meta_hash.
  function automatic logic [11:0] tb_hash(input logic [63:0] addr);
    tb_hash = addr[51:40] ^ addr[39:28] ^ addr[27:16];
  endfunction

`ifdef CAPCXL_PIPELINE_CEU
  localparam bit PIPELINED = 1;
`else
  localparam bit PIPELINED = 0;
`endif
  capability_extension_unit #(.PIPELINE_MMIO(PIPELINED)) dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic check(input string name, input logic cond);
    if (cond) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  task automatic wr(input logic [15:0] a, input logic [63:0] d);
    @(negedge clk);
    avmm_address = a; avmm_writedata = d;
    avmm_write = 1'b1; avmm_read = 1'b0;
    @(posedge clk);
    @(negedge clk);
    avmm_write = 1'b0;
    if (PIPELINED) begin
      avmm_address = '1; avmm_writedata = '1;
      @(posedge clk); #1;
    end
  endtask

  // Issue one LAM-tagged access; returns fault + status + rsp_addr.
  // The CEU registers the request at the first posedge and its stage-2
  // outputs are combinational on the registered stage, so the response
  // is sampled immediately after that edge.
  task automatic access(input logic [63:0] a, input logic [2:0] atype,
                        output logic fault, output ceu_status_t sts,
                        output logic [63:0] ra);
    @(negedge clk);
    req_valid = 1'b1;
    req_addr = a | (64'(LAMVAL) << LAM_BIT_LO);
    req_is_cxl = 1'b1;
    req_access_type = atype;
    rsp_ready = 1'b1;
    @(posedge clk);
    #1;
    fault = rsp_fault;
    sts   = rsp_status;
    ra    = rsp_addr;
    @(negedge clk);
    req_valid = 1'b0;
    rsp_ready = 1'b0;
  endtask

  // Commit a meta entry for [OBJ, OBJEND) on PAGE: doorbells are
  // issued inline at each use site below.

  logic        f;
  ceu_status_t s;
  logic [63:0] ra;

  initial begin
    rst_n = 1'b0;
    req_valid = 1'b0; req_addr = '0; req_is_cxl = 1'b0;
    req_access_type = '0; rsp_ready = 1'b0;
    avmm_address = '0; avmm_read = 1'b0; avmm_write = 1'b0;
    avmm_writedata = '0; avmm_byteenable = 8'hff;
    spdm_derived_key = '0; spdm_key_valid = 1'b0;
    repeat (4) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    // 1. Provision the bootstrap key.
    wr(MMIO_CEU_TOKEN_IN[15:0], KEY);
    wr(MMIO_CEU_CMD[15:0], CEU_CMD_SET_KEY);

    // 2. Legacy shadow entry: token-indexed slot covers the whole
    //    two-page region [PAGE, PAGE+0x2000) with RW.
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 0,  PAGE);
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 8,  PAGE + 64'h2000);
    wr(MMIO_SHADOW_BASE + TOKEN * 32 + 16,
       {50'b0, 1'b1, 1'b1, 3'b0, 3'b011, TOKEN}); // valid|cbit|RW

    // 3. Metadata tag entry: exact object bounds [OBJ, OBJEND), RW.
    wr(MMIO_META_PAGE,  PAGE);
    wr(MMIO_META_BASE,  OBJ);
    wr(MMIO_META_BOUND, OBJEND);
    wr(MMIO_META_CTRL, (64'(TOKEN) << 24) | (64'd3 << 16) |
                       (64'd1 << 15) | 64'(tb_hash(PAGE)));

    // 4. In-bounds access passes with the C-bit set.
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("in-bounds tagged access passes", !f);
    check("c-bit set on pass", ra[CBIT_POS] == 1'b1);

    // 5. Out-of-bounds within the same page (meta bounds violated,
    //    shadow bounds still fine) must FAULT with BOUNDS.
    access(OBJEND + 64'h10, 3'b011, f, s, ra);
    check("meta bounds violation faults", f);
    check("bounds status", s == CEU_STS_BOUNDS);

    // 6. Wrong page: tag-table miss with tag_miss_pass=1 (reset
    //    value) falls through to the shadow check -> passes.
    access(PAGE + 64'h1800, 3'b011, f, s, ra);
    check("tag miss falls through to shadow (pass mode)", !f);

    // 7. Strict mode: the same wrong-page access must FAULT.
    wr(MMIO_META_CFG, 64'd0); // tag_miss_pass = 0
    access(PAGE + 64'h1800, 3'b011, f, s, ra);
    check("tag miss faults in strict mode", f);
    wr(MMIO_META_CFG, 64'd1); // restore pass mode

    // 8. Permission: write-only meta entry rejects a read.
    wr(MMIO_META_PAGE,  PAGE);
    wr(MMIO_META_BASE,  OBJ);
    wr(MMIO_META_BOUND, OBJEND);
    wr(MMIO_META_CTRL, (64'(TOKEN) << 24) | (64'd2 << 16) |
                       (64'd1 << 15) | 64'(tb_hash(PAGE))); // W only
    access(OBJ + 64'h8, 3'b001, f, s, ra); // read
    check("perm violation faults", f);
    check("perm status", s == CEU_STS_PERM);

    // 9. Clear doorbell invalidates the entry: same address now falls
    //    through to the shadow check and passes again.
    wr(MMIO_META_CTRL, (64'd0 << 24) | (64'd0 << 16) |
                       (64'd0 << 15) | 64'(tb_hash(PAGE)));
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("cleared meta entry falls back to shadow", !f);

    // 10. Token revocation kills the object.
    wr(MMIO_CEU_TOKEN_IN[15:0], LAMVAL);
    wr(MMIO_CEU_ADDR_IN[15:0], 64'(TOKEN) << 4);
    wr(MMIO_CEU_CMD[15:0], CEU_CMD_REVOKE);
    access(OBJ + 64'h10, 3'b011, f, s, ra);
    check("revoked token faults", f);
    check("revoked status", s == CEU_STS_REVOKED);

    if (fail_count == 0)
      $display("PASS: capcxl_ceu_meta");
    else
      $display("FAIL: capcxl_ceu_meta (%0d)", fail_count);
    $finish;
  end

endmodule
