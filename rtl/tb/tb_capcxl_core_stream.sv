`timescale 1ns/1ps

// Saturated independent 64-byte channels, using the same DUT and scoreboard
// as the finite-batch benchmark. QD is offered credit, not claimed DUT capacity.
module tb_capcxl_core_stream;
  tb_capcxl_core_bench h();
  localparam logic [51:0] BASE = 52'h10000000;
  int count = 512, credit = 1;
  string direction = "read";
  bit measuring = 0;
  int ar_sent = 0, aw_sent = 0, r_done = 0, b_done = 0;
  int max_reads = 0, max_writes = 0, max_total = 0;
  real read_accept[4096], write_accept[4096];
  real read_present[4096], write_present[4096];
  real r_latency[$], w_latency[$], r_admission[$], w_admission[$];
  real r_intervals[$], w_intervals[$];
  real r_present_to_response[$], w_present_to_response[$];
  longint unsigned r_stalls = 0, b_stalls = 0;
  bit read_bypassed = 0, write_bypassed = 0;
  longint unsigned measured_cycles = 0, idle_cycles = 0, authorization_cycles = 0;
  longint unsigned forward_cycles = 0, backend_wait_cycles = 0;
  longint unsigned response_stall_cycles = 0, completion_cycles = 0, retire_admit_cycles = 0;

  initial begin
    repeat (10000000) @(posedge h.clk);
    $fatal(1, "STREAM_FAIL: watchdog");
  end

  // Disjoint cycle buckets for the single shared board slot. Completion
  // includes a simultaneous admission; overlap is a separate subset count.
`ifdef BENCH_MC_FRONTEND
  generate if (`BENCH_MODE == 1) begin : attribution
    bit slot_active = 0, backend_issued = 0;
    always @(posedge h.clk) if (measuring) begin
      measured_cycles++;
      if ((h.ip.bvalid && h.ip.bready) || (h.ip.rvalid && h.ip.rready && h.ip.r.last)) begin
        completion_cycles++;
        if ((h.ip.awvalid && h.ip.awready) || (h.ip.arvalid && h.ip.arready))
          retire_admit_cycles++;
        slot_active <= 0;
      end else if (h.ip.bvalid || h.ip.rvalid) response_stall_cycles++;
      else if (!slot_active) idle_cycles++;
      else if (h.mc.awvalid || h.mc.arvalid) forward_cycles++;
      else if (!backend_issued) authorization_cycles++;
      else backend_wait_cycles++;
      if ((h.ip.awvalid && h.ip.awready) || (h.ip.arvalid && h.ip.arready)) begin
        slot_active <= 1;
        backend_issued <= 0;
      end
      if ((h.mc.awvalid && h.mc.awready) || (h.mc.arvalid && h.mc.arready))
        backend_issued <= 1;
    end
  end endgenerate
`endif

  always @(posedge h.clk) if (measuring) begin
    if (h.MC_FRONTEND) begin
      if (h.ip.awvalid && h.ip.awready && h.ip.arvalid && h.ip.arready)
        $fatal(1, "STREAM_FAIL: board admitted both directions");
      if (!h.ip.arvalid || h.ip.arready)
        read_bypassed = 0;
      else if (h.ip.awvalid && h.ip.awready) begin
        if (read_bypassed) $fatal(1, "STREAM_FAIL: pending read bypassed twice");
        read_bypassed = 1;
      end
      if (!h.ip.awvalid || h.ip.awready)
        write_bypassed = 0;
      else if (h.ip.arvalid && h.ip.arready) begin
        if (write_bypassed) $fatal(1, "STREAM_FAIL: pending write bypassed twice");
        write_bypassed = 1;
      end
    end
    if (h.ip.arvalid && h.ip.arready) begin
      if (ar_sent != 0) r_intervals.push_back($realtime - read_accept[ar_sent-1]);
      read_accept[ar_sent] = $realtime;
      r_admission.push_back($realtime - read_present[ar_sent]);
      ar_sent++;
    end
    if (h.ip.awvalid && h.ip.awready) begin
      if (aw_sent != 0) w_intervals.push_back($realtime - write_accept[aw_sent-1]);
      write_accept[aw_sent] = $realtime;
      w_admission.push_back($realtime - write_present[aw_sent]);
      aw_sent++;
    end
    if (h.ip.rvalid && !h.ip.rready) r_stalls++;
    if (h.ip.bvalid && !h.ip.bready) b_stalls++;
    if (h.ip.rvalid && h.ip.rready) begin
      if (r_done >= ar_sent || h.ip.r.id !== 8'(r_done % 128) ||
          h.ip.r.resp !== 0 || !h.ip.r.last || h.ip.r.data !== h.pattern(BASE))
        $fatal(1, "STREAM_FAIL: read completion or data mismatch");
      r_latency.push_back($realtime - read_accept[r_done]);
      r_present_to_response.push_back($realtime - read_present[r_done]);
      r_done++;
    end
    if (h.ip.bvalid && h.ip.bready) begin
      if (b_done >= aw_sent || h.ip.b.id !== 8'(128 + b_done % 128) || h.ip.b.resp !== 0)
        $fatal(1, "STREAM_FAIL: write completion mismatch");
      w_latency.push_back($realtime - write_accept[b_done]);
      w_present_to_response.push_back($realtime - write_present[b_done]);
      b_done++;
    end
    if (ar_sent - r_done > max_reads) max_reads = ar_sent - r_done;
    if (aw_sent - b_done > max_writes) max_writes = aw_sent - b_done;
    if (ar_sent + aw_sent - r_done - b_done > max_total)
      max_total = ar_sent + aw_sent - r_done - b_done;
  end

  task automatic read_producer;
    for (int i = 0; i < count; i++) begin
      @(negedge h.clk);
      while (i - r_done >= credit) @(negedge h.clk);
      h.ip.ar = '0;
      h.ip.ar.addr = BASE;
      h.ip.ar.id = 8'(i % 128);
      h.ip.ar.size = 6;
      h.ip.ar.burst = 1;
      read_present[i] = $realtime;
      h.ip.arvalid = 1;
      do @(posedge h.clk); while (!h.ip.arready);
      @(negedge h.clk);
      h.ip.arvalid = 0;
    end
  endtask

  task automatic write_producer;
    for (int i = 0; i < count; i++) begin
      @(negedge h.clk);
      while (i - b_done >= credit) @(negedge h.clk);
      h.ip.aw = '0;
      h.ip.aw.addr = BASE + 128;
      h.ip.aw.id = 8'(128 + i % 128);
      h.ip.aw.size = 6;
      h.ip.aw.burst = 1;
      write_present[i] = $realtime;
      h.ip.awvalid = 1;
      do @(posedge h.clk); while (!h.ip.awready);
      @(negedge h.clk);
      h.ip.awvalid = 0;
    end
  endtask

  task automatic data_producer;
    for (int i = 0; i < count; i++) begin
      @(negedge h.clk);
      h.ip.wvalid = 1;
      h.ip.w.data = h.pattern(BASE + 128);
      h.ip.w.strb = '1;
      h.ip.w.last = 1;
      do @(posedge h.clk); while (!h.ip.wready);
      @(negedge h.clk);
      h.ip.wvalid = 0;
    end
  endtask

  function automatic real mean(input real values[$]);
    real total;
    total = 0;
    foreach (values[i]) total += values[i];
    return values.size() ? total / real'(values.size()) : 0;
  endfunction

  function automatic real percentile(input real values[$], input int percent);
    int index;
    if (!values.size()) return 0;
    values.sort();
    index = (values.size() * percent + 99) / 100 - 1;
    return values[index];
  endfunction

  initial begin : run
    real latency, admission, started, duration;
    longint unsigned before_w, before_r, before_checks;
    bit reads, writes;
    void'($value$plusargs("COUNT=%d", count));
    void'($value$plusargs("QD=%d", credit));
    void'($value$plusargs("DIRECTION=%s", direction));
    if (!$test$plusargs("EXTERNAL_DRIVER") || count < 1 || count > 4096 || credit < 1 ||
        !(direction == "read" || direction == "write" || direction == "mixed"))
      $fatal(1, "STREAM_SETUP: invalid arguments");
    reads = direction != "write";
    writes = direction != "read";
    wait (h.bench_ready);
    h.write_transaction(0, latency, admission);
    h.write_transaction(2, latency, admission);
    // Finish setup/readback before the measured channel streams.
    h.read_transaction(0, 0, latency, admission);
    h.read_transaction(2, 0, latency, admission);
    @(negedge h.clk);
    before_w = h.backend_w_bytes;
    before_r = h.backend_r_bytes;
    before_checks = h.check_requests;
    started = $realtime;
    measuring = 1;
    fork
      if (reads) read_producer();
      if (writes) write_producer();
      if (writes) data_producer();
      begin
        wait ((!reads || r_done == count) && (!writes || b_done == count));
        duration = $realtime - started;
      end
    join
    @(negedge h.clk);
    measuring = 0;
    if (h.backend_w_bytes - before_w != 64'(writes ? count * 64 : 0) ||
        h.backend_r_bytes - before_r != 64'(reads ? count * 64 : 0) ||
        (h.MODE == 1 && h.check_requests - before_checks != 64'(count * (int'(reads) + int'(writes)))))
      $fatal(1, "STREAM_FAIL: missing/duplicate backend traffic or SAT check");
    $display("STREAM_CYCLES {\"backend_delay_cycles\":%0d,\"measured_cycles\":%0d,\"idle_cycles\":%0d,\"authorization_cycles\":%0d,\"forward_cycles\":%0d,\"backend_wait_cycles\":%0d,\"response_stall_cycles\":%0d,\"completion_cycles\":%0d,\"retire_admit_cycles\":%0d}",
      h.backend_delay, measured_cycles, idle_cycles, authorization_cycles, forward_cycles,
      backend_wait_cycles, response_stall_cycles, completion_cycles, retire_admit_cycles);
    $display("STREAM_WAIT {\"read_admission_max_ns\":%0.3f,\"write_admission_max_ns\":%0.3f,\"read_present_to_response_mean_ns\":%0.3f,\"write_present_to_response_mean_ns\":%0.3f,\"read_present_to_response_p99_ns\":%0.3f,\"write_present_to_response_p99_ns\":%0.3f,\"read_present_to_response_max_ns\":%0.3f,\"write_present_to_response_max_ns\":%0.3f}",
      percentile(r_admission, 100), percentile(w_admission, 100),
      mean(r_present_to_response), mean(w_present_to_response),
      percentile(r_present_to_response, 99), percentile(w_present_to_response, 99),
      percentile(r_present_to_response, 100), percentile(w_present_to_response, 100));
    $display("STREAM_RESULT {\"mode\":%0d,\"mc_frontend\":%0d,\"clock_ns\":%0.3f,\"direction\":\"%s\",\"count_per_direction\":%0d,\"offered_qd\":%0d,\"backpressure\":%0d,\"max_accepted_reads\":%0d,\"max_accepted_writes\":%0d,\"max_accepted_total\":%0d,\"read_bytes\":%0d,\"write_bytes\":%0d,\"duration_ns\":%0.3f,\"aggregate_gb_s\":%0.6f,\"read_gb_s\":%0.6f,\"write_gb_s\":%0.6f,\"read_latency_mean_ns\":%0.3f,\"write_latency_mean_ns\":%0.3f,\"read_latency_p50_ns\":%0.3f,\"read_latency_p99_ns\":%0.3f,\"write_latency_p50_ns\":%0.3f,\"write_latency_p99_ns\":%0.3f,\"read_admission_mean_ns\":%0.3f,\"write_admission_mean_ns\":%0.3f,\"read_accept_interval_ns\":%0.3f,\"write_accept_interval_ns\":%0.3f,\"r_stall_cycles\":%0d,\"b_stall_cycles\":%0d}",
      h.MODE, h.MC_FRONTEND, h.clock_ns, direction, count, credit, h.stall,
      max_reads, max_writes, max_total, r_done*64, b_done*64, duration,
      real'((r_done+b_done)*64)/duration, real'(r_done*64)/duration, real'(b_done*64)/duration,
      mean(r_latency), mean(w_latency), percentile(r_latency, 50), percentile(r_latency, 99),
      percentile(w_latency, 50), percentile(w_latency, 99), mean(r_admission), mean(w_admission),
      mean(r_intervals), mean(w_intervals), r_stalls, b_stalls);
    // Independent readback of the written line is outside the timed region.
    h.read_transaction(2, 0, latency, admission);
    $display("STREAM_PASS: checked bytes, IDs, SAT counts, completion and readback");
    $finish;
  end
endmodule
