//------------------------------------------------------------------------------
// Testbench for Capability Extension Unit (CEU)
//------------------------------------------------------------------------------
// Verifies:
//   1. Token verification (valid token -> C-bit set, invalid -> FAULT)
//   2. Shadow register token+base+bounds+permission checking
//   3. MMIO doorbell command interface
//   4. OS spoofing and untagged CXL attack scenarios
//------------------------------------------------------------------------------

`timescale 1ns/1ps

module tb_capability_extension_unit;

  import capcxl_pkg::*;

  logic                          clk;
  logic                          rst_n;
  logic                          req_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   req_addr;
  logic                          req_is_cxl;
  logic [2:0]                    req_access_type;
  logic                          req_ready;
  logic                          rsp_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   rsp_addr;
  logic                          rsp_fault;
  ceu_status_t                   rsp_status;
  logic                          rsp_ready;
  shadow_reg_entry_t             shadow_regs [SHADOW_REG_COUNT];

  // MMIO interface
  logic [15:0]                   avmm_address;
  logic                          avmm_read;
  logic                          avmm_write;
  logic [63:0]                   avmm_writedata;
  logic [7:0]                    avmm_byteenable;
  logic [63:0]                   avmm_readdata;
  logic                          avmm_readdatavalid;
  logic                          avmm_waitrequest;
  logic                          fault_irq;

  // SPDM key inputs
  logic [XOR_KEY_WIDTH-1:0]      spdm_derived_key;
  logic                          spdm_key_valid;

  capability_extension_unit dut (.*);

  // Clock generation
  initial clk = 0;
  always #5 clk = ~clk;

  // Test variables
  logic [XOR_KEY_WIDTH-1:0]      secret_key;
  logic [CAP_TOKEN_WIDTH-1:0]    cap_token;
  logic [LAM_TOKEN_WIDTH-1:0]    cap_lam;
  int                            pass_count;
  int                            fail_count;

  localparam logic [PHYS_ADDR_WIDTH-1:0] REGION0_BASE = 64'h0000_0000_1000_0000;
  localparam logic [PHYS_ADDR_WIDTH-1:0] REGION0_BOUND = 64'h0000_0000_1000_2000;
  localparam logic [PHYS_ADDR_WIDTH-1:0] REGION1_BASE = 64'h0000_0000_3000_0000;
  localparam logic [PHYS_ADDR_WIDTH-1:0] REGION1_BOUND = 64'h0000_0000_3000_1000;

  function automatic logic [PHYS_ADDR_WIDTH-1:0] with_lam(
    input logic [PHYS_ADDR_WIDTH-1:0] addr,
    input logic [LAM_TOKEN_WIDTH-1:0] lam
  );
    with_lam = addr;
    with_lam[LAM_BIT_HI:LAM_BIT_LO] = lam;
  endfunction

  function automatic logic [63:0] shadow_meta(
    input int idx,
    input logic [CAP_TOKEN_WIDTH-1:0] tok,
    input logic [2:0] perms
  );
    shadow_meta = {64{1'b0}};
    shadow_meta[CAP_TOKEN_WIDTH-1:0] = tok;
    shadow_meta[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH] = perms;
    shadow_meta[12] = 1'b1;              // cbit
    shadow_meta[13] = 1'b1;              // valid
    shadow_meta[19:16] = idx[3:0];       // command index
  endfunction

  task automatic mmio_write(input logic [15:0] addr, input logic [63:0] data);
    @(negedge clk);
    avmm_address    = addr;
    avmm_read       = 1'b0;
    avmm_write      = 1'b1;
    avmm_writedata  = data;
    avmm_byteenable = 8'hFF;
    @(posedge clk);
    @(negedge clk);
    avmm_write      = 1'b0;
  endtask

  task automatic mmio_read(input logic [15:0] addr, output logic [63:0] data);
    @(negedge clk);
    avmm_address = addr;
    avmm_write   = 1'b0;
    avmm_read    = 1'b1;
    @(posedge clk);
    @(negedge clk);
    avmm_read    = 1'b0;
    data = avmm_readdata;
  endtask

  task automatic set_shadow(
    input int idx,
    input logic [PHYS_ADDR_WIDTH-1:0] base,
    input logic [PHYS_ADDR_WIDTH-1:0] bound,
    input logic [CAP_TOKEN_WIDTH-1:0] tok,
    input logic [2:0] perms
  );
    mmio_write(MMIO_CEU_ADDR_IN[15:0], base);
    mmio_write(MMIO_CEU_ADDR_OUT[15:0], bound);
    mmio_write(MMIO_CEU_TOKEN_IN[15:0], shadow_meta(idx, tok, perms));
    mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_SHADOW});
    repeat(3) @(posedge clk);
  endtask

  task automatic send_request(
    input logic [PHYS_ADDR_WIDTH-1:0] addr,
    input logic [2:0] access,
    input logic is_cxl
  );
    @(negedge clk);
    req_valid       = 1'b1;
    req_addr        = addr;
    req_access_type = access;
    req_is_cxl      = is_cxl;
    @(posedge clk);
    while (!req_ready) @(posedge clk);
    @(negedge clk);
    req_valid = 1'b0;
  endtask

  task automatic wait_response;
    while (!rsp_valid) @(negedge clk);
  endtask

  task automatic check(input string name, input logic condition);
    if (condition) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  initial begin
    $display("=== CEU Testbench Start ===");
    pass_count = 0;
    fail_count = 0;

    // Initialize
    rst_n            = 0;
    req_valid        = 0;
    req_addr         = 0;
    req_is_cxl       = 0;
    req_access_type  = 0;
    rsp_ready        = 1;
    avmm_address     = 0;
    avmm_read        = 0;
    avmm_write       = 0;
    avmm_writedata   = 0;
    avmm_byteenable  = 0;
    spdm_derived_key = 0;
    spdm_key_valid   = 0;
    secret_key       = 6'h3F;
    cap_token        = 6'h12;
    cap_lam          = cap_token ^ secret_key;

    repeat(10) @(posedge clk);
    rst_n = 1;
    repeat(5) @(posedge clk);

    //------------------------------------------------------------------
    // Test 1: Set secret key via MMIO
    //------------------------------------------------------------------
    $display("\n--- Test 1: Set XOR secret key ---");
    mmio_write(MMIO_CEU_TOKEN_IN[15:0], {58'b0, secret_key});
    mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_KEY});
    repeat(3) @(posedge clk);

    begin
      logic [63:0] status;
      mmio_read(MMIO_CEU_STATUS[15:0], status);
      check("Key set returns OK", status[3:0] == CEU_STS_OK);
    end

    //------------------------------------------------------------------
    // Test 2: Program shadow register and verify valid tagged access
    //------------------------------------------------------------------
    $display("\n--- Test 2: Valid tagged access ---");
    set_shadow(0, REGION0_BASE, REGION0_BOUND, cap_token, 3'b011);

    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      logic [PHYS_ADDR_WIDTH-1:0] expected_addr;

      test_addr = with_lam(REGION0_BASE + 64'h80, cap_lam);
      expected_addr = REGION0_BASE + 64'h80;
      expected_addr[CBIT_POS] = 1'b1;

      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Valid token - no fault", !rsp_fault);
      check("Valid token - status OK", rsp_status == CEU_STS_OK);
      check("Valid token - C-bit set", rsp_addr[CBIT_POS] == 1'b1);
      check("Valid token - upper LAM bits zeroed", rsp_addr[LAM_BIT_HI:LAM_BIT_LO+1] == '0);
      check("Valid token - address stripped then protected", rsp_addr == expected_addr);
    end

    //------------------------------------------------------------------
    // Test 3: Forged token does not match any shadow register
    //------------------------------------------------------------------
    $display("\n--- Test 3: Forged token (OS attack) ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      logic [CAP_TOKEN_WIDTH-1:0] forged_token;
      logic [LAM_TOKEN_WIDTH-1:0] forged_lam;

      forged_token = 6'h05;
      forged_lam = forged_token ^ secret_key;
      test_addr = with_lam(REGION0_BASE + 64'h100, forged_lam);

      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Forged token - fault raised", rsp_fault);
      check("Forged token - FAULT status", rsp_status == CEU_STS_FAULT);
    end

    //------------------------------------------------------------------
    // Test 4: Untagged requests
    //------------------------------------------------------------------
    $display("\n--- Test 4: Untagged request handling ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      test_addr = REGION0_BASE + 64'h180;

      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("No LAM CXL - fault raised", rsp_fault);
      check("No LAM CXL - FAULT status", rsp_status == CEU_STS_FAULT);

      send_request(test_addr, 3'b001, 1'b0);
      wait_response();
      check("No LAM local - passes through", !rsp_fault);
      check("No LAM local - address unchanged", rsp_addr == test_addr);
    end

    //------------------------------------------------------------------
    // Test 5: Bounds and permission enforcement
    //------------------------------------------------------------------
    $display("\n--- Test 5: Bounds and permissions ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;

      test_addr = with_lam(REGION0_BOUND + 64'h10, cap_lam);
      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Out-of-bounds - fault raised", rsp_fault);
      check("Out-of-bounds - BOUNDS status", rsp_status == CEU_STS_BOUNDS);

      test_addr = with_lam(REGION0_BASE + 64'h200, cap_lam);
      send_request(test_addr, 3'b100, 1'b1);
      wait_response();
      check("Permission miss - fault raised", rsp_fault);
      check("Permission miss - PERM status", rsp_status == CEU_STS_PERM);
    end

    //------------------------------------------------------------------
    // Test 6: Token generation
    //------------------------------------------------------------------
    $display("\n--- Test 6: Token generation via doorbell ---");
    begin
      logic [63:0] gen_token;
      logic [63:0] gen_lam;

      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_GEN_TOKEN});
      repeat(3) @(posedge clk);
      mmio_read(MMIO_CEU_TOKEN_OUT[15:0], gen_token);
      mmio_read(MMIO_CEU_ADDR_OUT[15:0], gen_lam);
      check("Generated token is non-zero", gen_token[CAP_TOKEN_WIDTH-1:0] != '0);
      check("Generated LAM is non-zero", gen_lam[LAM_TOKEN_WIDTH-1:0] != '0);
      check("Generated LAM equals token XOR key",
            gen_lam[LAM_TOKEN_WIDTH-1:0] ==
            (gen_token[CAP_TOKEN_WIDTH-1:0] ^ secret_key));
      $display("  Generated token: 0x%02h, LAM value: 0x%02h",
               gen_token[CAP_TOKEN_WIDTH-1:0],
               gen_lam[LAM_TOKEN_WIDTH-1:0]);
    end

    //------------------------------------------------------------------
    // Test 7: Token revocation via bitmap
    //------------------------------------------------------------------
    $display("\n--- Test 7: Token revocation bitmap ---");
    begin
      logic [63:0] gen_token;
      logic [63:0] gen_lam;
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;

      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_GEN_TOKEN});
      repeat(3) @(posedge clk);
      mmio_read(MMIO_CEU_TOKEN_OUT[15:0], gen_token);
      mmio_read(MMIO_CEU_ADDR_OUT[15:0], gen_lam);

      set_shadow(1, REGION1_BASE, REGION1_BOUND,
                 gen_token[CAP_TOKEN_WIDTH-1:0], 3'b011);

      test_addr = with_lam(REGION1_BASE + 64'h40, gen_lam[LAM_TOKEN_WIDTH-1:0]);
      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Pre-revoke token passes", !rsp_fault);

      mmio_write(MMIO_CEU_TOKEN_IN[15:0], gen_lam);
      mmio_write(MMIO_CEU_ADDR_IN[15:0], 64'h10); // shadow index 1 in [7:4]
      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_REVOKE});
      repeat(3) @(posedge clk);

      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Revoked token faults", rsp_fault);
      check("Revoked status", rsp_status == CEU_STS_REVOKED);
    end

    //------------------------------------------------------------------
    // Test 8: Fault capture registers
    //------------------------------------------------------------------
    $display("\n--- Test 8: Fault capture registers ---");
    begin
      logic [63:0] fault_info;
      mmio_read(MMIO_FAULT_ADDR[15:0], fault_info);
      check("Fault addr captured", fault_info != '0);
      mmio_read(MMIO_FAULT_INFO[15:0], fault_info);
      check("Fault count > 0", fault_info[35:4] > 0);
      $display("  Fault count: %0d, reason: %0d", fault_info[35:4], fault_info[3:0]);
    end

    //------------------------------------------------------------------
    // Test 9: Revocation bitmap MMIO read
    //------------------------------------------------------------------
    $display("\n--- Test 9: Revocation bitmap readback ---");
    begin
      logic [63:0] bitmap;
      mmio_read(MMIO_REVOKE_BITMAP[15:0], bitmap);
      check("Bitmap has revoked bits", bitmap != '0);
      $display("  Revocation bitmap: 0x%016h", bitmap);
    end

    //------------------------------------------------------------------
    // Test 10: SPDM key auto-provisioning locks manual key set
    //------------------------------------------------------------------
    $display("\n--- Test 10: SPDM key provisioning ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;

      @(negedge clk);
      spdm_derived_key = 6'h2A;
      spdm_key_valid   = 1'b1;
      @(posedge clk);
      @(negedge clk);
      spdm_key_valid   = 1'b0;
      repeat(3) @(posedge clk);

      mmio_write(MMIO_CEU_TOKEN_IN[15:0], 64'h1F);
      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_KEY});
      repeat(3) @(posedge clk);

      test_addr = with_lam(REGION1_BASE, 6'h2A);
      send_request(test_addr, 3'b001, 1'b1);
      wait_response();
      check("Null token (LAM XOR SPDM key = 0) faults", rsp_fault);
      check("Null token status is FAULT", rsp_status == CEU_STS_FAULT);
    end

    //------------------------------------------------------------------
    // Summary
    //------------------------------------------------------------------
    repeat(10) @(posedge clk);
    $display("\n=== CEU Testbench Complete ===");
    $display("  PASSED: %0d", pass_count);
    $display("  FAILED: %0d", fail_count);
    if (fail_count == 0) $display("  ALL TESTS PASSED");
    else $fatal(1, "CEU tests failed");
    $finish;
  end

endmodule
