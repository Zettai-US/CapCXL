`timescale 1ns/1ps

module tb_capcxl_access_control;
  import capcxl_pkg::*;

  logic                        clk;
  logic                        rst_n;
  logic                        mem_req_valid;
  logic [PHYS_ADDR_WIDTH-1:0] mem_req_addr;
  logic [PHYS_ADDR_WIDTH:0]   mem_req_end;
  logic [15:0]                 mem_req_host_id;
  logic [2:0]                  mem_req_type;
  logic [63:0]                 mem_req_data;
  logic                        mem_req_ready;
  logic                        mem_out_valid;
  logic [PHYS_ADDR_WIDTH-1:0] mem_out_addr;
  logic [2:0]                  mem_out_type;
  logic [63:0]                 mem_out_data;
  logic                        mem_out_ready;
  logic                        access_violation;
  logic [15:0]                 violation_host_id;
  logic [PHYS_ADDR_WIDTH-1:0] violation_addr;
  logic [15:0]                 cfg_address;
  logic                        cfg_read;
  logic                        cfg_write;
  logic [63:0]                 cfg_writedata;
  logic [63:0]                 cfg_readdata;
  logic                        cfg_readdatavalid;
  logic                        cfg_waitrequest;
  logic                        violation_irq;

  int pass_count;
  int fail_count;

  localparam logic [63:0] REGION_BASE = 64'h0000_0000_4000_0000;
  localparam logic [63:0] REGION_SIZE = 64'h0000_0000_0000_1000;

`ifdef SAT_PIPELINED_COMPARE
  capcxl_access_control #(.PIPELINE_COMPARE(1'b1)) dut (.*);
