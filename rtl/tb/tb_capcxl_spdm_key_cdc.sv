`timescale 1ns/1ps
module tb_capcxl_spdm_key_cdc;
  import capcxl_pkg::*;
  bit src_clk = 0, dst_clk = 0;
  bit src_running = 1, dst_running = 1;
  int src_half_ps = 5500, dst_half_ps = 1111;
  always begin #(src_half_ps * 1ps); if (src_running) src_clk = !src_clk; end
  initial begin #0.137; forever begin #(dst_half_ps * 1ps); if (dst_running) dst_clk = !dst_clk; end end

  logic src_reset_n = 0, dst_reset_n = 0;
  logic [CAP_TOKEN_WIDTH-1:0] src_key = '0;
  logic src_key_valid = 0;
  wire [CAP_TOKEN_WIDTH-1:0] dst_key;
  wire dst_key_valid;
`ifdef CDC_UNSAFE_DIRECT
  // Negative control: the original raw cross-domain wiring must fail this test.
  assign dst_key = src_key;
  assign dst_key_valid = src_key_valid;
`else
  capcxl_spdm_key_cdc #(.KEY_WIDTH(CAP_TOKEN_WIDTH)) dut (.*);
`endif

  // Exercise the actual consumer, including its one-key-per-reset policy.
  logic [63:0] ceu_read_data;
  logic ceu_read_valid;
  capability_extension_unit ceu (
    .clk(dst_clk), .rst_n(dst_reset_n),
    .req_valid(1'b0), .req_addr('0), .req_is_cxl(1'b0), .req_access_type('0),
    .req_ready(), .rsp_valid(), .rsp_addr(), .rsp_fault(), .rsp_status(),
    .rsp_ready(1'b1), .shadow_regs(), .avmm_address('0), .avmm_read(1'b0),
    .avmm_write(1'b0), .avmm_writedata('0), .avmm_byteenable('0),
    .avmm_readdata(ceu_read_data), .avmm_readdatavalid(ceu_read_valid),
    .avmm_waitrequest(), .spdm_derived_key(dst_key), .spdm_key_valid(dst_key_valid),
    .fault_irq()
  );
  int deliveries = 0, resets = 0, source_resets = 0, cancellations = 0, stopped = 0;
  int reset_races = 0;
  bit expected_valid = 0, previous_valid = 0;
  logic [CAP_TOKEN_WIDTH-1:0] expected_key;
  // First delivered key is immutable until the CEU/destination resets.
  always @(posedge dst_clk) begin
    #0.002;
    if (!dst_reset_n) begin
      if (dst_key_valid || ceu.key_valid) $fatal(1, "valid during destination reset");
      previous_valid = 0;
    end else begin
      if (dst_key_valid) begin
        if (!expected_valid || dst_key !== expected_key)
          $fatal(1, "torn/stale key: got=%h expected=%h expected_valid=%b", dst_key, expected_key, expected_valid);
        if (!previous_valid) deliveries++;
      end else if (previous_valid) $fatal(1, "destination validity dropped without its reset");
      if (ceu.key_valid && ceu.xor_secret_key !== expected_key) $fatal(1, "CEU loaded wrong key");
      previous_valid = dst_key_valid;
    end
  end

  task automatic reset_both;
    #0.271;
    src_reset_n = 0; dst_reset_n = 0; src_key_valid = 0;
    expected_valid = 0; previous_valid = 0; resets++;
    #0.013;
    if (dst_key_valid) $fatal(1, "reset assertion was not asynchronous");
    #40;
    src_reset_n = 1;
    #3.173; dst_reset_n = 1;
    repeat (8) @(negedge src_clk);
  endtask

  task automatic publish(input logic [CAP_TOKEN_WIDTH-1:0] key, input bit update_expected = 1);
    @(negedge src_clk);
    src_key = key; src_key_valid = 1;
    if (update_expected) begin expected_key = key; expected_valid = 1; end
  endtask

  task automatic await_delivery;
    int limit;
    limit = 0;
    while (!ceu.key_valid && limit < 300) begin @(negedge dst_clk); limit++; end
    if (!ceu.key_valid || !dst_key_valid) $fatal(1, "key delivery timeout");
    repeat (5) @(negedge dst_clk);
  endtask

  initial begin
    // Every key pattern, both faster-source and faster-destination ratios.
    for (int ratio = 0; ratio < 3; ratio++) begin
      case (ratio)
        0: begin src_half_ps = 5500; dst_half_ps = 1111; end
        1: begin src_half_ps = 769; dst_half_ps = 4301; end
        2: begin src_half_ps = 2003; dst_half_ps = 2011; end
      endcase
      for (int value = 0; value < (1 << CAP_TOKEN_WIDTH); value++) begin
        reset_both();
        repeat (value % 7) @(negedge src_clk);
        publish(CAP_TOKEN_WIDTH'(value));
        await_delivery();
        // Source reset/re-key must preserve the CEU's already accepted key.
        #0.193; src_reset_n = 0; src_key_valid = 0; source_resets++;
        #29.317; src_reset_n = 1;
        publish(CAP_TOKEN_WIDTH'(~value), 0);
        repeat (35) @(negedge src_clk);
        // A destination reset must redeliver the still-valid source session.
        #0.227; dst_reset_n = 0; previous_valid = 0; resets++;
        #17.713;
        expected_key = CAP_TOKEN_WIDTH'(~value); expected_valid = 1;
        dst_reset_n = 1;
        await_delivery();
      end
    end
    src_half_ps = 3701; dst_half_ps = 1111;
    // Cancel transfers at different phases before the request becomes visible.
    for (int phase = 0; phase < 12; phase++) begin
      reset_both();
      @(negedge dst_clk); dst_running = 0; stopped++;
      publish(CAP_TOKEN_WIDTH'(phase));
      repeat (phase % 4) @(negedge src_clk);
      #(phase * 0.071 + 0.029);
      src_reset_n = 0; src_key_valid = 0; expected_valid = 0; cancellations++;
      #31; src_reset_n = 1;
      dst_running = 1;
      repeat (25) @(negedge dst_clk);
      if (dst_key_valid) $fatal(1, "cancelled key was delivered");
      publish(CAP_TOKEN_WIDTH'(phase + 23));
      await_delivery();
    end
    // Sweep source reset across request generation, synchronization, capture,
    // and acknowledgment while both clocks run. Already delivered keys stay;
    // cancelled keys must never appear after a later source publication.
    for (int phase = 0; phase < 40; phase++) begin
      reset_both();
      publish(CAP_TOKEN_WIDTH'(phase));
      #(phase * 0.731 + 0.029);
      src_reset_n = 0; src_key_valid = 0; source_resets++; reset_races++;
      #0.013;
      if (!dst_key_valid) begin expected_valid = 0; cancellations++; end
      #23.319; src_reset_n = 1;
      publish(CAP_TOKEN_WIDTH'(phase ^ 6'h35), !dst_key_valid);
      await_delivery();
      // Reset destination alone at varying phases of a newly offered key.
      reset_both();
      publish(CAP_TOKEN_WIDTH'(phase ^ 6'h2a));
      #(phase * 0.719 + 0.037);
      dst_reset_n = 0; previous_valid = 0; resets++; reset_races++;
      #19.127; dst_reset_n = 1;
      await_delivery();
    end
    // Pending mailbox survives a stopped destination clock.
    reset_both();
    @(negedge dst_clk); dst_running = 0; stopped++;
    publish('1);
    repeat (35) @(negedge src_clk);
    if (dst_key_valid) $fatal(1, "delivery without destination clock");
    dst_running = 1; await_delivery();
    // Reset both endpoints while the source clock is stopped, then restart.
    @(negedge src_clk); src_running = 0; stopped++;
    src_reset_n = 0; dst_reset_n = 0; src_key_valid = 0;
    expected_valid = 0; previous_valid = 0; resets++;
    #17; src_reset_n = 1; dst_reset_n = 1;
    repeat (20) @(negedge dst_clk);
    if (dst_key_valid) $fatal(1, "phantom key after stopped-clock reset");
    src_running = 1;
    publish(CAP_TOKEN_WIDTH'(21)); await_delivery();
    $display("SPDM_KEY_CDC_PASS: deliveries=%0d resets=%0d source_resets=%0d cancelled=%0d stopped=%0d reset_races=%0d", deliveries, resets, source_resets, cancellations, stopped, reset_races);
    $finish;
  end
  initial begin #5000000; $fatal(1, "test timeout"); end
endmodule
