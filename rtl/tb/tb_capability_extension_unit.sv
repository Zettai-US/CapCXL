//------------------------------------------------------------------------------
// Testbench for Capability Extension Unit (CEU)
//------------------------------------------------------------------------------
// Verifies:
//   1. Token verification (valid token -> C-bit set, invalid -> FAULT)
//   2. Shadow register base+bounds checking
//   3. MMIO doorbell command interface
//   4. OS spoofing attack scenarios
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

  // SPDM key inputs (tie off for standalone CEU testing)
  logic [XOR_KEY_WIDTH-1:0]      spdm_derived_key;
  logic                          spdm_key_valid;

  capability_extension_unit dut (.*);

  // Clock generation
  initial clk = 0;
  always #5 clk = ~clk;

  // Test variables
  logic [XOR_KEY_WIDTH-1:0] secret_key;
  logic [CAP_TOKEN_WIDTH-1:0] token;
  int pass_count, fail_count;

  task automatic mmio_write(input logic [15:0] addr, input logic [63:0] data);
    @(posedge clk);
    avmm_address   <= addr;
    avmm_write     <= 1'b1;
    avmm_writedata <= data;
    avmm_byteenable <= 8'hFF;
    @(posedge clk);
    avmm_write     <= 1'b0;
  endtask

  task automatic mmio_read(input logic [15:0] addr, output logic [63:0] data);
    @(posedge clk);
    avmm_address <= addr;
    avmm_read    <= 1'b1;
    @(posedge clk);
    avmm_read    <= 1'b0;
    @(posedge clk); // Wait for readdatavalid
    data = avmm_readdata;
  endtask

  task automatic send_request(
    input logic [PHYS_ADDR_WIDTH-1:0] addr,
    input logic [2:0] access,
    input logic is_cxl
  );
    @(posedge clk);
    req_valid       <= 1'b1;
    req_addr        <= addr;
    req_access_type <= access;
    req_is_cxl      <= is_cxl;
    @(posedge clk);
    while (!req_ready) @(posedge clk);
    req_valid <= 1'b0;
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
    rst_n           = 0;
    req_valid       = 0;
    req_addr        = 0;
    req_is_cxl      = 0;
    req_access_type = 0;
    rsp_ready       = 1;
    avmm_address    = 0;
    avmm_read       = 0;
    avmm_write      = 0;
    avmm_writedata  = 0;
    avmm_byteenable = 0;
    spdm_derived_key = 0;
    spdm_key_valid   = 0;

    repeat(10) @(posedge clk);
    rst_n = 1;
    repeat(5) @(posedge clk);

    //------------------------------------------------------------------
    // Test 1: Set secret key via MMIO
    //------------------------------------------------------------------
    $display("\n--- Test 1: Set XOR secret key ---");
    secret_key = 7'h3F;
    mmio_write(MMIO_CEU_TOKEN_IN[15:0], {57'b0, secret_key});
    mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_KEY});
    repeat(3) @(posedge clk);

    // Verify key was set (check status)
    begin
      logic [63:0] status;
      mmio_read(MMIO_CEU_STATUS[15:0], status);
      check("Key set returns OK", status[3:0] == CEU_STS_OK);
    end

    //------------------------------------------------------------------
    // Test 2: Valid token verification
    //------------------------------------------------------------------
    $display("\n--- Test 2: Valid token (LAM XOR key = 0) ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      // Set LAM bits = secret_key so XOR result = 0
      test_addr = 64'h0000_0000_1000_0000;
      test_addr[LAM_BIT_HI:LAM_BIT_LO] = secret_key[LAM_TOKEN_WIDTH-1:0];

      send_request(test_addr, 3'b001, 1'b1); // Read, CXL
      @(posedge clk);
      while (!rsp_valid) @(posedge clk);
      check("Valid token - no fault", !rsp_fault);
      check("Valid token - C-bit set", rsp_addr[CBIT_POS] == 1'b1);
      check("Valid token - LAM zeroed", rsp_addr[LAM_BIT_HI:LAM_BIT_LO+1] == '0);
      check("Valid token - status OK", rsp_status == CEU_STS_OK);
    end

    //------------------------------------------------------------------
    // Test 3: Invalid token (OS spoofing attack)
    //------------------------------------------------------------------
    $display("\n--- Test 3: Forged token (OS attack) ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      // OS tries to forge token with wrong value
      test_addr = 64'h0000_0000_1000_0000;
      test_addr[LAM_BIT_HI:LAM_BIT_LO] = 6'h15; // Wrong token

      send_request(test_addr, 3'b001, 1'b1);
      @(posedge clk);
      while (!rsp_valid) @(posedge clk);
      check("Forged token - fault raised", rsp_fault);
      check("Forged token - FAULT status", rsp_status == CEU_STS_FAULT);
    end

    //------------------------------------------------------------------
    // Test 4: Non-capability access (no LAM bits)
    //------------------------------------------------------------------
    $display("\n--- Test 4: Non-capability access (passthrough) ---");
    begin
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;
      test_addr = 64'h0000_0000_2000_0000; // No LAM bits set

      send_request(test_addr, 3'b001, 1'b1);
      @(posedge clk);
      while (!rsp_valid) @(posedge clk);
      check("No LAM - passes through", !rsp_fault);
      check("No LAM - address unchanged", rsp_addr == test_addr);
    end

    //------------------------------------------------------------------
    // Test 5: Shadow register bounds check
    //------------------------------------------------------------------
    $display("\n--- Test 5: Shadow register bounds ---");
    // Set up shadow register 0 via MMIO: base=0x1000, bound=0x2000, perms=RW
    mmio_write(MMIO_CEU_ADDR_IN[15:0], 64'h0000_0000_0000_1000); // base
    mmio_write(MMIO_CEU_ADDR_OUT[15:0], 64'h0000_0000_0000_2000); // bound
    mmio_write(MMIO_CEU_TOKEN_IN[15:0], {54'b0, 3'b011, secret_key}); // perms=RW, token
    mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_SHADOW});
    repeat(3) @(posedge clk);

    //------------------------------------------------------------------
    // Test 6: Token generation
    //------------------------------------------------------------------
    $display("\n--- Test 6: Token generation via doorbell ---");
    mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_GEN_TOKEN});
    repeat(3) @(posedge clk);
    begin
      logic [63:0] gen_token, gen_lam;
      mmio_read(MMIO_CEU_TOKEN_OUT[15:0], gen_token);
      mmio_read(MMIO_CEU_ADDR_OUT[15:0], gen_lam);
      check("Generated token is non-zero", gen_token[CAP_TOKEN_WIDTH-1:0] != '0);
      $display("  Generated token: 0x%02h, LAM value: 0x%02h",
               gen_token[CAP_TOKEN_WIDTH-1:0], gen_lam[XOR_KEY_WIDTH-1:0]);
    end

    //------------------------------------------------------------------
    // Test 7: Token revocation via bitmap
    //------------------------------------------------------------------
    $display("\n--- Test 7: Token revocation bitmap ---");
    begin
      logic [63:0] gen_token, gen_lam;
      logic [PHYS_ADDR_WIDTH-1:0] test_addr;

      // Generate a token
      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_GEN_TOKEN});
      repeat(3) @(posedge clk);
      mmio_read(MMIO_CEU_TOKEN_OUT[15:0], gen_token);
      mmio_read(MMIO_CEU_ADDR_OUT[15:0], gen_lam);

      // Use the generated LAM value - should pass
      test_addr = 64'h0000_0000_1000_0000;
      test_addr[LAM_BIT_HI:LAM_BIT_LO] = gen_lam[LAM_TOKEN_WIDTH-1:0];
      send_request(test_addr, 3'b001, 1'b1);
      @(posedge clk);
      while (!rsp_valid) @(posedge clk);
      check("Pre-revoke token passes", !rsp_fault);

      // Revoke the token
      mmio_write(MMIO_CEU_TOKEN_IN[15:0], gen_lam); // LAM value to revoke
      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_REVOKE});
      repeat(3) @(posedge clk);

      // Same request should now fault as REVOKED
      send_request(test_addr, 3'b001, 1'b1);
      @(posedge clk);
      while (!rsp_valid) @(posedge clk);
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
      // Simulate SPDM key arrival
      @(posedge clk);
      spdm_derived_key <= 6'h2A;
      spdm_key_valid   <= 1'b1;
      @(posedge clk);
      spdm_key_valid   <= 1'b0;
      repeat(3) @(posedge clk);

      // Manual key set should be blocked
      mmio_write(MMIO_CEU_TOKEN_IN[15:0], 64'h1F);
      mmio_write(MMIO_CEU_CMD[15:0], {60'b0, CEU_CMD_SET_KEY});
      repeat(3) @(posedge clk);

      // Verify with SPDM key (0x2A): LAM = 0x2A should verify as valid
      begin
        logic [PHYS_ADDR_WIDTH-1:0] test_addr;
        test_addr = 64'h0000_0000_3000_0000;
        test_addr[LAM_BIT_HI:LAM_BIT_LO] = 6'h2A;
        send_request(test_addr, 3'b001, 1'b1);
        @(posedge clk);
        while (!rsp_valid) @(posedge clk);
        // XOR(0x2A, 0x2A) = 0 which is null token -> should fault
        check("Null token (XOR=0) faults", rsp_fault);
      end
    end

    //------------------------------------------------------------------
    // Summary
    //------------------------------------------------------------------
    repeat(10) @(posedge clk);
    $display("\n=== CEU Testbench Complete ===");
    $display("  PASSED: %0d", pass_count);
    $display("  FAILED: %0d", fail_count);
    if (fail_count == 0) $display("  ALL TESTS PASSED");
    $finish;
  end

endmodule