`else
  capcxl_access_control dut (.*);
`endif

  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic check(input string name, input logic condition);
    if (condition) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  task automatic cfg_write64(input logic [15:0] addr,
                             input logic [63:0] data);
    @(negedge clk);
    cfg_address = addr;
    cfg_writedata = data;
    cfg_write = 1'b1;
    cfg_read = 1'b0;
    @(posedge clk);
    @(negedge clk);
    cfg_write = 1'b0;
  endtask

  task automatic cfg_read64(input logic [15:0] addr,
                            output logic [63:0] data);
    int cycles;
    @(negedge clk);
    cfg_address = addr;
    cfg_read = 1'b1;
    cfg_write = 1'b0;
    @(posedge clk);
    @(negedge clk);
    cfg_read = 1'b0;
    cycles = 0;
    do begin
      @(posedge clk);
      #1;
      cycles++;
      if (cycles > 8)
        $fatal(1, "SAT configuration response timeout");
    end while (!cfg_readdatavalid);
    data = cfg_readdata;
  endtask

  task automatic issue_request(
    input logic [63:0] addr,
    input logic [15:0] host_id,
    input logic [2:0] access_type,
    output logic allowed,
    output logic violated,
    input logic [64:0] byte_count = 65'd64
  );
    int cycles;
    @(negedge clk);
    mem_req_addr = addr;
    mem_req_end = {1'b0, addr} + byte_count;
    mem_req_host_id = host_id;
    mem_req_type = access_type;
    mem_req_data = 64'h0123456789abcdef;
    mem_req_valid = 1'b1;
    @(posedge clk);
    @(negedge clk);
    mem_req_valid = 1'b0;
    cycles = 0;
    do begin
      @(posedge clk);
      #1;
      cycles++;
      if (cycles > 8)
        $fatal(1, "SAT response timeout");
    end while (!mem_out_valid && !access_violation);
    allowed = mem_out_valid;
    violated = access_violation;
    check("SAT lookup is pipelined", cycles >= 2);
    @(posedge clk);
  endtask

  initial begin
    logic [63:0] data;
    logic allowed;
    logic violated;

    pass_count = 0;
    fail_count = 0;
    rst_n = 1'b0;
    mem_req_valid = 1'b0;
    mem_req_addr = '0;
    mem_req_end = '0;
    mem_req_host_id = '0;
    mem_req_type = '0;
    mem_req_data = '0;
    mem_out_ready = 1'b1;
    cfg_address = '0;
    cfg_read = 1'b0;
    cfg_write = 1'b0;
    cfg_writedata = '0;

    repeat (3) @(posedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);

    cfg_write64(16'h1000, {16'h0042, 16'h0007, 3'b011, 1'b1, 28'b0});
    cfg_write64(16'h1008, REGION_BASE);
    cfg_write64(16'h1010, REGION_SIZE);

    // Any one matching entry may grant the complete requested permission set.
    cfg_write64(16'h1020, {16'h0042, 16'h0008, 3'b100, 1'b1, 28'b0});
    cfg_write64(16'h1028, REGION_BASE);
    cfg_write64(16'h1030, REGION_SIZE);

    cfg_read64(16'h1000, data);
    check("SAT metadata readback",
          data == {16'h0042, 16'h0007, 3'b011, 1'b1, 28'b0});
    cfg_read64(16'h1008, data);
    check("SAT base readback", data == REGION_BASE);
    cfg_read64(16'h1010, data);
    check("SAT size readback", data == REGION_SIZE);

    cfg_write64(16'h2fe0, {16'h00ff, 16'h0009, 3'b101, 1'b1, 28'b0});
    cfg_write64(16'h2fe8, 64'h0000_0000_8000_0000);
    cfg_write64(16'h2ff0, 64'h0000_0000_0000_2000);
    cfg_read64(16'h2fe0, data);
    check("SAT entry 255 metadata readback",
          data == {16'h00ff, 16'h0009, 3'b101, 1'b1, 28'b0});
    cfg_read64(16'h2fe8, data);
    check("SAT entry 255 base readback", data == 64'h0000_0000_8000_0000);
    cfg_read64(16'h2ff0, data);
    check("SAT entry 255 size readback", data == 64'h0000_0000_0000_2000);

    cfg_write64(16'h3000, 64'hffff_ffff_ffff_ffff);
    cfg_read64(16'h3000, data);
    check("SAT address above aperture is ignored", data == 64'b0);

    issue_request(REGION_BASE + 64'h80, 16'h0042, 3'b001,
                  allowed, violated);
    check("matching read allowed", allowed && !violated);
    check("allowed request address preserved", mem_out_addr == REGION_BASE + 64'h80);

    issue_request(REGION_BASE + 64'h80, 16'h0042, 3'b100,
                  allowed, violated);
    check("overlapping execute grant is found", allowed && !violated);

    issue_request(REGION_BASE, 16'h0042, 3'b101, allowed, violated);
    check("partial grants cannot authorize a combined operation", !allowed && violated);

    cfg_write64(16'h1020, {16'h0042, 16'h0008, 3'b100, 1'b0, 28'b0});
    issue_request(REGION_BASE + 64'h80, 16'h0042, 3'b100,
                  allowed, violated);
    check("execute permission denied", !allowed && violated);
    check("permission violation host captured", violation_host_id == 16'h0042);

    issue_request(REGION_BASE + 64'h80, 16'h0043, 3'b001,
                  allowed, violated);
    check("host mismatch denied", !allowed && violated);

    issue_request(REGION_BASE - 64'h8, 16'h0042, 3'b001,
                  allowed, violated);
    check("address below region denied", !allowed && violated);

    issue_request(REGION_BASE + REGION_SIZE, 16'h0042, 3'b001,
                  allowed, violated);
    check("region upper bound is exclusive", !allowed && violated);
    check("violation IRQ follows violation", violation_irq == access_violation);

    issue_request(REGION_BASE, 16'h0042, 3'b011, allowed, violated, 65'h1000);
    check("full region and combined RW grant allowed", allowed && !violated);
    issue_request(REGION_BASE, 16'h0042, 3'b001, allowed, violated, 65'h1001);
    check("one byte beyond region denied", !allowed && violated);
    issue_request(REGION_BASE, 16'h0042, 3'b001, allowed, violated, 65'd0);
    check("empty footprint denied", !allowed && violated);
    issue_request(REGION_BASE, 16'h0042, 3'b000, allowed, violated);
    check("empty permission request denied", !allowed && violated);
    issue_request(REGION_BASE + REGION_SIZE - 64, 16'h0042, 3'b001, allowed, violated);
    check("exact last cache line allowed", allowed && !violated);

    cfg_write64(16'h1000, 64'b0);
    cfg_write64(16'h1008, 64'hffff_ffff_ffff_ffc0);
    cfg_write64(16'h1010, 64'd64);
    cfg_write64(16'h1000, {16'hffff, 16'b0, 3'b011, 1'b1, 28'b0});
    issue_request(64'hffff_ffff_ffff_ffc0, 16'h0043, 3'b001, allowed, violated);
    check("exclusive end at 2^64 and wildcard host allowed", allowed && !violated);
    issue_request(64'hffff_ffff_ffff_ffc0, 16'h0043, 3'b001, allowed, violated, 65'd65);
    check("request overflow denied", !allowed && violated);
    cfg_write64(16'h1010, 64'd128);
    issue_request(64'hffff_ffff_ffff_ffc0, 16'h0043, 3'b001, allowed, violated);
    check("overflowing SAT region denied", !allowed && violated);
    cfg_write64(16'h1010, 64'd0);
    issue_request(64'hffff_ffff_ffff_ffc0, 16'h0043, 3'b001, allowed, violated);
    check("zero-sized region denied", !allowed && violated);

    // A request retains the policy and payload sampled on acceptance even
    // when software revokes the entry and the input bus changes during lookup.
    cfg_write64(16'h1000, 64'b0);
    cfg_write64(16'h1008, REGION_BASE);
    cfg_write64(16'h1010, REGION_SIZE);
    cfg_write64(16'h1000, {16'h0042, 16'b0, 3'b001, 1'b1, 28'b0});
    @(negedge clk);
    mem_out_ready = 1'b0;
    mem_req_valid = 1'b1;
    mem_req_addr = REGION_BASE;
    mem_req_end = {1'b0, REGION_BASE} + 65'd64;
    mem_req_host_id = 16'h0042;
    mem_req_type = 3'b001;
    @(posedge clk);
    @(negedge clk);
    mem_req_valid = 1'b0;
    mem_req_addr = '1;
    mem_req_end = '0;
    mem_req_host_id = 16'hdead;
    mem_req_type = 3'b000;
    cfg_address = 16'h1000;
    cfg_writedata = '0;
    cfg_write = 1'b1;
    @(posedge clk);
    @(negedge clk);
    cfg_write = 1'b0;
    repeat (5) @(posedge clk);
    #1;
    check("in-flight request keeps accepted policy", mem_out_valid && !access_violation);
    check("in-flight request keeps accepted payload", mem_out_addr == REGION_BASE && mem_out_type == 3'b001);
    @(negedge clk);
    mem_out_ready = 1'b1;
    @(posedge clk);
    issue_request(REGION_BASE, 16'h0042, 3'b001, allowed, violated);
    check("next request observes revocation", !allowed && violated);

    cfg_write64(16'h1000, {16'h0042, 16'b0, 3'b001, 1'b1, 28'b0});
    @(negedge clk);
    mem_req_valid = 1'b1;
    mem_req_addr = REGION_BASE;
    mem_req_end = {1'b0, REGION_BASE} + 65'd64;
    mem_req_host_id = 16'h0042;
    mem_req_type = 3'b001;
    @(posedge clk);
    @(negedge clk);
    rst_n = 1'b0;
    mem_req_valid = 1'b0;
    repeat (2) @(posedge clk);
    @(negedge clk);
    rst_n = 1'b1;
    repeat (6) begin
      @(posedge clk);
      #1;
      check("reset flushes lookup pipeline", !mem_out_valid && !access_violation);
    end
    issue_request(REGION_BASE, 16'h0042, 3'b001, allowed, violated);
    check("reset clears policy validity", !allowed && violated);

    $display("tb_capcxl_access_control: %s (%0d passed, %0d failed)",
             fail_count == 0 ? "PASS" : "FAIL", pass_count, fail_count);
    if (fail_count != 0)
      $fatal(1, "SAT regression failed");
    $finish;
  end

endmodule
