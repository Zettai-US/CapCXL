`timescale 1ns/1ps
module tb_capcxl_csr_fabric;
`ifndef CAPCXL_TEST_CAPACITY_BITS
`define CAPCXL_TEST_CAPACITY_BITS 32
`endif
  localparam logic [63:0] CAPACITY = 64'd1 << `CAPCXL_TEST_CAPACITY_BITS;
`ifdef CAPCXL_NATIVE_MEMORY_TEST
  localparam bit NATIVE_PROFILE = 1;
`else
  localparam bit NATIVE_PROFILE = 0;
`endif
`ifdef CAPCXL_OBJECT_DIRECTORY_TEST
  localparam bit OBJECT_PROFILE = 1;
`else
  localparam bit OBJECT_PROFILE = 0;
`endif
`ifdef CAPCXL_MAPPING_WINDOWS_TEST
  localparam bit WINDOW_PROFILE = 1;
`else
  localparam bit WINDOW_PROFILE = 0;
`endif
  localparam logic [63:0] TEST_ID = WINDOW_PROFILE ? 64'h43415043584c0004 : OBJECT_PROFILE ? 64'h43415043584c0003 :
    NATIVE_PROFILE ? 64'h43415043584c0002 : 64'h43415043584c0001;
`ifdef CAPCXL_DAX_ABLATION
  localparam logic [63:0] LAB_CAPS = 64'h100;
`else
  localparam logic [63:0] LAB_CAPS = 0;
`endif
  localparam logic [63:0] TEST_CAPS =
    (WINDOW_PROFILE ? 223 : OBJECT_PROFILE ? 95 : NATIVE_PROFILE ? 31 : 15) | LAB_CAPS;
`ifdef CAPCXL_PIPELINE_CFG_READ
  localparam bit CFG_PIPELINE = 1;
`else
  localparam bit CFG_PIPELINE = 0;
