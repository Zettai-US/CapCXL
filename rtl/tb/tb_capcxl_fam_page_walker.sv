`timescale 1ns/1ps
module tb_capcxl_fam_page_walker #(parameter int unsigned USE_CEU = 0);
  logic clk = 0;
  always #5 clk <= ~clk;
  logic rst_n = 0, req_valid = 0, req_ready;
  logic [63:0] req_npa = 64'habc;
  logic [31:0] req_bytes = 4;
  logic [2:0] req_access = 1;
  logic [63:0] cfg_root = 64'h1000, cfg_pt_base = 64'h1000;
  logic [64:0] cfg_pt_top = 65'h5000;
  logic [63:0] cfg_data_base = 64'h8000;
  logic [64:0] cfg_data_top = 65'h80000000;
  logic mem_req_valid, mem_req_ready = 1, mem_rsp_valid = 0, mem_rsp_ready;
  logic [63:0] mem_req_addr, mem_rsp_data = 0;
  logic [31:0] mem_req_id, mem_rsp_id = 0;
  logic mem_rsp_error = 0;
  logic rsp_valid, rsp_ready = 1, rsp_fault;
  logic [63:0] rsp_fama;
  logic [4:0] rsp_reason;
  // Capability fixtures are intentionally unused in the standalone configuration.
  /* verilator lint_off UNUSEDSIGNAL */
  logic cap_tag = 1, cap_sealed = 0;
  logic [63:0] cap_base = 0;
  logic [64:0] cap_top = {1'b1, 64'b0};
  logic [2:0] cap_perms = 3'b111;
  logic [31:0] cap_epoch = 7, current_epoch = 7;
  /* verilator lint_on UNUSEDSIGNAL */
  logic context_quiescent;
  int mode = 0, fetches = 0, checks = 0;
  generate
    if (USE_CEU != 0) begin : integrated
      capcxl_cheri_ceu #(.TIMEOUT_CYCLES(16)) dut (.*);
    end else begin : standalone
      logic [3:0] reason;
      capcxl_fam_page_walker #(.TIMEOUT_CYCLES(16)) dut (.rsp_reason(reason), .*);
      assign rsp_reason = {1'b0, reason};
      assign context_quiescent = req_ready;
    end
  endgenerate

  // A synchronous protected metadata-memory responder, not a firmware walker.
  initial begin
    forever begin
    @(negedge clk);
    mem_rsp_valid = 0;
    mem_rsp_error = 0;
    if (mem_req_valid && mem_req_ready) begin
      assert (mem_req_addr >= cfg_pt_base && mem_req_addr + 8 <= cfg_pt_top)
        else $fatal(1, "unprotected PTE fetch");
      fetches++;
      mem_rsp_id = mem_req_id;
      case (mem_req_addr)
        64'h1000: mem_rsp_data = 64'h200d;
        64'h2000: mem_rsp_data = mode == 2 ? 64'h4000000f : 64'h300d;
        64'h3000: mem_rsp_data = mode == 1 ? 64'h40000f : 64'h400d;
        64'h4000: mem_rsp_data = 64'h800f;
        default: mem_rsp_data = 0;
      endcase
      case (mode)
        3: mem_rsp_data = 0;
        4: mem_rsp_data = mem_rsp_data | 64'h20;
        5: mem_rsp_data = mem_rsp_data & ~64'h8;
        6: mem_rsp_data = 64'h900d;
        7: if (mem_req_addr == 64'h3000) mem_rsp_data = 64'h40100f;
        8: mem_rsp_error = 1;
        10: mem_rsp_id = mem_req_id + 32'd100;
        11: if (mem_req_addr == 64'h4000) mem_rsp_data = 64'h100f;
        default: ;
      endcase
      // Hold the response until the following positive edge observes FETCH's
      // handshake; WAIT_RESPONSE consumes it on the next positive edge.
      if (mode != 9) begin
        @(posedge clk); #1;
        mem_rsp_valid = 1;
        @(posedge clk); #1;
        assert (mem_rsp_ready) else $fatal(1, "responder not ready");
        mem_rsp_valid = 0;
      end
    end
    end
  end

  task automatic walk(input logic [4:0] reason, input logic [63:0] address);
    int cycles;
    @(negedge clk);
    while (!req_ready) @(negedge clk);
    fetches = 0;
    req_valid = 1;
    @(negedge clk); req_valid = 0;
    cycles = 0;
    while (!rsp_valid && cycles < 100) begin
      @(negedge clk); cycles++;
    end
    assert (rsp_valid && rsp_reason == reason && rsp_fault == (reason != 0))
      else $fatal(1, "mode=%d expected=%d got=%d valid=%d", mode, reason, rsp_reason, rsp_valid);
    assert (rsp_fama == address) else $fatal(1, "unexpected translation %h", rsp_fama);
    checks++;
    @(negedge clk);
  endtask

  initial begin
    repeat (2) @(negedge clk); rst_n = 1;
    walk(0, 64'h8abc); assert (fetches == 4) else $fatal(1, "4K walk depth");
    mode = 1; walk(0, 64'h400abc); assert (fetches == 3) else $fatal(1, "2M walk depth");
    mode = 2; walk(0, 64'h40000abc); assert (fetches == 2) else $fatal(1, "1G walk depth");
    mode = 3; walk(2, 0);
    mode = 4; walk(2, 0);
    mode = 5; req_access = 3; walk(3, 0); req_access = 1;
    mode = 6; walk(4, 0); assert (fetches == 1) else $fatal(1, "outside PT aperture fetched");
    mode = 7; walk(2, 0);
    mode = 8; walk(5, 0);
    mode = 9; walk(6, 0);
    mode = 10; walk(6, 0);
    mode = 11; cfg_data_base = 0; walk(4, 0); cfg_data_base = 64'h8000;
    mode = 0; req_npa = 64'hfff; req_bytes = 2; walk(7, 0);
    req_npa = 64'habc; req_bytes = 4;
    cfg_root = 64'h1001; walk(4, 0); assert (fetches == 0) else $fatal(1, "bad root fetched");
    cfg_root = 64'h1000; req_npa = 64'h1000000000000; walk(1, 0);
    req_npa = 64'habc; mem_req_ready = 0; walk(6, 0); mem_req_ready = 1;
    if (USE_CEU != 0) begin
      cap_tag = 0; walk(17, 0);
      assert (fetches == 0) else $fatal(1, "invalid capability issued page-table reads");
      cap_tag = 1; cap_sealed = 1; walk(18, 0); cap_sealed = 0;
      current_epoch = 8; walk(19, 0); current_epoch = 7;
      cap_perms = 2; walk(20, 0); cap_perms = 7;
      cap_top = 65'habd; walk(21, 0); cap_top = {1'b1, 64'b0};
      assert (fetches == 0) else $fatal(1, "bounds fault issued page-table reads");
    end
    rsp_ready = 0; walk(0, 64'h8abc);
    repeat (4) begin
      @(negedge clk);
      assert (rsp_valid && !rsp_fault && rsp_fama == 64'h8abc && !req_ready)
        else $fatal(1, "blocked response changed");
    end
    rsp_ready = 1;
    @(negedge clk);
    assert (context_quiescent) else $fatal(1, "context not drained");
    @(negedge clk); rst_n = 0; #1;
    assert (!rsp_valid && !mem_req_valid) else $fatal(1, "reset outputs");
    $display("PASS: %0d walker cases, aperture protection, late-ID rejection and backpressure", checks);
    $finish;
  end
  initial begin
    #30000;
    $fatal(1, "test timeout");
  end
endmodule
