`timescale 1ns/1ps
module tb_capcxl_ceu_shadow_write;
  import capcxl_pkg::*;
  logic clk = 0, rst_n = 0;
  logic req_valid = 0, req_is_cxl = 0, req_ready;
  logic [63:0] req_addr = 0, rsp_addr;
  logic [2:0] req_access_type = 0;
  logic rsp_valid, rsp_fault, rsp_ready = 1;
  ceu_status_t rsp_status;
  shadow_reg_entry_t shadow_regs [SHADOW_REG_COUNT];
  shadow_reg_entry_t expected [SHADOW_REG_COUNT];
  logic [15:0] avmm_address = 0;
  logic avmm_read = 0, avmm_write = 0;
  logic [63:0] avmm_writedata = 0, avmm_readdata;
  logic [7:0] avmm_byteenable = '1;
  logic avmm_readdatavalid, avmm_waitrequest, fault_irq;
  logic [XOR_KEY_WIDTH-1:0] spdm_derived_key = 0;
  logic spdm_key_valid = 0;
  int transactions = 0;
  int reads = 0;
  logic [63:0] token_in = 0, addr_in = 0, addr_out = 0;
  bit key_loaded = 0;
`ifdef CAPCXL_PIPELINE_CEU
  localparam bit PIPELINED = 1;
