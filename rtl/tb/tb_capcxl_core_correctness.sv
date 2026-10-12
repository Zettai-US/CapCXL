`timescale 1ns/1ps

// Directed correctness probes use the benchmark's real DUT wiring. No RTL
// signals are forced; all configuration and transactions use public ports.
module tb_capcxl_core_correctness;
  tb_capcxl_core_bench h();
  localparam logic [51:0] BASE = 52'h10000000;
  string test_case;
  bit trace_enabled = 0;
  longint unsigned trace_start, last_accept;
  int accepted_reads = 0, completed_reads = 0;
  bit watch_denied_write = 0;
  longint unsigned aw_count = 0, ar_count = 0, b_count = 0, r_count = 0;
  longint unsigned expected_w_beats = 0, accepted_w_beats = 0;
  bit held_aw = 0, held_ar = 0, held_w = 0;
  bit fairness_enabled = 0, read_bypassed = 0, write_bypassed = 0;
  logic [31:0] random_state = 32'h1;
  logic [$bits(h.mc.aw)-1:0] previous_aw, previous_ar;
  logic [$bits(h.mc.w)-1:0] previous_w;

  initial begin
    repeat (20000) @(posedge h.clk);
    $fatal(1, "AUDIT_FAIL: %s watchdog expired", test_case);
  end

  always @(posedge h.clk) begin
    if (h.rst_n) begin
      if (fairness_enabled) begin
        if (h.ip.awvalid && h.ip.awready && h.ip.arvalid && h.ip.arready)
          $fatal(1, "AUDIT_FAIL: board admitted both directions");
        if (!h.ip.arvalid || h.ip.arready)
          read_bypassed = 0;
        else if (h.ip.awvalid && h.ip.awready) begin
          if (read_bypassed) $fatal(1, "AUDIT_FAIL: pending read bypassed twice");
          read_bypassed = 1;
        end
        if (!h.ip.awvalid || h.ip.awready)
          write_bypassed = 0;
        else if (h.ip.arvalid && h.ip.arready) begin
          if (write_bypassed) $fatal(1, "AUDIT_FAIL: pending write bypassed twice");
          write_bypassed = 1;
        end
      end
      if (h.ip.wvalid && h.ip.wready) accepted_w_beats++;
      if (h.ip.arvalid && h.ip.arready) ar_count++;
      if (h.ip.bvalid && h.ip.bready) begin
        b_count++;
        if (accepted_w_beats != expected_w_beats)
          $fatal(1, "AUDIT_FAIL: B before all write data was consumed");
      end
      // A retiring B may coincide with the next AW. Check the completed
      // transaction's data before accounting for the newly admitted write.
      if (h.ip.awvalid && h.ip.awready) begin
        aw_count++;
        expected_w_beats += longint'(h.ip.aw.len) + 1;
      end
      if (h.ip.rvalid && h.ip.rready && h.ip.r.last) r_count++;
      if (b_count > aw_count || r_count > ar_count)
        $fatal(1, "AUDIT_FAIL: response without a corresponding request");
      if (held_aw && (!h.mc.awvalid || h.mc.aw !== previous_aw))
        $fatal(1, "AUDIT_FAIL: AW changed while stalled");
      if (held_ar && (!h.mc.arvalid || h.mc.ar !== previous_ar))
        $fatal(1, "AUDIT_FAIL: AR changed while stalled");
      if (held_w && (!h.mc.wvalid || h.mc.w !== previous_w))
        $fatal(1, "AUDIT_FAIL: W changed while stalled");
      held_aw <= h.mc.awvalid && !h.mc.awready;
      held_ar <= h.mc.arvalid && !h.mc.arready;
      held_w <= h.mc.wvalid && !h.mc.wready;
      previous_aw <= h.mc.aw;
      previous_ar <= h.mc.ar;
      previous_w <= h.mc.w;
    end
    if (watch_denied_write && h.mem.awvalid && h.mem.awready && h.mem.aw.addr == BASE + 128)
      $fatal(1, "AUDIT_FAIL: concurrent_owner denied write reached SRAM using the allowed read decision");
    if (trace_enabled) begin
      if (h.ip.arvalid && h.ip.arready) begin
        trace_start = h.cycle;
        if (accepted_reads != 0)
          $display("AUDIT_INTERVAL: accepted_read_cycles=%0d", h.cycle - last_accept);
        last_accept = h.cycle;
        accepted_reads++;
        $display("AUDIT_TRACE: cycle=%0d AR accepted", h.cycle);
      end
      if (h.sat_path.dut.sat_req_valid && h.sat_path.dut.sat_req_ready)
        $display("AUDIT_TRACE: cycle=%0d SAT request accepted", h.cycle);
      if (h.sat_path.dut.sat_out_valid)
        $display("AUDIT_TRACE: cycle=%0d SAT decision available", h.cycle);
      if (h.mem.arvalid && h.mem.arready)
        $display("AUDIT_TRACE: cycle=%0d SRAM AR accepted; added_cycles=%0d", h.cycle, h.cycle - trace_start);
      if (h.ip.rvalid && h.ip.rready && h.ip.r.last) begin
        completed_reads++;
        $display("AUDIT_TRACE: cycle=%0d R completed; latency_cycles=%0d", h.cycle, h.cycle - trace_start);
      end
    end
  end

  task automatic send_ar(input logic [51:0] addr, input int length, input logic [7:0] id,
                         input logic [2:0] size = 6, input logic [1:0] burst = 1);
    @(negedge h.clk);
    h.ip.ar = '0;
    h.ip.ar.addr = addr;
    h.ip.ar.len = 10'(length - 1);
    h.ip.ar.size = size;
    h.ip.ar.burst = burst;
    h.ip.ar.id = id;
    h.ip.arvalid = 1;
    do @(posedge h.clk); while (!h.ip.arready);
    @(negedge h.clk);
    h.ip.arvalid = 0;
  endtask

  task automatic send_aw(input logic [51:0] addr, input int length, input logic [7:0] id,
                         input logic [2:0] size = 6, input logic [1:0] burst = 1);
    @(negedge h.clk);
    h.ip.aw = '0;
    h.ip.aw.addr = addr;
    h.ip.aw.len = 10'(length - 1);
    h.ip.aw.size = size;
    h.ip.aw.burst = burst;
    h.ip.aw.id = id;
    h.ip.awvalid = 1;
    do @(posedge h.clk); while (!h.ip.awready);
    @(negedge h.clk);
    h.ip.awvalid = 0;
  endtask

  task automatic send_data(input logic [51:0] addr, input int length);
    @(negedge h.clk);
    for (int i = 0; i < length; i++) begin
      h.ip.wvalid = 1;
      h.ip.w.data = h.pattern(addr + 52'(64*i));
      h.ip.w.strb = '1;
      h.ip.w.last = i == length - 1;
      h.ip.w.user = 0;
      do @(posedge h.clk); while (!h.ip.wready);
      @(negedge h.clk);
    end
    h.ip.wvalid = 0;
  endtask

  task automatic read_boundary;
    longint unsigned prior_reads;
    prior_reads = h.backend_ar;
    // Two 64-byte beats in one 4 KiB page, but only the first is authorized.
    send_ar(BASE, 2, 8'h11);
    for (int i = 0; i < 2; i++) begin
      do @(posedge h.clk); while (!(h.ip.rvalid && h.ip.rready));
      if (h.ip.r.resp !== 2'b10 || h.ip.r.data !== '0)
        $fatal(1, "AUDIT_FAIL: read_boundary leaked data or returned success");
      if (h.ip.r.id !== 8'h11 || h.ip.r.last !== (i == 1))
        $fatal(1, "AUDIT_FAIL: read_boundary malformed error burst");
    end
    if (h.backend_ar != prior_reads)
      $fatal(1, "AUDIT_FAIL: read_boundary forwarded a rejected burst");
  endtask

  task automatic write_boundary;
    longint unsigned prior_writes;
    prior_writes = h.backend_w_bytes;
    fork
      send_aw(BASE, 2, 8'h22);
      send_data(BASE, 2);
      begin
        do @(posedge h.clk); while (!(h.ip.bvalid && h.ip.bready));
        if (h.ip.b.resp !== 2'b10 || h.ip.b.id !== 8'h22)
          $fatal(1, "AUDIT_FAIL: write_boundary out-of-region burst completed with OKAY; SRAM bytes=%0d", h.backend_w_bytes - prior_writes);
      end
    join
    if (h.backend_w_bytes != prior_writes)
      $fatal(1, "AUDIT_FAIL: write_boundary unauthorized bytes reached SRAM");
  endtask

  task automatic denied_read_burst;
    h.host_id = 16'h43;
    send_ar(BASE, 16, 8'h33);
    for (int i = 0; i < 16; i++) begin
      do @(posedge h.clk); while (!(h.ip.rvalid && h.ip.rready));
      if (h.ip.r.last !== (i == 15))
        $fatal(1, "AUDIT_FAIL: denied_read_burst RLAST at beat %0d, expected beat 15", i);
      if (h.ip.r.resp !== 2'b10 || h.ip.r.id !== 8'h33)
        $fatal(1, "AUDIT_FAIL: denied_read_burst wrong response");
    end
  endtask

  task automatic denied_write;
    int data_accepted;
    data_accepted = 0;
    h.host_id = 16'h43;
    fork
      send_aw(BASE, 1, 8'h44);
      begin
        @(negedge h.clk);
        h.ip.wvalid = 1;
        h.ip.w.data = h.pattern(BASE);
        h.ip.w.strb = '1;
        h.ip.w.last = 1;
        do @(posedge h.clk); while (!h.ip.wready);
        data_accepted++;
        @(negedge h.clk);
        h.ip.wvalid = 0;
      end
      begin
        do @(posedge h.clk); while (!(h.ip.bvalid && h.ip.bready));
        if (data_accepted != 1)
          $fatal(1, "AUDIT_FAIL: denied_write B response issued before W data was accepted");
        if (h.ip.b.resp !== 2'b10 || h.ip.b.id !== 8'h44)
          $fatal(1, "AUDIT_FAIL: denied_write missing error response");
      end
    join
  endtask

  task automatic concurrent_owner;
    watch_denied_write = 1;
    fork
      begin
        send_ar(BASE, 1, 8'h55);
        do @(posedge h.clk); while (!(h.ip.rvalid && h.ip.rready));
        if (h.ip.r.resp !== 0 || h.ip.r.data !== h.pattern(BASE) || h.ip.r.id !== 8'h55)
          $fatal(1, "AUDIT_FAIL: concurrent_owner allowed read lost its authorization");
      end
      begin
        // Launch the denied write after the allowed read's SAT request is
        // accepted, while that permission decision is still in flight.
        do @(posedge h.clk); while (!(h.sat_path.dut.sat_req_valid &&
                                     h.sat_path.dut.sat_req_ready &&
                                     !h.sat_path.dut.sat_arb_wr));
        fork
          send_aw(BASE + 52'd128, 1, 8'h66);
          send_data(BASE + 52'd128, 1);
          begin
            do @(posedge h.clk); while (!(h.ip.bvalid && h.ip.bready));
            if (h.ip.b.resp !== 2'b10 || h.ip.b.id !== 8'h66)
              $fatal(1, "AUDIT_FAIL: concurrent_owner unauthorized write completed");
          end
        join
      end
    join
  endtask

  task automatic collect_read(input int length, input logic [7:0] id, input bit denied,
                              input logic [51:0] addr = BASE, input bit check_data = 1);
    for (int i = 0; i < length; i++) begin
      do @(posedge h.clk); while (!(h.ip.rvalid && h.ip.rready));
      if (h.ip.r.id !== id || h.ip.r.last !== (i == length - 1) ||
          h.ip.r.resp !== (denied ? 2'b10 : 2'b00))
        $fatal(1, "AUDIT_FAIL: read response id=%h beat=%0d", id, i);
      if ((denied && h.ip.r.data !== '0) ||
          (!denied && check_data && h.ip.r.data !== h.pattern(addr + 52'(64*i))))
        $fatal(1, "AUDIT_FAIL: read data mismatch id=%h beat=%0d", id, i);
    end
  endtask

  task automatic collect_write(input logic [7:0] id, input bit denied);
    do @(posedge h.clk); while (!(h.ip.bvalid && h.ip.bready));
    if (h.ip.b.id !== id || h.ip.b.resp !== (denied ? 2'b10 : 2'b00))
      $fatal(1, "AUDIT_FAIL: write response mismatch id=%h", id);
  endtask

  task automatic probe_shape(input logic [51:0] addr, input int length,
                             input logic [2:0] size, input logic [1:0] burst, input bit denied);
    longint unsigned before_ar, before_aw, before_w;
    before_ar = h.backend_ar;
    before_aw = h.backend_aw;
    before_w = h.backend_w_bytes;
    fork
      send_ar(addr, length, 8'h71, size, burst);
      collect_read(length, 8'h71, denied, addr);
    join
    @(negedge h.clk);
    if (h.backend_ar - before_ar != (denied ? 0 : 1))
      $fatal(1, "AUDIT_FAIL: incorrect burst authorization addr=%h len=%0d", addr, length);
    if (denied) begin
      fork
        send_aw(addr, length, 8'h72, size, burst);
        send_data(addr, length);
        collect_write(8'h72, 1);
      join
      if (h.backend_aw != before_aw || h.backend_w_bytes != before_w)
        $fatal(1, "AUDIT_FAIL: rejected shape forwarded AW/W");
    end
  endtask

  task automatic footprint_matrix;
    probe_shape(BASE, 1, 6, 1, 0);       // Exact exclusive limit.
    probe_shape(BASE, 2, 6, 1, 1);
    probe_shape(BASE, 1024, 6, 1, 1);    // Full 10-bit LEN error/drain count.
    probe_shape(BASE, 1, 6, 0, 0);       // Single-beat FIXED is equivalent.
    probe_shape(BASE + 63, 1, 0, 1, 1);  // Narrow transfers unsupported.
    probe_shape(BASE + 63, 2, 0, 1, 1);  // One-byte overrun.
    probe_shape(BASE + 63, 1, 6, 1, 1);  // Unaligned transfers unsupported.
    probe_shape(BASE + 63, 2, 6, 1, 1);
    probe_shape(BASE, 16, 6, 0, 1);      // Multibeat FIXED unsupported.
    probe_shape(BASE, 17, 6, 0, 1);
    probe_shape(BASE, 1, 7, 1, 1);       // Beat wider than data bus.
    probe_shape(BASE, 1, 6, 3, 1);       // Reserved burst type.
    probe_shape(BASE, 3, 4, 2, 1);       // Illegal WRAP length.
    probe_shape(BASE + 1, 4, 4, 2, 1);   // Unaligned WRAP.
    probe_shape(BASE + 32, 4, 4, 2, 1);  // WRAP unsupported by SRAM/mc_top.
    h.cfg_write64(16'h1008, {12'b0, BASE + 32});
    h.cfg_write64(16'h1010, 64'd32);
    probe_shape(BASE + 32, 4, 4, 2, 1);  // Start allowed, wrapped bytes denied.
    h.cfg_write64(16'h1008, {12'b0, BASE});
    h.cfg_write64(16'h1010, 64'd8192);
    probe_shape(BASE + 4032, 2, 6, 1, 1); // Illegal 4 KiB crossing.
    h.cfg_write64(16'h1008, 64'h000f_ffff_ffff_ffc0);
    h.cfg_write64(16'h1010, 64'd128);
    probe_shape(52'hf_ffff_ffff_ffc0, 2, 6, 1, 1); // AXI address carry-out.
  endtask

  task automatic concurrent_matrix;
    // All permission combinations, both arrival orders and a simultaneous pair.
    for (int grants = 0; grants < 4; grants++) begin
      h.cfg_write64(16'h1000, {16'h0042, 16'b0, 1'b0, 2'(grants), 1'b1, 28'b0});
      for (int skew = -4; skew <= 4; skew++) begin
        fork
          begin
            if (skew > 0) repeat (skew) @(negedge h.clk);
            fork
              send_aw(BASE, 1, 8'h81);
              send_data(BASE, 1);
              collect_write(8'h81, (grants & 2) == 0);
            join
          end
          begin
            if (skew < 0) repeat (-skew) @(negedge h.clk);
            fork
              send_ar(BASE, 1, 8'h82);
              collect_read(1, 8'h82, (grants & 1) == 0);
            join
          end
        join
      end
    end
  endtask

  task automatic host_snapshot;
    // Change trusted configuration after accepting both addresses, before lookup.
    for (int denied = 0; denied < 2; denied++) begin
      @(negedge h.clk);
      h.host_id = (denied != 0) ? 16'h43 : 16'h42;
      fork
        begin
          fork
            send_aw(BASE, 1, 8'h91);
            send_ar(BASE, 1, 8'h92);
          join
          h.host_id = (denied != 0) ? 16'h42 : 16'h43;
        end
        send_data(BASE, 1);
        collect_write(8'h91, 1'(denied));
        collect_read(1, 8'h92, 1'(denied));
      join
    end
  endtask

  task automatic response_ownership;
    // A second request must not replace IDs or inject a fault over an older
    // response while the receiver is stalled.
    for (int first_denied = 0; first_denied < 2; first_denied++) begin
      @(posedge h.clk);
      h.hold_responses = 1;
      fork
        send_aw((first_denied != 0) ? BASE + 128 : BASE, 1, 8'ha1);
        send_data((first_denied != 0) ? BASE + 128 : BASE, 1);
        send_ar((first_denied != 0) ? BASE + 128 : BASE, 1, 8'ha2);
      join
      wait (h.ip.bvalid && h.ip.rvalid);
      fork
        begin
          fork
            send_aw((first_denied != 0) ? BASE : BASE + 128, 1, 8'hb1);
            send_data((first_denied != 0) ? BASE : BASE + 128, 1);
            send_ar((first_denied != 0) ? BASE : BASE + 128, 1, 8'hb2);
          join
        end
        begin
          repeat (10) begin
            @(posedge h.clk);
            if (h.ip.awready || h.ip.arready || h.ip.wready)
              $fatal(1, "AUDIT_FAIL: outstanding response ownership lost");
          end
          h.hold_responses = 0;
          fork
            begin
              collect_write(8'ha1, 1'(first_denied));
              collect_write(8'hb1, first_denied == 0);
            end
            begin
              collect_read(1, 8'ha2, 1'(first_denied));
              collect_read(1, 8'hb2, first_denied == 0);
            end
          join
        end
      join
    end
  endtask

  task automatic denied_recovery;
    real latency, admission;
    for (int length = 1; length <= 64; length *= 2) begin
      fork
        begin
          // W is presented well before AW, and must stay stalled until the
          // transaction is known and its authorization has been checked.
          repeat (8) @(negedge h.clk);
          send_aw(BASE + 128, length, 8'hc1);
        end
        send_data(BASE + 128, length);
        collect_write(8'hc1, 1);
      join
      h.write_transaction(0, latency, admission);
      h.read_transaction(0, 0, latency, admission);
    end
  endtask

  task automatic backend_backpressure;
    @(negedge h.clk);
    h.block_backend = 1;
    fork
      send_aw(BASE, 1, 8'hd1);
      send_data(BASE, 1);
      collect_write(8'hd1, 0);
      send_ar(BASE, 1, 8'hd2);
      collect_read(1, 8'hd2, 0);
      begin
        repeat (24) @(negedge h.clk);
        h.block_backend = 0;
      end
    join
  endtask

  task automatic late_write_data;
    fork
      send_aw(BASE, 1, 8'he1);
      begin
        repeat (16) @(negedge h.clk);
        send_data(BASE, 1);
      end
      collect_write(8'he1, 0);
    join
    fork
      send_ar(BASE, 1, 8'he2);
      collect_read(1, 8'he2, 0);
    join
    if (h.MC_FRONTEND) begin
      // The SAT region permits both lines, but this frontend cannot handle bursts.
      h.cfg_write64(16'h1010, 64'd128);
      probe_shape(BASE, 2, 6, 1, 1);
    end
  endtask

  task automatic latency_trace;
    real latency, admission;
    // Prime the arbiter to read, matching the steady-state read benchmark.
    h.read_transaction(0, 0, latency, admission);
    trace_enabled = 1;
    repeat (4) begin
      h.read_transaction(0, 0, latency, admission);
      if (latency != 28.0)
        $fatal(1, "AUDIT_FAIL: latency_trace differs from the reported 28 ns");
    end
    trace_enabled = 0;
    if (accepted_reads != 4 || completed_reads != 4)
      $fatal(1, "AUDIT_FAIL: latency_trace missing transactions");
  endtask

  task automatic admission_fairness;
    if (!h.MC_FRONTEND) $fatal(1, "AUDIT_SETUP: fairness case requires board mode");
    fairness_enabled = 1;
    fork
      begin
        for (int i = 0; i < 64; i++) send_aw(BASE, 1, 8'(128+i));
      end
      begin
        repeat (64) send_data(BASE, 1);
      end
      begin
        for (int i = 0; i < 64; i++) collect_write(8'(128+i), 0);
      end
      begin
        for (int i = 0; i < 64; i++) send_ar(BASE, 1, 8'(i));
      end
      begin
        for (int i = 0; i < 64; i++) collect_read(1, 8'(i), 0);
      end
    join
    @(negedge h.clk);
    fairness_enabled = 0;
  endtask

  task automatic retire_admission;
    int old_length;
    logic [51:0] old_addr;
    if (!h.MC_FRONTEND) $fatal(1, "AUDIT_SETUP: retire admission requires board mode");
    // All R/R, R/W, W/R, W/W handoffs, allowed/denied old/new requests.
    // Denied old requests have four beats: never release on an early beat.
    for (int old_write = 0; old_write < 2; old_write++)
      for (int new_write = 0; new_write < 2; new_write++)
        for (int old_denied = 0; old_denied < 2; old_denied++)
          for (int new_denied = 0; new_denied < 2; new_denied++) begin
            @(posedge h.clk);
            h.hold_responses = 1;
            h.host_id = h.OWNER;
            old_length = old_denied ? 4 : 1;
            old_addr = old_denied ? BASE + 128 : BASE;
            if (old_write) begin
              fork
                send_aw(old_addr, old_length, 8'ha1);
                send_data(old_addr, old_length);
              join
              wait (h.ip.bvalid);
            end else begin
              send_ar(old_addr, old_length, 8'ha2);
              wait (h.ip.rvalid);
            end
            @(negedge h.clk);
            h.host_id = new_denied ? 16'h0043 : h.OWNER;
            if (new_write) begin
              h.ip.aw = '0;
              h.ip.aw.addr = BASE;
              h.ip.aw.id = 8'hb1;
              h.ip.aw.size = 6;
              h.ip.aw.burst = 1;
              h.ip.awvalid = 1;
            end else begin
              h.ip.ar = '0;
              h.ip.ar.addr = BASE;
              h.ip.ar.id = 8'hb2;
              h.ip.ar.size = 6;
              h.ip.ar.burst = 1;
              h.ip.arvalid = 1;
            end
            repeat (5) begin
              @(posedge h.clk);
              if (h.ip.awready || h.ip.arready || h.ip.wready)
                $fatal(1, "AUDIT_FAIL: stalled response released board slot");
            end
            h.hold_responses = 0;
            // Check readiness on every edge, including nonfinal denied beats
            // and periodic receiver stalls, before examining the old response.
            do begin
              @(posedge h.clk);
              if ((new_write ? h.ip.awready : h.ip.arready) !==
                  (old_write ? (h.ip.bvalid && h.ip.bready) :
                   (h.ip.rvalid && h.ip.rready && h.ip.r.last)))
                $fatal(1, "AUDIT_FAIL: retirement/admission edge mismatch");
              if (old_write) begin
                if (h.ip.bvalid && (h.ip.b.id !== 8'ha1 ||
                    h.ip.b.resp !== (old_denied ? 2'b10 : 2'b00)))
                  $fatal(1, "AUDIT_FAIL: old write response overwritten");
              end else if (h.ip.rvalid && h.ip.rready) begin
                if (h.ip.r.id !== 8'ha2 || h.ip.r.last !== (old_length == 1) ||
                    h.ip.r.resp !== (old_denied ? 2'b10 : 2'b00) ||
                    h.ip.r.data !== (old_denied ? 512'b0 : h.pattern(BASE)))
                  $fatal(1, "AUDIT_FAIL: old read response overwritten");
                old_length--;
              end
            end while (!(new_write ? h.ip.awready : h.ip.arready));
            @(negedge h.clk);
            h.ip.awvalid = 0;
            h.ip.arvalid = 0;
            // The replacement must use the host sampled at its handshake.
            h.host_id = new_denied ? h.OWNER : 16'h0043;
            if (new_write) begin
              fork
                send_data(BASE, 1);
                collect_write(8'hb1, 1'(new_denied));
              join
            end else collect_read(1, 8'hb2, 1'(new_denied));
          end
    @(negedge h.clk);
    h.host_id = h.OWNER;
  endtask

  function automatic logic [31:0] random_word;
    // Explicit PRNG gives identical stimuli in VCS and Verilator.
    random_state ^= random_state << 13;
    random_state ^= random_state >> 17;
    random_state ^= random_state << 5;
    return random_state;
  endfunction

  task automatic random_policy;
    logic [31:0] control, timing, choices;
    logic [51:0] address, region_base;
    logic [15:0] owner;
    logic [2:0] permissions, size;
    logic [1:0] burst;
    logic [63:0] metadata;
    int length, region_size, step_bytes;
    bit entry_valid, region_ok, denied_read, denied_write;
    longint unsigned before_ar, before_aw, before_w;
    real latency, admission;
    void'($value$plusargs("AUDIT_SEED=%h", random_state));
    if (random_state == 0) $fatal(1, "AUDIT_SETUP: nonzero seed required");
    step_bytes = h.MC_FRONTEND ? 128 : 64;
    h.cfg_write64(16'h1010, 64'd4096);
    for (int i = 0; i < 12; i++)
      h.write_transaction(i * (h.MC_FRONTEND ? 2 : 1), latency, admission);
    for (int i = 0; i < 64; i++) begin
      control = random_word(); timing = random_word(); choices = random_word();
      owner = control[0] ? 16'hffff : 16'h42;
      h.host_id = control[1] ? 16'h43 : 16'h42;
      entry_valid = control[2];
      permissions = {1'b0, control[4:3]};
      length = 1 + int'(control[6:5]);
      size = control[7] ? 3'd6 : 3'd5;
      burst = control[8] ? 2'b01 : 2'b00;
      address = BASE + 52'(int'(choices[2:0]) * step_bytes);
      region_base = BASE + 52'(int'(choices[4:3]) * step_bytes);
      region_size = int'(choices[7:5]) * 64;
      // Keep both granted and denied traffic in every seed's population.
      if (i % 8 == 0) begin
        owner = h.host_id; entry_valid = 1; permissions = 3'b011;
        length = 1; size = 6; burst = 1;
        region_base = BASE; region_size = 12 * step_bytes;
      end else if (i % 8 == 1) begin
        entry_valid = 0;
      end
      metadata = {owner, 16'b0, permissions, entry_valid, 28'b0};
      // Quiesce, disable, update payload, then publish valid metadata last.
      h.cfg_write64(16'h1000, 64'd0);
      h.cfg_write64(16'h1008, {12'b0, region_base});
      h.cfg_write64(16'h1010, 64'(region_size));
      h.cfg_write64(16'h1000, metadata);
      region_ok = entry_valid && (owner == 16'hffff || owner == h.host_id) &&
                  address >= region_base && address + 52'(length * 64) <= region_base + 52'(region_size) &&
                  size == 6 && (burst == 1 || length == 1) && (!h.MC_FRONTEND || length == 1);
      denied_read = !(region_ok && permissions[0]);
      denied_write = !(region_ok && permissions[1]);
      before_ar = h.backend_ar; before_aw = h.backend_aw; before_w = h.backend_w_bytes;
      fork
        begin
          repeat (int'(timing[2:0])) @(negedge h.clk);
          send_aw(address, length, 8'(2*i), size, burst);
        end
        begin
          repeat (int'(timing[6:3])) @(negedge h.clk);
          send_data(address, length);
        end
        collect_write(8'(2*i), denied_write);
        begin
          repeat (int'(timing[9:7])) @(negedge h.clk);
          send_ar(address, length, 8'(2*i+1), size, burst);
        end
        collect_read(length, 8'(2*i+1), denied_read, address);
      join
      @(negedge h.clk);
      if (h.backend_ar - before_ar != (denied_read ? 0 : 1) ||
          h.backend_aw - before_aw != (denied_write ? 0 : 1) ||
          h.backend_w_bytes - before_w != 64'(denied_write ? 0 : length * 64))
        $fatal(1, "AUDIT_FAIL: random policy forwarded unauthorized or duplicate payload");
    end
    $display("AUDIT_RANDOM: 64 policy configurations and 128 read/write requests checked");
  endtask

  task automatic quiesced_revocation;
    // No in-flight revocation semantics are implied: drain before disabling.
    fork
      send_ar(BASE, 1, 8'hf0);
      collect_read(1, 8'hf0, 0);
    join
    h.cfg_write64(16'h1000, 64'd0);
    probe_shape(BASE, 1, 6, 1, 1);
    h.cfg_write64(16'h1008, {12'b0, BASE + 128});
    h.cfg_write64(16'h1010, 64'd64);
    probe_shape(BASE + 128, 1, 6, 1, 1);
    h.cfg_write64(16'h1000, {16'h42, 16'b0, 3'b011, 1'b1, 28'b0});
    probe_shape(BASE, 1, 6, 1, 1);
    // Initialize the new line before reading it; the old address stays denied.
    fork
      send_aw(BASE + 128, 1, 8'hf1);
      send_data(BASE + 128, 1);
      collect_write(8'hf1, 0);
    join
    probe_shape(BASE + 128, 1, 6, 1, 0);
  endtask

  initial begin
    real latency, admission;
    if (!$value$plusargs("AUDIT_CASE=%s", test_case) || !$test$plusargs("EXTERNAL_DRIVER"))
      $fatal(1, "AUDIT_SETUP: specify AUDIT_CASE and EXTERNAL_DRIVER");
    wait (h.bench_ready);
    if (h.MODE != 1) $fatal(1, "AUDIT_SETUP: compile with BENCH_MODE=1");
    h.beats = 1;
    // The board frontend removes address bit 6 (two-channel interleave).
    // Seed distinct channel-local lines, not two aliases on the same channel.
    h.write_transaction(0, latency, admission);
    h.write_transaction(h.MC_FRONTEND ? 2 : 1, latency, admission);
    h.cfg_write64(16'h1010, 64'd64);
    case (test_case)
      "read_boundary": read_boundary();
      "write_boundary": write_boundary();
      "denied_read_burst": denied_read_burst();
      "denied_write": denied_write();
      "concurrent_owner": concurrent_owner();
      "latency_trace": latency_trace();
      "footprint_matrix": footprint_matrix();
      "concurrent_matrix": concurrent_matrix();
      "host_snapshot": host_snapshot();
      "response_ownership": response_ownership();
      "denied_recovery": denied_recovery();
      "backend_backpressure": backend_backpressure();
      "late_write_data": late_write_data();
      "admission_fairness": admission_fairness();
      "retire_admission": retire_admission();
      "random_policy": random_policy();
      "quiesced_revocation": quiesced_revocation();
      default: $fatal(1, "AUDIT_SETUP: unknown case %s", test_case);
    endcase
    repeat (5) @(negedge h.clk);
    if (aw_count != b_count || ar_count != r_count ||
        h.check_requests != aw_count + ar_count)
      $fatal(1, "AUDIT_FAIL: missing/duplicate response or SAT lookup");
    $display("AUDIT_PASS: %s", test_case);
    $finish;
  end
endmodule
