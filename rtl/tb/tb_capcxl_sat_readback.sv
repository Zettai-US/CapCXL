`timescale 1ns/1ps

module tb_capcxl_sat_readback;
`ifdef CAPCXL_PIPELINE_CFG_READ
  localparam bit CFG_PIPELINE = 1;
`else
  localparam bit CFG_PIPELINE = 0;
`endif
  logic clk = 0;
  always #5 clk = ~clk;
  logic rst_n = 0;
  logic [15:0] cfg_address = 0;
  logic cfg_read = 0, cfg_write = 0;
  logic [63:0] cfg_writedata = 0, cfg_readdata;
  logic cfg_readdatavalid, cfg_waitrequest;

  capcxl_access_control #(.PIPELINE_CFG_READ(CFG_PIPELINE)) dut (
    .clk, .rst_n, .cfg_address, .cfg_read, .cfg_write, .cfg_writedata,
    .cfg_readdata, .cfg_readdatavalid, .cfg_waitrequest,
    .mem_req_valid(1'b0), .mem_req_addr(64'b0), .mem_req_end(65'b0),
    .mem_req_host_id(16'b0), .mem_req_type(3'b0), .mem_req_data(64'b0),
    .mem_req_ready(), .mem_out_valid(), .mem_out_addr(), .mem_out_type(),
    .mem_out_data(), .mem_out_ready(1'b1), .access_violation(),
    .violation_host_id(), .violation_addr(), .violation_irq()
  );

  // Transaction-level model: read snapshots precede that edge's delayed write
  // commit. Only accepted addresses and the public response interface are used.
  logic [63:0] model [256][3];
  localparam int CFG_EXTRA = CFG_PIPELINE ? 2 : 0;
  bit [CFG_EXTRA:0] response_pending = '0;
  bit write_pending = 0;
  bit [1:0] input_read_pending = 0, input_write_pending = 0;
  logic [15:0] input_address_pending [2];
  logic [63:0] input_data_pending [2];
  logic [63:0] expected_data [CFG_EXTRA+1];
  logic [63:0] pending_data;
  logic [15:0] pending_address;
  int responses = 0, collisions = 0, ticks = 0;
  int unsigned rng = 32'h739ac510;

  function automatic logic [31:0] random_word();
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return rng;
  endfunction

  task automatic tick(input bit rd, input bit wr,
                      input logic [15:0] address,
                      input logic [63:0] data = 0);
    logic [63:0] snapshot;
    int entry, field;
    bit effective_read, effective_write;
    logic [15:0] effective_address;
    logic [63:0] effective_data;
    @(negedge clk);
    cfg_read = rd;
    cfg_write = wr;
    cfg_address = address;
    cfg_writedata = data;
    // The board transport adds two command-distribution cycles. Apply the
    // transaction model at that documented snapshot/commit boundary; never
    // use DUT internals to predict data or ordering.
    effective_read = CFG_PIPELINE ? input_read_pending[1] : rd;
    effective_write = CFG_PIPELINE ? input_write_pending[1] : wr;
    effective_address = CFG_PIPELINE ? input_address_pending[1] : address;
    effective_data = CFG_PIPELINE ? input_data_pending[1] : data;
    snapshot = 0;
    if (effective_address >= 16'h1000 && effective_address < 16'h3000) begin
      entry = (int'(effective_address) - 'h1000) / 32;
      field = (int'(effective_address) % 32) / 8;
      if (field < 3) snapshot = model[entry][field];
    end
    if (write_pending) begin
      entry = (int'(pending_address) - 'h1000) / 32;
      field = (int'(pending_address) % 32) / 8;
      if (effective_read && effective_address[15:3] == pending_address[15:3]) collisions++;
      if (field < 3)
        model[entry][field] = field == 0 ?
          pending_data & 64'hffff_ffff_f000_0000 : pending_data;
    end
    @(posedge clk);
    #1;
    ticks++;
    if (cfg_waitrequest !== 1'b0 || cfg_readdatavalid !== response_pending[CFG_EXTRA])
      $fatal(1, "Readback response timing mismatch at tick %0d", ticks);
    if (response_pending[CFG_EXTRA]) begin
      if (cfg_readdata !== expected_data[CFG_EXTRA])
        $fatal(1, "Readback tick %0d got %h expected %h", ticks,
               cfg_readdata, expected_data[CFG_EXTRA]);
      responses++;
    end
    response_pending = (response_pending << 1) | (CFG_EXTRA+1)'(effective_read);
    for (int i = CFG_EXTRA; i > 0; i--) expected_data[i] = expected_data[i-1];
    expected_data[0] = snapshot;
    write_pending = effective_write && effective_address >= 16'h1000 && effective_address < 16'h3000;
    pending_address = effective_address;
    pending_data = effective_data;
    input_read_pending = (input_read_pending << 1) | 2'(rd);
    input_write_pending = (input_write_pending << 1) | 2'(wr);
    input_address_pending[1] = input_address_pending[0];
    input_data_pending[1] = input_data_pending[0];
    input_address_pending[0] = address;
    input_data_pending[0] = data;
  endtask

  task automatic reset_pipeline;
    @(negedge clk);
    rst_n = 0;
    cfg_read = 0;
    cfg_write = 0;
    repeat (2) @(posedge clk);
    #1;
    if (cfg_readdatavalid !== 0 || cfg_readdata !== 0)
      $fatal(1, "Reset failed to flush readback");
    response_pending = 0;
    write_pending = 0;
    input_read_pending = 0;
    input_write_pending = 0;
    for (int stage = 0; stage < 2; stage++) begin
      input_address_pending[stage] = 0;
      input_data_pending[stage] = 0;
    end
    for (int i = 0; i < 256; i++) model[i][0][28] = 0;
    @(negedge clk);
    rst_n = 1;
  endtask

  initial begin
    logic [31:0] choice;
    logic [15:0] address;
    logic [63:0] data;
    reset_pipeline();
    for (int i = 0; i < 256; i++) begin
      for (int f = 0; f < 3; f++) begin
        // Sequence PRNG side effects explicitly across simulators.
        data[63:32] = random_word();
        data[31:0] = random_word();
        tick(0, 1, 16'('h1000 + i*32 + f*8), data);
      end
    end
    tick(0, 0, 0);
    // Every entry, all fields, and all ignored low address bits, with a read
    // accepted every cycle and a changing address while responses return.
    for (int i = 0; i < 256; i++)
      for (int f = 0; f < 4; f++)
        for (int low = 0; low < 8; low++)
          tick(1, 0, 16'('h1000 + i*32 + f*8 + low));
    tick(1, 0, 16'h0ff8);
    tick(1, 0, 16'h3000);
    tick(1, 1, 16'hffff, '1);
    tick(1, 1, 16'h0000, '1);
    tick(0, 1, 16'h1008, 64'h1234);
    tick(1, 1, 16'h1008, 64'h5678);
    tick(1, 0, 16'h1008);
    tick(1, 0, 16'h1008);
    for (int n = 0; n < 5000; n++) begin
      choice = random_word();
      address = 16'('h1000 + (choice[15:8] * 32) + (choice[7:6] * 8));
      data[63:32] = random_word();
      data[31:0] = random_word();
      tick(choice[0], choice[1], address, data);
    end
    // Cancel both an in-flight read and an accepted, uncommitted write.
    tick(1, 1, 16'h2fe8, 64'hbad0_bad0_bad0_bad0);
    reset_pipeline();
    tick(0, 0, 0);
    for (int i = 0; i < 256; i++)
      for (int f = 0; f < 3; f++)
        tick(1, 0, 16'('h1000 + i*32 + f*8));
    tick(0, 0, 0);
    tick(0, 0, 0);
    repeat (4) tick(0, 0, 0);
    if (collisions < 2 || responses < 10000)
      $fatal(1, "Insufficient readback coverage");
    $display("READBACK_PASS: %0d responses, %0d same-edge write collisions, reset flush",
             responses, collisions);
    $finish;
  end
  initial begin
    #1000000;
    $fatal(1, "Readback test timeout");
  end
endmodule