`else
  localparam bit PIPELINED = 0;
`endif
  capability_extension_unit #(.PIPELINE_MMIO(PIPELINED)) dut (.*);
  always #5 clk = ~clk;

  task automatic write_and_check(input logic [15:0] address, input logic [63:0] data,
                                 input bit load_key = 0);
    int entry, field;
    @(negedge clk);
    avmm_address = address;
    avmm_writedata = data;
    avmm_write = 1;
    if (load_key) spdm_key_valid = 1;
    // Preserve the existing map: metadata doorbells override shadow aliases.
    if (!rst_n) begin
      for (int i = 0; i < SHADOW_REG_COUNT; i++) expected[i] = '0;
    end else if (spdm_key_valid && !key_loaded) begin
      key_loaded = 1;
    end else if (address == MMIO_CEU_TOKEN_IN) token_in = data;
    else if (address == MMIO_CEU_ADDR_IN) addr_in = data;
    else if (address == MMIO_CEU_ADDR_OUT) addr_out = data;
    else if (address == MMIO_CEU_CMD) begin
      entry = int'(token_in[19:16]);
      if (data[3:0] == CEU_CMD_SET_SHADOW) begin
        expected[entry].base = addr_in;
        expected[entry].bound = addr_out;
        expected[entry].token = token_in[CAP_TOKEN_WIDTH-1:0];
        expected[entry].perms = token_in[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
        expected[entry].cbit = token_in[12];
        expected[entry].valid = token_in[13];
      end else if (data[3:0] == CEU_CMD_REVOKE && int'(addr_in[11:4]) < SHADOW_REG_COUNT)
        expected[int'(addr_in[11:4])].valid = 0;
    end else if (!(address inside {16'(MMIO_META_PAGE), 16'(MMIO_META_BASE),
                          16'(MMIO_META_BOUND), 16'(MMIO_META_CTRL), 16'(MMIO_META_CFG)}) &&
        int'(address) >= MMIO_SHADOW_BASE &&
        int'(address) < MMIO_SHADOW_BASE + SHADOW_REG_COUNT*32) begin
      entry = (int'(address) - MMIO_SHADOW_BASE) / 32;
      field = ((int'(address) - MMIO_SHADOW_BASE) % 32) / 8;
      case (field)
        0: expected[entry].base = data;
        1: expected[entry].bound = data;
        2: begin
          expected[entry].token = data[CAP_TOKEN_WIDTH-1:0];
          expected[entry].perms = data[CAP_TOKEN_WIDTH+2:CAP_TOKEN_WIDTH];
          expected[entry].cbit = data[12];
          expected[entry].valid = data[13];
        end
      endcase
    end
    @(posedge clk);
    #1;
    if (PIPELINED) begin
      @(negedge clk); avmm_write = 0;
      avmm_address = '1; avmm_writedata = '1;
      @(posedge clk); #1;
    end
    for (int i = 0; i < SHADOW_REG_COUNT; i++)
      if (shadow_regs[i] !== expected[i])
        $fatal(1, "CEU_SHADOW: write %h changed entry %0d incorrectly", address, i);
    if (avmm_waitrequest) $fatal(1, "CEU_SHADOW: unexpected waitrequest");
    transactions++;
    @(negedge clk);
    avmm_write = 0;
  endtask

  task automatic check_shadow_reads;
    logic [15:0] address;
    logic [63:0] data;
    for (int entry = 0; entry < SHADOW_REG_COUNT; entry++) begin
      for (int field = 0; field < 4; field++) begin
        for (int alias_byte = 0; alias_byte < 8; alias_byte++) begin
          address = 16'(MMIO_SHADOW_BASE + entry*32 + field*8 + alias_byte);
          if (!(address inside {16'(MMIO_META_PAGE), 16'(MMIO_META_BASE),
                                16'(MMIO_META_BOUND), 16'(MMIO_META_CFG)})) begin
            case (field)
              0: data = expected[entry].base;
              1: data = expected[entry].bound;
              2: data = {50'b0, expected[entry].valid, expected[entry].cbit,
                         3'b0, expected[entry].perms, expected[entry].token};
              default: data = 0;
            endcase
            @(negedge clk);
            avmm_address = address;
            avmm_read = 1;
            @(posedge clk);
            #1;
            if (PIPELINED) begin
              if (avmm_readdatavalid) $fatal(1, "CEU read responded before its snapshot");
              @(negedge clk); avmm_read = 0; avmm_address = '1;
              repeat (2) begin
                @(posedge clk); #1;
                if (avmm_readdatavalid) $fatal(1, "CEU read responded before reduction completed");
              end
              @(posedge clk); #1;
            end
            if (!avmm_readdatavalid || avmm_readdata !== data)
              $fatal(1, "CEU_SHADOW: read %h got %h expected %h", address, avmm_readdata, data);
            reads++;
            @(negedge clk);
            avmm_read = 0;
          end
        end
      end
    end
  endtask

  task automatic reset_and_check;
    // Assert away from the active clock edge; stale payload must disappear
    // immediately, even when no clock edge occurs during the reset pulse.
    @(negedge clk);
    #1 rst_n = 0;
    token_in = 0; addr_in = 0; addr_out = 0; key_loaded = 0;
    for (int i = 0; i < SHADOW_REG_COUNT; i++) expected[i] = '0;
    #1;
    if (avmm_readdata !== 0 || avmm_readdatavalid)
      $fatal(1, "CEU_SHADOW: read response not cleared asynchronously");
    for (int i = 0; i < SHADOW_REG_COUNT; i++)
      if (shadow_regs[i] !== '0) $fatal(1, "CEU_SHADOW: async reset left stale entry %0d", i);
    #1 rst_n = 1;
  endtask

  initial begin
    for (int i = 0; i < SHADOW_REG_COUNT; i++) expected[i] = '0;
    repeat (3) @(negedge clk);
    rst_n = 1;
    for (int entry = 0; entry < SHADOW_REG_COUNT; entry++)
      for (int field = 0; field < 4; field++)
        for (int alias_byte = 0; alias_byte < 8; alias_byte++)
          write_and_check(16'(MMIO_SHADOW_BASE + entry*32 + field*8 + alias_byte),
                          64'hcafef00d00000000 ^ (64'(entry)<<24) ^
                          (64'(field)<<16) ^ 64'(alias_byte*16'h1235));
    write_and_check(16'(MMIO_SHADOW_BASE + SHADOW_REG_COUNT*32), '1);
    write_and_check(16'hffff, '1);
    check_shadow_reads();
    reset_and_check();
    check_shadow_reads();
    // Each field must initialize independently after populated storage resets.
    for (int entry = 0; entry < SHADOW_REG_COUNT; entry++)
      write_and_check(16'(MMIO_SHADOW_BASE + entry*32), 64'h0123456700000000 + 64'(entry));
    check_shadow_reads();
    for (int entry = 0; entry < SHADOW_REG_COUNT; entry++)
      write_and_check(16'(MMIO_SHADOW_BASE + entry*32 + 16), 64'h31ff ^ 64'(entry));
    check_shadow_reads();
    for (int entry = 0; entry < SHADOW_REG_COUNT; entry++)
      write_and_check(16'(MMIO_SHADOW_BASE + entry*32 + 8), 64'h89abcdef00000000 + 64'(entry));
    check_shadow_reads();
    // The command interface addresses entries 0..15 through token_in[19:16].
    for (int entry = 0; entry < 16; entry++) begin
      write_and_check(MMIO_CEU_ADDR_IN, 64'h11110000 + 64'(entry));
      write_and_check(MMIO_CEU_ADDR_OUT, 64'h22220000 + 64'(entry));
      write_and_check(MMIO_CEU_TOKEN_IN, (64'(entry) << 16) | 64'h31db);
      write_and_check(MMIO_CEU_CMD, CEU_CMD_SET_SHADOW);
    end
    for (int entry = 0; entry < SHADOW_REG_COUNT + 2; entry++) begin
      write_and_check(MMIO_CEU_ADDR_IN, 64'(entry) << 4);
      write_and_check(MMIO_CEU_CMD, CEU_CMD_REVOKE);
    end
    check_shadow_reads();
    reset_and_check();
    // Loading the first SPDM key has priority over the coincident MMIO write.
    spdm_derived_key = 6'h25;
    write_and_check(MMIO_SHADOW_BASE, '1, 1);
    write_and_check(MMIO_SHADOW_BASE + 8, 64'h5555);
    spdm_key_valid = 0;
    reset_and_check();
    // Unreset payload may capture during reset, but must stay hidden afterward.
    @(negedge clk);
    rst_n = 0;
    write_and_check(MMIO_SHADOW_BASE, '1);
    write_and_check(MMIO_SHADOW_BASE + 8, '1);
    write_and_check(MMIO_SHADOW_BASE + 16, '1);
    rst_n = 1;
    write_and_check(MMIO_SHADOW_BASE + 16, 64'h31aa);
    write_and_check(MMIO_SHADOW_BASE, 64'h1234);
    write_and_check(MMIO_SHADOW_BASE + 8, 64'h5678);
    check_shadow_reads();
    $display("CEU_SHADOW_PASS: %0d writes, %0d reads; aliases, map/command/SPDM priority, async reset and partial initialization", transactions, reads);
    $finish;
  end
endmodule