`endif
  logic clk = 0, cafu_clk = 0, clock_run = 1, cafu_clock_run = 1;
  always #1.111 if (clock_run) clk = ~clk;
  always #4.003 if (cafu_clock_run) cafu_clk = ~cafu_clk;
  logic rst_n = 0, cafu_rst_n = 0;
  logic [63:0] s_address = 0;
  logic s_read = 0, s_write = 0, s_waitrequest, s_readdatavalid, s_writeresponsevalid;
  logic [255:0] s_writedata = 0, s_readdata;
  logic [31:0] s_byteenable = 0;
  logic [4:0] s_burstcount = 1;
  logic [1:0] s_response;
  logic [21:0] m_address;
  logic m_read, m_write, m_waitrequest, m_readdatavalid;
  logic [63:0] m_writedata, m_readdata;
  logic [7:0] m_byteenable;
  logic [21:0] cafu_address = 0;
  logic cafu_read = 0, cafu_write = 0, cafu_waitrequest, cafu_readdatavalid;
  logic [63:0] cafu_writedata = 0, cafu_readdata;
  logic [7:0] cafu_byteenable = '1;
  logic [95:0] cafu2ip_csr0_cfg_if;
  logic csr_fault, cafu_fault;
  logic [9:0] memory_status = {5'b01110, 5'b11110};
  logic [15:0] ceu_address, sat_address;
  logic ceu_read, ceu_write, ceu_readdatavalid, ceu_waitrequest;
  logic sat_read, sat_write, sat_readdatavalid, sat_waitrequest;
  logic [63:0] ceu_writedata, ceu_readdata, sat_writedata, sat_readdata;
  logic [7:0] ceu_byteenable;
  logic ceu_stall = 0, drop_response = 0, late_response = 0;
  logic ceu_valid_raw, ceu_wait_raw;
  logic [63:0] ceu_data_raw, object_readdata;
  logic object_readdatavalid, memory_pause;
  logic memory_idle = 1;
  wire [255:0] memory_cap;
  logic [63:0] window_readdata;
  logic window_readdatavalid;
  wire window_select = WINDOW_PROFILE && ceu_address[15:8] == 8'h09;
  wire object_select = OBJECT_PROFILE && ceu_address[15:8] == 8'h08;
  int pio_count = 0, cafu_count = 0, ceu_commands = 0;
  assign ceu_waitrequest = (object_select || window_select) ? 1'b0 : ceu_stall || ceu_wait_raw;
  assign ceu_readdatavalid = window_select ? window_readdatavalid : object_select ? object_readdatavalid :
    (ceu_valid_raw && !drop_response) || late_response;
  assign ceu_readdata = window_select ? window_readdata : object_select ? object_readdata : ceu_data_raw;
  always @(posedge clk) if (rst_n && (ceu_read || ceu_write) && !ceu_waitrequest) ceu_commands++;
  capcxl_avmm_256to64 adapter (.*);
`ifdef LEGACY_CAFU_DISCONNECTED
  // Exact old top-level CAFU wiring: local ID works, external slaves never
  // return read-valid. This control must fail on the first real CEU read.
  capcxl_cafu_avmm_router old_cafu (
    .clk(cafu_clk), .rst_n(cafu_rst_n), .cafu2ip_csr0_cfg_if, .ip2cafu_csr0_cfg_if(7'b0),
    .ip_address(cafu_address), .ip_read(cafu_read), .ip_write(cafu_write),
    .ip_writedata(cafu_writedata), .ip_byteenable(cafu_byteenable),
    .ip_waitrequest(cafu_waitrequest), .ip_readdata(cafu_readdata),
    .ip_readdatavalid(cafu_readdatavalid),
    .ceu_address(), .ceu_read(), .ceu_write(), .ceu_writedata(), .ceu_byteenable(),
    .ceu_readdata(64'b0), .ceu_readdatavalid(1'b0), .ceu_waitrequest(1'b0),
    .sat_address(), .sat_read(), .sat_write(), .sat_writedata(),
    .sat_readdata(64'b0), .sat_readdatavalid(1'b0), .sat_waitrequest(1'b0)
  );
  capcxl_cafu_avmm_router old_pio (
    .clk, .rst_n, .cafu2ip_csr0_cfg_if(), .ip2cafu_csr0_cfg_if(7'b0),
    .ip_address(m_address), .ip_read(m_read), .ip_write(m_write),
    .ip_writedata(m_writedata), .ip_byteenable(m_byteenable),
    .ip_waitrequest(m_waitrequest), .ip_readdata(m_readdata), .ip_readdatavalid(m_readdatavalid),
    .ceu_address, .ceu_read, .ceu_write, .ceu_writedata, .ceu_byteenable,
    .ceu_readdata, .ceu_readdatavalid, .ceu_waitrequest,
    .sat_address, .sat_read, .sat_write, .sat_writedata, .sat_readdata,
    .sat_readdatavalid, .sat_waitrequest
  );
  assign csr_fault = 0;
  assign cafu_fault = 0;
`else
  capcxl_csr_fabric #(.NATIVE_MEMORY(NATIVE_PROFILE), .OBJECT_DIRECTORY(OBJECT_PROFILE),
    .MAPPING_WINDOWS(WINDOW_PROFILE), .MEMORY_BYTES(CAPACITY), .TARGET_TIMEOUT_CYCLES(32), .CAFU_TIMEOUT_CYCLES(128)) dut (
    .memory_status,
    .memory_ready(1'b1), .memory_idle, .memory_pause, .memory_hdm_enable(),
    .memory_base(), .memory_size(), .memory_cap,
    .clk, .rst_n,
    .pio_address(m_address), .pio_read(m_read), .pio_write(m_write),
    .pio_writedata(m_writedata), .pio_byteenable(m_byteenable),
    .pio_waitrequest(m_waitrequest), .pio_readdata(m_readdata), .pio_readdatavalid(m_readdatavalid),
    .cafu_clk, .cafu_rst_n, .cafu_address, .cafu_read, .cafu_write,
    .cafu_writedata, .cafu_byteenable, .cafu_waitrequest, .cafu_readdata, .cafu_readdatavalid,
    .cafu2ip_csr0_cfg_if, .csr_fault, .cafu_fault,
    .ceu_address, .ceu_read, .ceu_write, .ceu_writedata, .ceu_byteenable,
    .ceu_readdata, .ceu_readdatavalid, .ceu_waitrequest,
    .sat_address, .sat_read, .sat_write, .sat_writedata, .sat_readdata,
    .sat_readdatavalid, .sat_waitrequest
  );
`endif
  capability_extension_unit #(.PIPELINE_MMIO(NATIVE_PROFILE)) ceu (
    .clk, .rst_n, .req_valid(1'b0), .req_addr(64'b0), .req_is_cxl(1'b0),
    .req_access_type(3'b0), .req_ready(), .rsp_valid(), .rsp_addr(), .rsp_fault(),
    .rsp_status(), .rsp_ready(1'b1), .shadow_regs(), .avmm_address(ceu_address),
    .avmm_read(ceu_read && !ceu_stall && !object_select && !window_select),
    .avmm_write(ceu_write && !ceu_stall && !object_select && !window_select),
    .avmm_writedata(ceu_writedata), .avmm_byteenable(ceu_byteenable),
    .avmm_readdata(ceu_data_raw), .avmm_readdatavalid(ceu_valid_raw),
    .avmm_waitrequest(ceu_wait_raw), .spdm_derived_key(6'b0), .spdm_key_valid(1'b0), .fault_irq()
  );
`ifdef CAPCXL_MAPPING_WINDOWS_TEST
  capcxl_mapping_windows windows (
    .clk, .rst_n, .quiesced(memory_pause), .address(ceu_address[7:0]),
    .read(ceu_read && window_select), .write(ceu_write && window_select),
    .writedata(ceu_writedata), .byteenable(ceu_byteenable),
    .readdata(window_readdata), .readdatavalid(window_readdatavalid),
    .req_valid(2'b0), .req_write(2'b0), .req_ready(), .req_address(104'b0),
    .rsp_valid(), .rsp_allow(), .rsp_ready(2'b0), .rsp_address(), .idle());
`else
  assign window_readdata = 0;
  assign window_readdatavalid = 0;
`endif
`ifdef CAPCXL_OBJECT_DIRECTORY_TEST
  // Actual CSR register block and board mux; delayed stripe completions model
  // only transport here. Real DDR/cache/update execution is covered separately
  // by tb_capcxl_object_backend through the same object CSR implementation.
  logic [1:0] object_cfg_valid, object_cfg_done;
  logic [6:0] object_cfg_delay;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin object_cfg_done <= 0; object_cfg_delay <= 0; end
    else begin
      object_cfg_done <= 0;
      if (&object_cfg_valid) object_cfg_delay <= 37;
      else if (object_cfg_delay != 0) begin
        object_cfg_delay <= object_cfg_delay-1'b1;
        if (object_cfg_delay == 1) object_cfg_done <= 3;
      end
    end
  end
  capcxl_object_csr object_csr (
    .clk, .rst_n, .quiesced(memory_pause), .address(ceu_address[7:0]),
    .read(ceu_read && object_select), .write(ceu_write && object_select),
    .writedata(ceu_writedata), .byteenable(ceu_byteenable),
    .readdata(object_readdata), .readdatavalid(object_readdatavalid), .admission_hold(),
    .cfg_valid(object_cfg_valid), .cfg_ready(2'b11), .cfg_done(object_cfg_done),
    .cfg_error(2'b0), .armed(2'b11), .fault(2'b0),
    .cfg_command(), .cfg_object(), .cfg_record(), .cfg_readback(256'b0),
    .lookups(128'b0), .hits(128'b0), .misses(128'b0), .fills(128'b0),
    .denied(128'b0), .invalidations(128'b0)
  );
`else
  assign object_readdata = 0;
  assign object_readdatavalid = 0;
`endif
  capcxl_access_control #(.PIPELINE_CFG_READ(CFG_PIPELINE)) sat (
    .clk, .rst_n, .cfg_address(sat_address), .cfg_read(sat_read), .cfg_write(sat_write),
    .cfg_writedata(sat_writedata), .cfg_readdata(sat_readdata),
    .cfg_readdatavalid(sat_readdatavalid), .cfg_waitrequest(sat_waitrequest),
    .mem_req_valid(1'b0), .mem_req_addr(64'b0), .mem_req_end(65'b0), .mem_req_host_id(16'b0),
    .mem_req_type(3'b0), .mem_req_data(64'b0), .mem_req_ready(), .mem_out_valid(),
    .mem_out_addr(), .mem_out_type(), .mem_out_data(), .mem_out_ready(1'b1),
    .access_violation(), .violation_host_id(), .violation_addr(), .violation_irq()
  );

  task automatic cafu_transfer(input bit wr, input logic [21:0] addr,
                               input logic [63:0] data, input logic [7:0] be = 8'hff,
                               input logic [63:0] mask = '1);
    int cycles;
    bit responded;
    logic [63:0] result;
    @(negedge cafu_clk);
    cafu_address = addr; cafu_read = !wr; cafu_write = wr;
    cafu_writedata = data; cafu_byteenable = be;
    cycles = 0;
    do begin
      @(posedge cafu_clk);
      cycles++;
      if (cycles > 250) $fatal(1, "CAFU acceptance timeout at %h", addr);
    end while (cafu_waitrequest);
    // Also supports the old router's combinational identity response.
    responded = cafu_readdatavalid;
    result = cafu_readdata;
    @(negedge cafu_clk);
    cafu_read = 0; cafu_write = 0;
    cafu_address = 22'h3ffff8; cafu_writedata = '1; cafu_byteenable = 0;
    if (!wr) begin
      while (!responded) begin
        @(posedge cafu_clk);
        responded = cafu_readdatavalid;
        result = cafu_readdata;
        cycles++;
        if (cycles > 250) $fatal(1, "CAFU response timeout at %h", addr);
      end
      if ((result & mask) !== (data & mask)) $fatal(1, "CAFU %h got %h expected %h", addr, result, data);
    end
    cafu_count++;
  endtask
  task automatic pio_transfer(input bit wr, input logic [21:0] addr,
                              input logic [63:0] data, input logic [7:0] be = 8'hff,
                               input logic [63:0] mask = '1);
    int cycles, lane;
    logic [255:0] expected, read_mask;
    lane = int'(addr[4:3]); expected = 0; expected[lane*64 +: 64] = data;
    read_mask = '1; read_mask[lane*64 +: 64] = mask;
    @(negedge clk);
    s_address = {42'b0, addr[21:5], 5'b0}; s_read = !wr; s_write = wr;
    s_writedata = expected; s_byteenable = {24'b0, be} << (lane*8);
    cycles = 0;
    do begin
      @(posedge clk); cycles++;
      if (cycles > 2000) $fatal(1, "PIO acceptance timeout");
    end while (s_waitrequest);
    @(negedge clk);
    s_read = 0; s_write = 0; s_address = '1; s_writedata = '1; s_byteenable = 0;
    do begin
      @(posedge clk); cycles++;
      if (cycles > 2000) $fatal(1, "PIO response timeout at %h", addr);
    end while (!(wr ? s_writeresponsevalid : s_readdatavalid));
    if (s_response !== 0 || (!wr && (s_readdata & read_mask) !== (expected & read_mask)))
      $fatal(1, "PIO %h got %h expected %h", addr, s_readdata, expected);
    pio_count++;
  endtask
  task automatic reset_all;
    @(negedge cafu_clk); rst_n = 0; cafu_rst_n = 0;
    ceu_stall = 0; drop_response = 0; late_response = 0;
    memory_idle = 1;
    repeat (5) @(negedge cafu_clk);
    rst_n = 1; cafu_rst_n = 1;
    repeat (8) @(negedge cafu_clk);
    if (NATIVE_PROFILE && (memory_cap !== 0 || memory_pause !== 1))
      $fatal(1, "CSR_POLICY_RESET: policy did not reset to paused/zero");
  endtask

  initial begin
    int before_commands;
    reset_all();
    if (NATIVE_PROFILE) begin
      // The vendor ccv_afu_csr_avmm_slave encodes configuration accesses
      // with address[21]=1. Exercise that actual interface representation,
      // including high-dword byte enables; direct PIO tests missed this.
      cafu_transfer(0, 22'h200f00, 64'h03811e98_00010023, 8'h0f, 64'hffffffff);
      cafu_transfer(0, 22'h200f00, 64'h03811e98_00010023, 8'hf0, 64'hffffffff00000000);
      cafu_transfer(0, 22'h200f08, 64'h00000002_00160000);
      cafu_transfer(1, 22'h200f08, 64'h00000006_00000000, 8'h10);
      cafu_transfer(0, 22'h200f08, 64'h00000006_00160000);
      cafu_transfer(1, 22'h200f08, 64'h00000002_00000000, 8'h10);
      cafu_transfer(0, 22'h200f08, 64'h00000002_00160000);
      // Only the implemented DVSEC configuration window is normalized.
      // In particular, tagged memory/CEU aliases must remain unmapped.
      before_commands = ceu_commands;
      cafu_transfer(0, 22'h3c0008, 0);
      cafu_transfer(0, 22'h200e08, 0);
      cafu_transfer(0, 22'h200f40, 0);
      if (ceu_commands != before_commands) $fatal(1, "Configuration tag aliased CEU");
      pio_transfer(0, 22'h1c3040, {32'h20261011,16'h0001,6'b0,memory_status});
      pio_transfer(0, 22'h1c3048, {32'd10,8'b0,2'b01,22'h200f40});
      pio_transfer(1, 22'h1c3040, '1);
      pio_transfer(0, 22'h1c3040, {32'h20261011,16'h0001,6'b0,memory_status});
      memory_status = {5'b00101,5'b00000};
      pio_transfer(0, 22'h1c3040, {32'h20261011,16'h0001,6'b0,memory_status});
      $display("CSR_CASE_PASS: tagged CAFU DVSEC reads/writes and unmapped configuration isolation");
      pio_transfer(0, 22'h1c3008, CAPACITY);
      cafu_transfer(0, 22'h200f18, {32'h3,CAPACITY[63:32]});
      $display("CSR_CAPACITY_PASS: bytes=%0d PIO_capacity CAFU_DVSEC",CAPACITY);
      reset_all();
      // A live core must not publish memory readiness before the slower
      // management clock has observed Mem Enable. Use only public CSRs.
      pio_transfer(1, 22'hf20, 64'h80000000_00000000);
      @(negedge cafu_clk); cafu_clock_run = 0;
      pio_transfer(1, 22'hf08, 64'h00000006_00000000, 8'h30);
      pio_transfer(0, 22'h1c3000, 64'h03, 8'hff, 64'h1b);
      cafu_clock_run = 1;
      repeat (8) @(negedge cafu_clk);
      pio_transfer(0, 22'h1c3000, 64'h1b, 8'hff, 64'h1b);
      // Clearing Mem Enable closes the core immediately, even if the
      // management clock is stopped with an old positive acknowledgement.
      @(negedge cafu_clk); cafu_clock_run = 0;
      pio_transfer(1, 22'hf08, 64'h00000002_00000000, 8'h30);
      pio_transfer(0, 22'h1c3000, 64'h0b, 8'hff, 64'h1b);
      cafu_clock_run = 1;
      repeat (8) @(negedge cafu_clk);
      if (cafu2ip_csr0_cfg_if[2]) $fatal(1, "Mem Enable clear did not reach management clock");
      $display("CSR_CASE_PASS: Mem Enable round-trip readiness, stopped management clock, immediate disable");
      reset_all();
    end
    cafu_transfer(0, 22'h1c0ff0, TEST_ID);
    cafu_transfer(0, 22'h1c0008, 0);
    $display("CSR_CASE_PASS: CAFU identity then real CEU status");
    if (OBJECT_PROFILE) begin
      pio_transfer(0,22'h1c0800,64'h434f424a00000001);
      cafu_transfer(0,22'h1c0810,64'd34359738368);
      pio_transfer(0,22'h1c0818,64'd33317453824);
      cafu_transfer(0,22'h1c0820,64'd1041170432);
      pio_transfer(0,22'h1c0828,64'h01f0780000200400);
      cafu_transfer(0,22'h1c08e0,64'h53fac7000);
      pio_transfer(0,22'h1c08e8,64'h7fffff000);
      cafu_transfer(1,22'h1c0830,64'd32536575);
      pio_transfer(0,22'h1c0830,64'd32536575);
      pio_transfer(1,22'h1c0838,64'h123456789abcdef0);
      cafu_transfer(0,22'h1c0838,64'h123456789abcdef0);
      cafu_transfer(1,22'h1c0840,64'hfedcba9876543210);
      pio_transfer(0,22'h1c0840,64'hfedcba9876543210);
      // Partial record writes are rejected; previous data must be preserved.
      pio_transfer(1,22'h1c0838,64'hbad,8'h0f);
      cafu_transfer(0,22'h1c0838,64'h123456789abcdef0);
      pio_transfer(0,22'h1c0808,64'h26);
      cafu_transfer(1,22'h1c0848,64'd3);
      repeat (100) @(negedge clk);
      pio_transfer(0,22'h1c0850,64'd1);
      cafu_transfer(0,22'h1c0808,64'd6);
      // A disjoint legacy CEU read still reaches its original slave.
      pio_transfer(0,22'h1c0008,0);
      $display("CSR_CASE_PASS: ABI 3 object geometry, board mux, both ingresses, atomic writes and asynchronous completion");
    end
    if (WINDOW_PROFILE) begin
      pio_transfer(0,22'h1c0900,64'h43415057494e0001);
      cafu_transfer(0,22'h1c0970,64'h0010001f00001000);
      pio_transfer(1,22'h1c0940,4); cafu_transfer(1,22'h1c0910,15);
      pio_transfer(1,22'h1c0918,64'h123456789abcdef0);
      cafu_transfer(1,22'h1c0920,64'hfedcba9876543210);
      cafu_transfer(0,22'h1c0918,64'h123456789abcdef0);
      pio_transfer(0,22'h1c0920,64'hfedcba9876543210);
      pio_transfer(1,22'h1c0928,4096); cafu_transfer(1,22'h1c0930,4096);
      pio_transfer(1,22'h1c0938,3); cafu_transfer(1,22'h1c0940,1);
      pio_transfer(0,22'h1c0948,2); cafu_transfer(0,22'h1c0908,64'h40006);
      pio_transfer(0,22'h1c0950,1); cafu_transfer(0,22'h1c0958,4096);
      // A 32-bit fragment must not change the key or permit a later command.
      cafu_transfer(1,22'h1c0918,64'hbad,8'h0f);
      pio_transfer(0,22'h1c0918,64'h123456789abcdef0);
      pio_transfer(1,22'h1c0940,2); cafu_transfer(0,22'h1c0908,64'h40007);
      pio_transfer(1,22'h1c0940,4);
      pio_transfer(1,22'h1c0918,64'h123456789abcdef0);
      cafu_transfer(1,22'h1c0920,64'hfedcba9876543210);
      pio_transfer(1,22'h1c0940,2); cafu_transfer(0,22'h1c0908,6);
      $display("CSR_CASE_PASS: ABI 4 full-key transport on both CSR ingresses, window mint/revoke, partial-write rejection");
    end
    // SAT reset clears valid only. Payload bits are unspecified until written;
    // check the valid bit on initial metadata reads (including in four-state VCS).
    fork
      begin
        repeat (32) begin
          pio_transfer(0, 22'h1c0ff0, TEST_ID);
          pio_transfer(0, 22'h1c0ff8, TEST_CAPS);
          pio_transfer(0, 22'h1c0008, 0);
          pio_transfer(0, 22'h1c0040, 0);
          pio_transfer(0, 22'h1c1000, 0, 8'hff, 64'h10000000);
        end
      end
      begin
        repeat (32) begin
          cafu_transfer(0, 22'h1c0ff0, TEST_ID);
          cafu_transfer(0, 22'h1c0ff8, TEST_CAPS);
          cafu_transfer(0, 22'h1c0008, 0);
          cafu_transfer(0, 22'h1c0040, 0);
          cafu_transfer(0, 22'h1c1000, 0, 8'hff, 64'h10000000);
        end
      end
    join
    $display("CSR_CASE_PASS: concurrent PIO/CAFU CEU/SAT ownership, changing accepted addresses");
    pio_transfer(1, 22'h1c0100, 64'h123456789abcdef0);
    cafu_transfer(0, 22'h1c0100, 64'h123456789abcdef0);
    cafu_transfer(1, 22'h1c0100, 64'h0123456789abcdef);
    pio_transfer(0, 22'h1c0100, 64'h0123456789abcdef);
    for (int i = 0; i < 16; i++) begin
      cafu_transfer(1, 22'h1c1008 + 22'(i*32), 64'h12340000 + 64'(i*4096));
      pio_transfer(0, 22'h1c1008 + 22'(i*32), 64'h12340000 + 64'(i*4096));
    end
    $display("CSR_CASE_PASS: writes/readbacks share actual CEU/SAT state");

    // Exercise every SAT entry through the board CSR path, not direct table
    // ports. Populate the whole table before reading to detect page aliasing.
    // All entries remain invalid; this is configuration transport, not an
    // access-policy bypass. Alternate host and legacy aliases and ingresses.
    for (int i = 0; i < 256; i++) begin
      pio_transfer(1, 22'h1c1008 + 22'(i*32), 64'h1234567800000000 + 64'(i*4096));
      cafu_transfer(1, 22'h001010 + 22'(i*32), 64'h40 + 64'(i*64));
    end
    for (int i = 0; i < 256; i++) begin
      cafu_transfer(0, 22'h1c1008 + 22'(i*32), 64'h1234567800000000 + 64'(i*4096));
      pio_transfer(0, 22'h001010 + 22'(i*32), 64'h40 + 64'(i*64));
      pio_transfer(0, 22'h1c1000 + 22'(i*32), 0, 8'hff, 64'h10000000);
    end
    // The exclusive end must not wrap back to the first entry.
    pio_transfer(1, 22'h1c3008, 64'hfeedface);
    cafu_transfer(1, 22'h003008, 64'hdeadbeef);
    cafu_transfer(0, 22'h001008, 64'h1234567800000000);
    pio_transfer(0, 22'h1c3008, NATIVE_PROFILE ? CAPACITY : 64'h0);
    $display("CSR_CASE_PASS: all 256 SAT entries, both aliases, no page alias or end wrap");

    if (NATIVE_PROFILE) begin
      // Real PCI config ingress: 16-bit MemEnable update uses the high
      // dword's low two byte lanes. Exercise the independent PIO readback.
      cafu_transfer(0, 22'hf00, 64'h03811e98_00010023);
      cafu_transfer(0, 22'hf08, 64'h00000002_00160000);
      cafu_transfer(1, 22'hf08, 64'h00000006_00000000, 8'h30);
      pio_transfer(0, 22'hf08, 64'h00000006_00160000);
      cafu_transfer(0, 22'hf18, {32'h3,CAPACITY[63:32]});
      pio_transfer(1, 22'h1c3020, 64'h0123456789abcdef);
      cafu_transfer(0, 22'h1c3020, 64'h0123456789abcdef);
      cafu_transfer(1, 22'h1c3020, 64'hff00000000000000, 8'h80);
      pio_transfer(0, 22'h1c3020, 64'hff23456789abcdef);
      $display("CSR_CASE_PASS: native Device DVSEC and policy CSRs through CAFU CDC and PIO adapter");
      // Exercise the exact laboratory policy byte through both ingresses.
      // Its datapath meaning is checked by the integrated backend suite;
      // here updates must never slip past pause AND drain qualification.
      cafu_transfer(1, 22'h1c3038, 64'h96, 8'h01);
      pio_transfer(0, 22'h1c3038, 64'h96);
      pio_transfer(1, 22'h1c3000, 0, 8'h01);
      cafu_transfer(1, 22'h1c3038, 64'h16, 8'h01);
      pio_transfer(0, 22'h1c3038, 64'h96);
      pio_transfer(0, 22'h1c3000, 64'h04, 8'hff, 64'h05);
      cafu_transfer(1, 22'h1c3000, 64'h05, 8'h01);
      @(negedge clk); memory_idle = 0;
      pio_transfer(1, 22'h1c3038, 64'h16, 8'h01);
      cafu_transfer(0, 22'h1c3038, 64'h96);
      pio_transfer(0, 22'h1c3000, 64'h05, 8'hff, 64'h07);
      @(negedge clk); memory_idle = 1;
      pio_transfer(1, 22'h1c3038, 64'h16, 8'h01);
      cafu_transfer(0, 22'h1c3038, 64'h16);
      pio_transfer(1, 22'h1c3000, 64'h05, 8'h01);
      $display("CSR_CASE_PASS: policy bit 199 dual-ingress transport, live/busy write rejection and drained update");
    end

    cafu_transfer(0, 22'h151000, 0);
    cafu_transfer(0, 22'h181000, 0);
    cafu_transfer(1, 22'h151000, 64'h0000000200000000, 8'hf0);
    cafu_transfer(0, 22'h181000, 64'h0000000200000000);
    pio_transfer(0, 22'h151f00, 64'h0000000200000000);
    if (!cafu2ip_csr0_cfg_if[2]) $fatal(1, "HDM enable sideband not synchronized");
    cafu_transfer(1, 22'h151010, 64'h0000000080000000, 8'h0f);
    cafu_transfer(1, 22'h151010, 64'h0000001800000000, 8'hf0);
    pio_transfer(0, 22'h151f10, 64'h0000001880000000);
    cafu_transfer(1, 22'h181010, 64'h0000560000000000, 8'h20);
    cafu_transfer(0, 22'h151010, 64'h0000561880000000);
    cafu_transfer(1, 22'h151018, 64'h0000000100000000);
    cafu_transfer(0, 22'h181018, 64'h0000000100000000);
    cafu_transfer(1, 22'h151020, 64'h1200, 8'h0f);
    cafu_transfer(0, 22'h181020, 64'h1600);
    pio_transfer(0, 22'h151f20, 64'h1600);
    $display("CSR_CASE_PASS: HDM local map, aliases, byte enables, commit and shared sideband");
    // Linux clears COMMIT when releasing a decoder. COMMITTED is read-only
    // status and must fall too; otherwise the next probe sees a stale range.
    pio_transfer(1, 22'h151f20, 64'h0, 8'h0f);
    cafu_transfer(0, 22'h181020, NATIVE_PROFILE ? 64'h1000 : 64'h0);
    cafu_transfer(1, 22'h151020, 64'h1200, 8'h0f);
    pio_transfer(0, 22'h151f20, 64'h1600);
    // A low-byte write must retain the committed state. A write to byte 1
    // that clears COMMIT must clear COMMITTED, independently of HOSTONLY.
    pio_transfer(1, 22'h151f20, 64'h2, 8'h01);
    cafu_transfer(0, 22'h181020, NATIVE_PROFILE ? 64'h1600 : 64'h1602);
    cafu_transfer(1, 22'h181020, 64'h0, 8'h02);
    pio_transfer(0, 22'h151f20, NATIVE_PROFILE ? 64'h1000 : 64'h2);
    // Software cannot set COMMITTED by writing its status bit directly.
    pio_transfer(1, 22'h151f20, 64'h400, 8'h0f);
    cafu_transfer(0, 22'h151020, NATIVE_PROFILE ? 64'h1000 : 64'h0);
    $display("CSR_CASE_PASS: HDM decommit, recommit, byte writes and read-only status");
    ceu_stall = 1;
    fork
      cafu_transfer(0, 22'h1c0100, 64'h0123456789abcdef);
      begin
        wait (ceu_read);
        repeat (12) @(negedge clk);
        ceu_stall = 0;
      end
    join
    $display("CSR_CASE_PASS: bounded backpressure without lost/duplicate command");

    // Cancel a CAFU request while the shared target still owns it. The old
    // completion must not satisfy the first transaction after source reset.
    @(negedge cafu_clk); ceu_stall = 1;
    cafu_address = 22'h1c0100; cafu_read = 1; cafu_byteenable = '1;
    do @(posedge cafu_clk); while (cafu_waitrequest);
    @(negedge cafu_clk); cafu_read = 0;
    wait (ceu_read);
    @(negedge cafu_clk); cafu_rst_n = 0; ceu_stall = 0;
    repeat (4) @(negedge cafu_clk);
    cafu_rst_n = 1;
    cafu_transfer(0, 22'h1c0ff8, TEST_CAPS);
    if (csr_fault || cafu_fault) $fatal(1, "source reset poisoned new transaction");
    $display("CSR_CASE_PASS: source-only reset cancels outstanding response");

    drop_response = 1;
    cafu_transfer(0, 22'h1c0008, '1);
    if (!csr_fault) $fatal(1, "missing response did not trip target watchdog");
    before_commands = ceu_commands;
    late_response = 1;
    pio_transfer(0, 22'h1c0ff0, '1);
    cafu_transfer(0, 22'h1c0ff8, '1);
    pio_transfer(1, 22'h1c0100, 0);
    repeat (8) @(negedge cafu_clk);
    if (ceu_commands != before_commands) $fatal(1, "quarantined write reached CEU");
    $display("CSR_CASE_PASS: missing response bounded; late replies and new writes quarantined");
    reset_all();
    ceu_stall = 1;
    pio_transfer(0, 22'h1c0008, '1);
    if (!csr_fault) $fatal(1, "stalled acceptance did not trip target watchdog");
    $display("CSR_CASE_PASS: permanently asserted waitrequest bounded");
    reset_all();
    ceu_stall = 1;
    pio_transfer(1, 22'h1c0100, 64'hbadbadbadbadbadb);
    for(int n=0;n<100 && !csr_fault;n++) @(negedge clk);
    if (!csr_fault) $fatal(1, "stalled write did not trip target watchdog");
    before_commands = ceu_commands;
    ceu_stall = 0;
    repeat (20) @(negedge clk);
    if (ceu_commands != before_commands || ceu_write)
      $fatal(1, "CSR_LATE_WRITE: timed-out unaccepted write reached CEU");
    $display("CSR_CASE_PASS: timed-out pending write cancelled before late target acceptance");
    reset_all();
    @(negedge clk); clock_run = 0;
    cafu_transfer(0, 22'h1c0008, '1);
    if (!cafu_fault) $fatal(1, "stopped target clock did not trip source watchdog");
    clock_run = 1;
    repeat (20) begin
      @(negedge cafu_clk);
      if (cafu_readdatavalid) $fatal(1, "late response escaped quarantine");
    end
    cafu_transfer(0, 22'h1c0ff0, '1);
    $display("CSR_CASE_PASS: stopped destination clock bounded and late response ignored");
    reset_all();
    // The independent source guard must run while the mailbox itself is
    // held in reset by the destination, including reads not yet accepted.
    @(negedge cafu_clk); rst_n = 0;
    cafu_transfer(0, 22'h1c0ff0, '1);
    if (!cafu_fault) $fatal(1, "held destination reset stranded CAFU");
    cafu_transfer(1, 22'h1c0100, 64'hbad);
    @(negedge cafu_clk); rst_n = 1;
    repeat (20) begin
      @(negedge cafu_clk);
      if (cafu_readdatavalid) $fatal(1, "destination reset released a stale response");
    end
    cafu_transfer(0, 22'h1c0ff0, '1);
    $display("CSR_CASE_PASS: held destination reset fails locally and stays quarantined");
    reset_all();
    ceu_stall = 1;
    fork
      cafu_transfer(0, 22'h1c0008, '1);
      begin
        wait (ceu_read);
        @(negedge clk); rst_n = 0;
      end
    join
    if (!cafu_fault) $fatal(1, "reset cancelled accepted read without completion");
    $display("CSR_CASE_PASS: destination reset during accepted read bounded");
    reset_all();
    cafu_transfer(0, 22'h1c0008, 0);
    pio_transfer(0, 22'h1c0ff0, TEST_ID);
    if (csr_fault || cafu_fault) $fatal(1, "reset did not rearm watchdogs");
    $display("CSR_FABRIC_PASS: pio=%0d cafu=%0d pipeline=%0d", pio_count, cafu_count, CFG_PIPELINE);
    $finish;
  end
  initial begin
    #1000000;
    $fatal(1, "CSR fabric test deadlock");
  end
endmodule
