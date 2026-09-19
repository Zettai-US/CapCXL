module test_capcxl_pcie_trace;
  logic capture_clk = 0, ref_clk = 0, scan_clk = 0;
  logic run_capture = 1, reset_n = 0;
  always begin
    #5;
    if (run_capture) capture_clk = ~capture_clk;
    else capture_clk = 0;
  end
  always #7 ref_clk = ~ref_clk;
  always #3 scan_clk = ~scan_clk;
  logic [2047:0] sample_data = 0;
  logic [255:0] config_stats = 256'h12345678;
  logic [1:0] config_stats_snapshot_ack = 0;
  wire config_stats_snapshot_req;
  logic [7:0] events = 0, triggers = 0, reset_levels = 8'h3f;
  logic scan_cdr = 0, scan_sdr = 0, scan_udr = 0, scan_tdi = 0;
  logic [7:0] scan_ir = 0;
  wire scan_tdo, debug_read;
  logic debug_waitrequest = 1, debug_readdatavalid = 0;
  logic [31:0] debug_readdata = 0;
  wire [31:0] debug_address;
  capcxl_pcie_trace #(.DEPTH(8), .POST_CYCLES(3), .WATCHDOG_CYCLES(1024), .DEBUG_TIMEOUT(64)) dut (.*);

  task automatic exchange(input logic [7:0] ir, input logic [31:0] value,
                          output logic [31:0] captured);
    @(negedge scan_clk);
    scan_ir = ir;
    scan_cdr = 1;
    @(negedge scan_clk);
    scan_cdr = 0;
    scan_sdr = 1;
    for (int i = 0; i < 32; i++) begin
      scan_tdi = value[i];
      captured[i] = scan_tdo;
      @(negedge scan_clk);
    end
    scan_sdr = 0;
    scan_udr = 1;
    @(negedge scan_clk);
    scan_udr = 0;
  endtask
  logic [31:0] discarded;
  task automatic command(input logic [7:0] ir, input logic [31:0] value);
    exchange(ir, value, discarded);
  endtask
  task automatic read_word(input int address, output logic [31:0] value);
    command(1, 32'(address));
    command(2, 0);
    exchange(2, 0, value);
  endtask
  task automatic fresh_arm;
    command(3, 2);
    repeat (12) @(posedge capture_clk);
    repeat (12) @(posedge scan_clk);
  endtask
  logic [31:0] value, pointer, count, word;
  logic [63:0] previous_cycle, this_cycle;
  int slot;
  initial begin
    #20 reset_n = 1;
    repeat (20) @(posedge capture_clk);
    read_word('h10000, value);
    assert(value == 'h43545243) else $fatal(1, "Signature");
    read_word('h10001, value);
    assert(value == 2) else $fatal(1, "Snapshot-capable layout version");
    command(5, 1);
    repeat (4) @(posedge scan_clk);
    assert(config_stats_snapshot_req) else $fatal(1, "Snapshot request toggle");
    config_stats_snapshot_ack = 2'b11;
    repeat (8) @(posedge scan_clk);
    read_word('h10019, value);
    assert(value == 'hf) else $fatal(1, "Coherent snapshot acknowledgement");
    read_word('h10011, value);
    assert(value == 'h12345678) else $fatal(1, "External configuration metadata");
    read_word('h10004, value);
    assert(!value[2]) else $fatal(1, "Startup incorrectly declared clock loss");
    fresh_arm();
    @(negedge capture_clk);
    sample_data[6*32 +: 32] = 32'h11111111;
    sample_data[18*32 +: 32] = 32'h44444444;
    sample_data[22*32 +: 32] = 32'h55555555;
    sample_data[34*32 +: 32] = 32'h88888888;
    events = 3;
    repeat (12) @(negedge capture_clk);
    triggers = 2;
    @(negedge capture_clk);
    triggers = 0;
    repeat (8) @(negedge capture_clk);
    events = 0;
    read_word('h10004, value);
    assert(value[1:0] == 3) else $fatal(1, "Automatic freeze");
    read_word('h10007, value);
    assert(value == 2) else $fatal(1, "First cause was not preserved");
    read_word('h10005, pointer);
    read_word('h10006, count);
    assert(count == 8) else $fatal(1, "Ring saturation");
    previous_cycle = 0;
    for (int i = 0; i < 8; i++) begin
      slot = (int'(pointer) + i) % 8;
      read_word(slot*64, value);
      read_word(slot*64+1, word);
      this_cycle = {word, value};
      assert(this_cycle > previous_cycle) else $fatal(1, "Ring chronological order");
      previous_cycle = this_cycle;
      read_word(slot*64+6, value);
      assert(value == 'h11111111) else $fatal(1, "RX lane zero");
      read_word(slot*64+18, value);
      assert(value == 'h44444444) else $fatal(1, "RX lane three");
      read_word(slot*64+34, value);
      assert(value == 'h88888888) else $fatal(1, "TX lane three");
    end
    // Observed PCIe resets must never reset or erase the recorder.
    reset_levels = 0;
    repeat (20) @(posedge ref_clk);
    read_word('h10006, value);
    assert(value == 8) else $fatal(1, "PCIe reset erased history");
    read_word('h1000a, value);
    assert(value == 'h3f) else $fatal(1, "Independent reset supervisor");

    // Read-only IP debug handshake, including waitrequest and zero-latency data.
    command(4, 'h12345678);
    repeat (8) @(posedge capture_clk);
    assert(debug_read && debug_address == 'h12345678) else $fatal(1, "Debug request");
    @(negedge capture_clk);
    debug_waitrequest = 0;
    debug_readdatavalid = 1;
    debug_readdata = 'hfeed1234;
    @(negedge capture_clk);
    debug_readdatavalid = 0;
    read_word('h1000e, value);
    assert(value == 4) else $fatal(1, "Zero-latency debug completion");
    read_word('h1000f, value);
    assert(value == 'hfeed1234) else $fatal(1, "Debug data");

    // A stopped application clock must not hide reset/clock-loss evidence.
    repeat (300) @(posedge capture_clk);
    @(negedge capture_clk);
    run_capture = 0;
    command(4, 'h1234567c);
    read_word('h1000e, value);
    assert(value[3] && !value[2]) else $fatal(1, "Stale completion reported for stopped clock");
    repeat (1100) @(posedge ref_clk);
    read_word('h10004, value);
    assert(value[2]) else $fatal(1, "Capture clock watchdog");
    read_word('h10006, value);
    assert(value == 8) else $fatal(1, "History inaccessible after clock loss");
    command(3, 2);
    read_word('h10010, value);
    assert(value[0]) else $fatal(1, "Rearm falsely acknowledged by stopped clock");

    run_capture = 1;
    repeat (90) @(posedge capture_clk);
    read_word('h1000e, value);
    assert(value[1]) else $fatal(1, "Debug timeout lockout");
    command(4, 'h99999999);
    repeat (10) @(posedge capture_clk);
    assert(!debug_read && debug_address == 'h1234567c) else $fatal(1, "Timed-out interface accepted another request");
    fresh_arm();
    command(3, 1);
    read_word('h10004, value);
    assert(value[0]) else $fatal(1, "Manual freeze");
    $display("PASS: coherent stats, wrap, all lanes, reset retention, clock loss and debug handshake");
    $finish;
  end
  initial begin
    #1000000;
    $fatal(1, "Test timeout");
  end
endmodule
