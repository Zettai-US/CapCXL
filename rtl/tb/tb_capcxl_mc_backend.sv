`timescale 1ns/1ps
// Full mc_top control/data path, with functional FIFO and Avalon RAM models.
// This test does not model FPGA metastability, DDR PHY, or ECC correction.
module tb_capcxl_mc_backend;
  import ddr_mc_top_common_pkg::*;
  import hdm_axi_if_pkg::*;
  localparam MC_SR_STAT_WIDTH = 5;
`ifdef CAPCXL_BACKEND_CSR
  localparam logic [15:0] SAT_TEST_ENTRY = 16'h2fe0; // Entry 255, last page
`else
  localparam logic [15:0] SAT_TEST_ENTRY = 16'h1000;
`endif
  `include "mc_backend_ports.svh"
  logic [15:0] sat_cfg_address = 0;
  logic [63:0] sat_cfg_writedata = 0;
  logic sat_cfg_write = 0, sat_violation;
`ifdef CAPCXL_BACKEND_NATIVE
  localparam logic [51:0] TEST_HPA = 52'h004100000000;
`else
  localparam logic [51:0] TEST_HPA = 0;
`endif
  logic [21:0] native_cfg_address = 0;
  logic [63:0] native_cfg_writedata = 0;
  logic [7:0] native_cfg_be = 8'hff;
  logic native_cfg_write = 0;
  logic memory_pause, memory_hdm_enable;
  logic [1:0] memory_idle;
  logic [63:0] memory_base, memory_size;
  logic [255:0] memory_cap;
  logic [1:0] force_backend_stall = 0;
  `include "mc_backend_dut.svh"
  always #2 ipclk = ~ipclk;
  always #3 emifclk = ~emifclk;
`ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
  // Sparse storage retains every physical address bit. Never fold addresses
  // into a small array: doing so would hide a real high-address alias bug.
  logic [511:0] memory [2][int unsigned], expected [2][int unsigned];
`else
  logic [511:0] memory [2][64], expected [2][64];
`endif
  logic [511:0] pending_data [2];
  integer countdown [2];
  integer mem_cycles = 0, backend_reads = 0, backend_writes = 0;
  integer transactions = 0, partial_writes = 0, backend_stalls = 0;
  integer merged_write_stalls = 0;
  integer denied_transactions = 0;
  always @(posedge emifclk[0]) if (emifresetn[0]) begin
    if (dut.GENFOR_CHAN_COUNT[0].inst_rmw_block.rmw_write && !dut.from_mcecc_mem_ready_emifclk[0]) merged_write_stalls++;
    if (dut.GENFOR_CHAN_COUNT[1].inst_rmw_block.rmw_write && !dut.from_mcecc_mem_ready_emifclk[1]) merged_write_stalls++;
  end
  logic [31:0] rng = 32'hf1349b27;
  function automatic logic [31:0] random_word();
    rng = rng ^ (rng << 13);
    rng = rng ^ (rng >> 17);
    rng = rng ^ (rng << 5);
    return rng;
  endfunction

  always @(negedge emifclk[0]) begin
    // Derive the schedule from time so X->0 startup events cannot shift it
    // between two-state and four-state simulators.
    mem_cycles = int'($time / 6);
    for (int c = 0; c < 2; c++)
      emif2hdm_avmm_ready_emifclk[c] = emifresetn[c] && !force_backend_stall[c] && ((mem_cycles + c*3) % 13 >= 5);
  end
  always @(posedge emifclk[0]) begin
    for (int c = 0; c < 2; c++) begin
      emif2hdm_avmm_readdatavalid_emifclk[c] <= 0;
      if (!emifresetn[c]) countdown[c] = 0;
      else begin
        if (countdown[c] > 0) begin
          countdown[c] = countdown[c] - 1;
          if (countdown[c] == 0) begin
            emif2hdm_avmm_readdata_emifclk[c] <= pending_data[c];
            emif2hdm_avmm_readdatavalid_emifclk[c] <= 1;
          end
        end
        if ((hdm2emif_avmm_read_emifclk[c] || hdm2emif_avmm_write_emifclk[c]) &&
            !emif2hdm_avmm_ready_emifclk[c]) backend_stalls++;
        if (emif2hdm_avmm_ready_emifclk[c]) begin
          if (hdm2emif_avmm_read_emifclk[c] || hdm2emif_avmm_write_emifclk[c]) begin
            `ifndef CAPCXL_BACKEND_SPARSE_CAPACITY
            assert (hdm2emif_avmm_address_emifclk[c] < 64 ||
                    (hdm2emif_avmm_address_emifclk[c] >= (2**MCTOP_EMIF_AMM_ADDR_WIDTH)-129 &&
                     hdm2emif_avmm_writedata_emifclk[c] == 0))
              else $fatal(1, "Unexpected DDR address");
            `endif
            assert (!(hdm2emif_avmm_read_emifclk[c] && hdm2emif_avmm_write_emifclk[c]))
              else $fatal(1, "Simultaneous DDR read and write");
          end
          if (hdm2emif_avmm_write_emifclk[c]) begin
            for (int b = 0; b < 64; b++)
              if (hdm2emif_avmm_byteenable_emifclk[c][b])
                `ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
                memory[c][int'(hdm2emif_avmm_address_emifclk[c])][b*8+:8] = hdm2emif_avmm_writedata_emifclk[c][b*8+:8];
                `else
                // Dense tests retain only low addresses. Initialization at
                // the top of DDR must not alias this storage after reset.
                if (hdm2emif_avmm_address_emifclk[c] < 64)
                  memory[c][hdm2emif_avmm_address_emifclk[c][5:0]][b*8+:8] = hdm2emif_avmm_writedata_emifclk[c][b*8+:8];
                `endif
            backend_writes++;
          end
          if (hdm2emif_avmm_read_emifclk[c]) begin
            assert (countdown[c] == 0) else $fatal(1, "Unexpected concurrent backend read");
            `ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
            pending_data[c] = memory[c][int'(hdm2emif_avmm_address_emifclk[c])];
            `else
            pending_data[c] = memory[c][hdm2emif_avmm_address_emifclk[c][5:0]];
            `endif
            countdown[c] = 2 + mem_cycles % 9;
            backend_reads++;
          end
        end
      end
    end
  end

  task automatic configure_memory(input logic [21:0] address, input logic [63:0] data);
    @(negedge ipclk);
    native_cfg_address=address; native_cfg_writedata=data; native_cfg_write=1;
    @(negedge ipclk); native_cfg_write=0;
    repeat(3) @(negedge ipclk);
  endtask

  task automatic pause_memory;
    configure_memory(22'h1c3000,1);
    for(int n=0;n<1000;n++) begin
      @(negedge ipclk);
      if (&memory_idle) return;
    end
    $fatal(1,"Memory policy drain timeout");
  endtask

  task automatic program_cap(input logic [255:0] descriptor);
    pause_memory();
    for(int w=0;w<4;w++) configure_memory(22'h1c3020+8*w,descriptor[64*w +: 64]);
    configure_memory(22'h1c3000,0);
  endtask

  task automatic configure_sat(input logic [15:0] address, input logic [63:0] data);
    bit was_paused;
    `ifdef CAPCXL_BACKEND_NATIVE
      was_paused=memory_pause; pause_memory();
    `endif
    @(negedge ipclk);
    sat_cfg_address = address; sat_cfg_writedata = data; sat_cfg_write = 1;
    @(negedge ipclk); sat_cfg_write = 0;
    repeat (3) @(negedge ipclk);
    `ifdef CAPCXL_BACKEND_NATIVE
      if(!was_paused) configure_memory(22'h1c3000,0);
    `endif
  endtask

  task automatic reset_controller;
    logic [255:0] descriptor;
    @(negedge ipclk);
    ipresetn = 0; emifresetn = 0;
    ip2hdm_aximm_awvalid = 0; ip2hdm_aximm_wvalid = 0; ip2hdm_aximm_arvalid = 0;
    ip2hdm_aximm_bready = 0; ip2hdm_aximm_rready = 0;
    repeat (12) @(negedge ipclk);
    ipresetn = 1; emifresetn = '1;
    for (int n = 0; n < 10000; n++) begin
      @(negedge ipclk);
      if (mc_sr_status_ipclk[0][4] && mc_sr_status_ipclk[1][4]) begin
        `ifdef CAPCXL_BACKEND_SAT
          configure_sat(SAT_TEST_ENTRY + 16'd8, 64'(TEST_HPA));
          configure_sat(SAT_TEST_ENTRY + 16'd16, 64'd8192);
          configure_sat(SAT_TEST_ENTRY, (64'd1 << 48) | (64'd3 << 29) | (64'd1 << 28));
        `endif
        `ifdef CAPCXL_BACKEND_NATIVE
          configure_memory(22'h151f10,64'(TEST_HPA));
          configure_memory(22'h151f18,64'h1000_0000);
          configure_memory(22'h151f20,64'h1200);
          configure_memory(22'h151f00,64'h0000_0002_0000_0000);
          configure_memory(22'h000f08,64'h0000_0006_0000_0000);
          descriptor=0;
          descriptor[63:0]=64'(TEST_HPA);
          descriptor[128:64]=65'(TEST_HPA)+8192;
          descriptor[160:129]=1; descriptor[192:161]=1;
          descriptor[195:193]=3; descriptor[196]=1;
          program_cap(descriptor);
          assert(memory_hdm_enable && memory_base==TEST_HPA && memory_size==64'h10000000)
            else $fatal(1,"Native HDM configuration did not activate");
        `endif
        return;
      end
    end
    $fatal(1, "MC_BACKEND_TIMEOUT: RAM initialization; backend mode=%0d", emif_avmm_1_axi_0);
  endtask

`ifdef CAPCXL_BACKEND_NATIVE
  // A buffered response still owns its policy slot after mc_top has accepted
  // the transfer. Reset must discard that response, and pause must not claim
  // the slice has drained while its receiver holds READY low.
  task automatic held_response_reset_matrix;
    bit aw_done, w_done, ar_done, found;
    logic [255:0] original_cap;
    logic [511:0] line_data;
    for (int chan=0; chan<2; chan++)
      for (int wr=0; wr<2; wr++)
        for (int denied=0; denied<2; denied++) begin
          line_data = {16{32'h9ace0123 ^ (chan << 8) ^ (wr << 4) ^ denied}};
          write_line(chan,1,line_data,'1,8'h90);
          if (denied) configure_sat(SAT_TEST_ENTRY,0);
          original_cap=memory_cap;
          aw_done=0; w_done=0; ar_done=0; found=0;
          @(negedge ipclk);
          ip2hdm_aximm_bready='0; ip2hdm_aximm_rready='0;
          if (wr) begin
            ip2hdm_aximm_awaddr[chan]=TEST_HPA+(52'd1 << MCTOP_CXLIP_CHAN_ADDR_LSB)+(52'(chan) << 6);
            ip2hdm_aximm_awid[chan]=8'h91;
            ip2hdm_aximm_awsize[chan]=6; ip2hdm_aximm_awburst[chan]=1;
            ip2hdm_aximm_awvalid[chan]=1;
            ip2hdm_aximm_wdata[chan]=line_data; ip2hdm_aximm_wstrb[chan]='1;
            ip2hdm_aximm_wlast[chan]=1; ip2hdm_aximm_wvalid[chan]=1;
          end else begin
            ip2hdm_aximm_araddr[chan]=TEST_HPA+(52'd1 << MCTOP_CXLIP_CHAN_ADDR_LSB)+(52'(chan) << 6);
            ip2hdm_aximm_arid[chan]=8'h92;
            ip2hdm_aximm_arsize[chan]=6; ip2hdm_aximm_arburst[chan]=1;
            ip2hdm_aximm_arvalid[chan]=1;
          end
          for (int n=0; n<1000; n++) begin
            @(posedge ipclk);
            if (ip2hdm_aximm_awvalid[chan] && hdm2ip_aximm_awready[chan]) aw_done=1;
            if (ip2hdm_aximm_wvalid[chan] && hdm2ip_aximm_wready[chan]) w_done=1;
            if (ip2hdm_aximm_arvalid[chan] && hdm2ip_aximm_arready[chan]) ar_done=1;
            found=wr ? hdm2ip_aximm_bvalid[chan] : hdm2ip_aximm_rvalid[chan];
            @(negedge ipclk);
            if (aw_done) ip2hdm_aximm_awvalid[chan]=0;
            if (w_done) ip2hdm_aximm_wvalid[chan]=0;
            if (ar_done) ip2hdm_aximm_arvalid[chan]=0;
            if (found) break;
          end
          assert(found) else $fatal(1,"Held response did not arrive");
          if (wr) assert(aw_done && w_done && hdm2ip_aximm_bid[chan]==8'h91 &&
                         hdm2ip_aximm_bresp[chan]==(denied ? 2 : 0))
            else $fatal(1,"Wrong buffered B");
          else assert(ar_done && hdm2ip_aximm_rid[chan]==8'h92 && hdm2ip_aximm_rlast[chan] &&
                      hdm2ip_aximm_rresp[chan]==(denied ? 2 : 0) &&
                      hdm2ip_aximm_rdata[chan]==(denied ? 512'b0 : line_data))
            else $fatal(1,"Wrong buffered R");
          configure_memory(22'h1c3000,1);
          configure_memory(22'h1c3020,64'hbad);
          repeat(12) begin
            @(negedge ipclk);
            assert(!memory_idle[chan] && memory_cap===original_cap &&
                   !hdm2ip_aximm_awready[chan] && !hdm2ip_aximm_arready[chan])
              else $fatal(1,"Buffered response released its policy slot");
          end
          reset_controller();
          ip2hdm_aximm_bready='1; ip2hdm_aximm_rready='1;
          repeat(20) begin
            @(negedge ipclk);
            assert(hdm2ip_aximm_bvalid=='0 && hdm2ip_aximm_rvalid=='0 && &memory_idle)
              else $fatal(1,"Reset replayed a cancelled response");
          end
          ip2hdm_aximm_bready='0; ip2hdm_aximm_rready='0;
          read_line(chan,1,8'h93);
        end
    $display("MC_BACKEND_RESPONSE_RESET_PASS: 8 held responses cancelled, read/write allowed/denied on both slices, pause preserves ownership, post-reset roundtrips");
  endtask
`endif

  // After revocation, neither a denied read nor a denied write may reach
  // mc_top. The write still drains its W beat and returns the original ID.
  task automatic denied_line(input bit wr, input int chan=1, input int address=1);
    bit aw_done, w_done, ar_done;
    int before_reads, before_writes;
    before_reads=backend_reads; before_writes=backend_writes;
    aw_done=0; w_done=0; ar_done=0;
    @(negedge ipclk);
    ip2hdm_aximm_bready[chan]=1; ip2hdm_aximm_rready[chan]=1;
    if(wr) begin
      ip2hdm_aximm_awaddr[chan]=TEST_HPA + (52'(address) << MCTOP_CXLIP_CHAN_ADDR_LSB) + (52'(chan) << 6); ip2hdm_aximm_awid[chan]=8'hd1;
      ip2hdm_aximm_awsize[chan]=6; ip2hdm_aximm_awburst[chan]=1;
      ip2hdm_aximm_wdata[chan]='1; ip2hdm_aximm_wstrb[chan]='1; ip2hdm_aximm_wlast[chan]=1;
      ip2hdm_aximm_awvalid[chan]=1; ip2hdm_aximm_wvalid[chan]=1;
    end else begin
      ip2hdm_aximm_araddr[chan]=TEST_HPA + (52'(address) << MCTOP_CXLIP_CHAN_ADDR_LSB) + (52'(chan) << 6); ip2hdm_aximm_arid[chan]=8'hd2;
      ip2hdm_aximm_arsize[chan]=6; ip2hdm_aximm_arburst[chan]=1;
      ip2hdm_aximm_arvalid[chan]=1;
    end
    for(int n=0;n<1000;n++) begin
      @(posedge ipclk);
      if(ip2hdm_aximm_awvalid[chan] && hdm2ip_aximm_awready[chan]) aw_done=1;
      if(ip2hdm_aximm_wvalid[chan] && hdm2ip_aximm_wready[chan]) w_done=1;
      if(ip2hdm_aximm_arvalid[chan] && hdm2ip_aximm_arready[chan]) ar_done=1;
      if((wr && hdm2ip_aximm_bvalid[chan]) || (!wr && hdm2ip_aximm_rvalid[chan])) begin
        if(wr) assert(aw_done && w_done && hdm2ip_aximm_bid[chan]==8'hd1 && hdm2ip_aximm_bresp[chan]==2)
          else $fatal(1,"Revoked write did not return SLVERR with original ID");
        else assert(ar_done && hdm2ip_aximm_rid[chan]==8'hd2 && hdm2ip_aximm_rresp[chan]==2 && hdm2ip_aximm_rlast[chan] && hdm2ip_aximm_rdata[chan]=='0)
          else $fatal(1,"Revoked read did not return zero/SLVERR with original ID");
        @(negedge ipclk);
        ip2hdm_aximm_awvalid[chan]=0; ip2hdm_aximm_wvalid[chan]=0; ip2hdm_aximm_arvalid[chan]=0;
        ip2hdm_aximm_bready[chan]=0; ip2hdm_aximm_rready[chan]=0;
        repeat(24) @(negedge ipclk);
        assert(backend_reads==before_reads && backend_writes==before_writes)
          else $fatal(1,"Revoked request reached DDR backend");
        denied_transactions++;
        return;
      end
      @(negedge ipclk);
      if(aw_done) ip2hdm_aximm_awvalid[chan]=0;
      if(w_done) ip2hdm_aximm_wvalid[chan]=0;
      if(ar_done) ip2hdm_aximm_arvalid[chan]=0;
    end
    $fatal(1,"MC_BACKEND_TIMEOUT: revoked request wr=%0d",wr);
  endtask

`ifdef CAPCXL_BACKEND_EXTENDED_POLICY
  // Independent permission and boundary checks on each protected stripe.
  // Allowed neighbours distinguish a correctly programmed restrictive grant
  // from an accidentally disabled datapath that rejects everything.
  task automatic extended_policy_matrix;
    logic [255:0] saved_cap, changed_cap;
    logic [63:0] line_hpa;
    int before_denied;
    saved_cap=memory_cap;
    before_denied=denied_transactions;
    for(int chan=0;chan<2;chan++) begin
      line_hpa=64'(TEST_HPA)+128+64*chan;
      configure_sat(SAT_TEST_ENTRY,0);
      denied_line(0,chan); denied_line(1,chan);
      configure_sat(SAT_TEST_ENTRY,(64'd2<<48)|(64'd3<<29)|(64'd1<<28));
      denied_line(0,chan); denied_line(1,chan); // wrong host, otherwise valid
      configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd1<<29)|(64'd1<<28));
      read_line(chan,1,8'h71); denied_line(1,chan);
      configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd2<<29)|(64'd1<<28));
      write_line(chan,1,512'h709acdf012345678,'1,8'h72); denied_line(0,chan);
      configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
      read_line(chan,1,8'h73);

      configure_sat(SAT_TEST_ENTRY+8,line_hpa);
      configure_sat(SAT_TEST_ENTRY+16,63); // start is in range, final byte is not
      denied_line(0,chan); denied_line(1,chan);
      configure_sat(SAT_TEST_ENTRY+16,64);
      read_line(chan,1,8'h74); // exclusive top exactly covers the line
      configure_sat(SAT_TEST_ENTRY+8,line_hpa+1);
      denied_line(0,chan); denied_line(1,chan);
      configure_sat(SAT_TEST_ENTRY+8,64'(TEST_HPA));
      configure_sat(SAT_TEST_ENTRY+16,8192);

      changed_cap=saved_cap; changed_cap[195:193]=1;
      program_cap(changed_cap);
      read_line(chan,1,8'h75); denied_line(1,chan);
      changed_cap[195:193]=2; program_cap(changed_cap);
      write_line(chan,1,512'h867543210fedcba9,'1,8'h76); denied_line(0,chan);
      changed_cap=saved_cap;
      changed_cap[63:0]=line_hpa; changed_cap[128:64]=65'(line_hpa)+63;
      program_cap(changed_cap); denied_line(0,chan); denied_line(1,chan);
      changed_cap[128:64]=65'(line_hpa)+64;
      program_cap(changed_cap); read_line(chan,1,8'h77);
      changed_cap[63:0]=line_hpa+1;
      program_cap(changed_cap); denied_line(0,chan); denied_line(1,chan);
      program_cap(saved_cap); read_line(chan,1,8'h78);
    end
    // SAT and CEU deliberately cover the first line beyond the HDM decoder.
    // HDM alone must reject it before the backend's address assertion fires.
    changed_cap=saved_cap;
    changed_cap[128:64]=65'(TEST_HPA)+65'h10000080;
    program_cap(changed_cap);
    configure_sat(SAT_TEST_ENTRY+16,64'h10000080);
    for(int chan=0;chan<2;chan++) begin
      denied_line(0,chan,32'h200000); denied_line(1,chan,32'h200000);
    end
    program_cap(saved_cap);
    configure_sat(SAT_TEST_ENTRY+16,8192);
    read_line(0,1,8'h79); read_line(1,1,8'h7a);
    assert(denied_transactions-before_denied==36)
      else $fatal(1,"Extended policy matrix did not exercise every denial");
    $display("MC_BACKEND_MATRIX_PASS: denials=36 stripes=2 SAT_invalid_host_rights_bounds CEU_rights_bounds HDM_range allowed_neighbours");
  endtask
`endif

`ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
  task automatic sparse_capacity_sweep;
    logic [255:0] saved_cap, wide_cap;
    logic [511:0] data;
    int points[28];
    points[0]=0; points[1]=1;
    for(int bit_index=1;bit_index<=24;bit_index++) points[bit_index+1]=1<<bit_index;
    points[26]=(1<<25)-2; points[27]=(1<<25)-1;
    saved_cap=memory_cap;
    wide_cap=saved_cap; wide_cap[128:64]=65'(TEST_HPA)+65'h100000000;
    pause_memory();
    configure_memory(22'h151f20,0);
    configure_memory(22'h151f18,64'h100000000);
    configure_memory(22'h151f20,64'h1200);
    configure_sat(SAT_TEST_ENTRY+16,64'h100000000);
    program_cap(wide_cap);
    assert(memory_size==64'h100000000 && memory_hdm_enable)
      else $fatal(1,"Full-capacity decoder did not activate");
    // Write all distinct locations before reading any of them, so a truncated
    // high bit cannot pass a write-then-immediate-read test at an aliased slot.
    for(int chan=0;chan<2;chan++) for(int i=0;i<28;i++) begin
      expected[chan][points[i]]='0;
      for(int word=0;word<16;word++)
        data[word*32+:32]=32'(points[i]) ^ (32'(chan)<<30) ^ (32'(word)<<24) ^ 32'h6ab32fc1;
      write_line(chan,points[i],data,'1,8'h31);
    end
    for(int chan=0;chan<2;chan++) for(int i=0;i<28;i++) read_line(chan,points[i],8'h32);
    for(int chan=0;chan<2;chan++) for(int i=0;i<28;i++) begin
      data={16{32'h9137cdef ^ 32'(i+chan*28)}};
      write_line(chan,points[i],data,64'h8102040810204081,8'h33);
    end
    for(int chan=0;chan<2;chan++) for(int i=0;i<28;i++) read_line(chan,points[i],8'h34);
    pause_memory();
    configure_memory(22'h151f20,0);
    configure_memory(22'h151f18,64'h10000000);
    configure_memory(22'h151f20,64'h1200);
    configure_sat(SAT_TEST_ENTRY+16,8192);
    program_cap(saved_cap);
    $display("MC_BACKEND_CAPACITY_PASS: logical_bytes=4294967296 sparse_lines=56 stripes=2 HPA_bits_6_to_31 end_of_range partial_writes no_dense_4GiB_test");
  endtask
`endif

  task automatic write_line(input int c, input int address, input logic [511:0] data,
                            input logic [63:0] mask, input int id);
    bit aw_done, w_done;
    @(negedge ipclk);
    ip2hdm_aximm_awaddr[c] = TEST_HPA + ((address << MCTOP_CXLIP_CHAN_ADDR_LSB) | (c << 6));
    ip2hdm_aximm_awid[c] = id;
    ip2hdm_aximm_awsize[c] = 6; ip2hdm_aximm_awburst[c] = 1;
    ip2hdm_aximm_wdata[c] = data; ip2hdm_aximm_wstrb[c] = mask; ip2hdm_aximm_wlast[c] = 1;
    ip2hdm_aximm_awvalid[c] = 1; ip2hdm_aximm_wvalid[c] = 1;
    aw_done = 0; w_done = 0;
    ip2hdm_aximm_bready[c] = 1;
    for (int n = 0; n < 1000; n++) begin
      @(posedge ipclk);
      if (ip2hdm_aximm_awvalid[c] && hdm2ip_aximm_awready[c]) aw_done = 1;
      if (ip2hdm_aximm_wvalid[c] && hdm2ip_aximm_wready[c]) w_done = 1;
      if (hdm2ip_aximm_bvalid[c]) begin
        assert (hdm2ip_aximm_bid[c] == id && hdm2ip_aximm_bresp[c] == 0)
          else $fatal(1, "Wrong write response c=%0d id=%0d got=%0d", c,id,hdm2ip_aximm_bid[c]);
      end
      if (hdm2ip_aximm_bvalid[c] && ip2hdm_aximm_bready[c]) begin
        assert (aw_done && w_done) else $fatal(1, "Early write response");
        for (int b = 0; b < 64; b++) if (mask[b]) expected[c][address][b*8+:8] = data[b*8+:8];
        // Responses now follow Avalon acceptance, including stalled writes.
        @(negedge ipclk); ip2hdm_aximm_bready[c] = 0;
        transactions++;
        if (mask != '1) partial_writes++;
        return;
      end
      @(negedge ipclk);
      if (aw_done) ip2hdm_aximm_awvalid[c] = 0;
      if (w_done) ip2hdm_aximm_wvalid[c] = 0;
      ip2hdm_aximm_bready[c] = (n % 17 >= 11);
    end
    $fatal(1, "MC_BACKEND_TIMEOUT: write c=%0d",c);
  endtask

  task automatic read_line(input int c, input int address, input int id);
    bit ar_done;
    @(negedge ipclk);
    ip2hdm_aximm_araddr[c] = TEST_HPA + ((address << MCTOP_CXLIP_CHAN_ADDR_LSB) | (c << 6));
    ip2hdm_aximm_arid[c] = id; ip2hdm_aximm_arsize[c] = 6; ip2hdm_aximm_arburst[c] = 1;
    ip2hdm_aximm_arvalid[c] = 1; ar_done = 0;
    ip2hdm_aximm_rready[c] = 1;
    for (int n = 0; n < 1000; n++) begin
      @(posedge ipclk);
      if (ip2hdm_aximm_arvalid[c] && hdm2ip_aximm_arready[c]) ar_done = 1;
      if (hdm2ip_aximm_rvalid[c]) begin
        assert (ar_done && hdm2ip_aximm_rid[c] == id && hdm2ip_aximm_rresp[c] == 0 && hdm2ip_aximm_rlast[c])
          else $fatal(1, "Wrong read response c=%0d id=%0d got=%0d",c,id,hdm2ip_aximm_rid[c]);
        assert (hdm2ip_aximm_rdata[c] === expected[c][address])
          else $fatal(1, "DDR data mismatch c=%0d address=%0d got=%h expected=%h",c,address,hdm2ip_aximm_rdata[c],expected[c][address]);
      end
      if (hdm2ip_aximm_rvalid[c] && ip2hdm_aximm_rready[c]) begin
        @(negedge ipclk); ip2hdm_aximm_rready[c] = 0; transactions++; return;
      end
      @(negedge ipclk);
      if (ar_done) ip2hdm_aximm_arvalid[c] = 0;
      ip2hdm_aximm_rready[c] = (n % 19 >= 12);
    end
    $fatal(1, "MC_BACKEND_TIMEOUT: read c=%0d",c);
  endtask

  // A response is owned by the receiver only after VALID && READY. Check
  // stability globally, including cycles after each transaction task returns.
  for (genvar c=0; c<2; c++) begin : response_monitor
    bit b_stalled=0, r_stalled=0;
    logic [$bits({hdm2ip_aximm_bid[c],hdm2ip_aximm_buser[c],hdm2ip_aximm_bresp[c]})-1:0] b_previous;
    logic [$bits({hdm2ip_aximm_rid[c],hdm2ip_aximm_rdata[c],hdm2ip_aximm_ruser[c],hdm2ip_aximm_rresp[c],hdm2ip_aximm_rlast[c]})-1:0] r_previous;
    always @(posedge ipclk) begin
      if (!ipresetn) begin b_stalled=0; r_stalled=0; end
      else begin
        if (b_stalled) assert(hdm2ip_aximm_bvalid[c] &&
          {hdm2ip_aximm_bid[c],hdm2ip_aximm_buser[c],hdm2ip_aximm_bresp[c]}===b_previous)
          else $fatal(1,"MC_BACKEND_RESPONSE_STALL: B c=%0d",c);
        if (r_stalled) assert(hdm2ip_aximm_rvalid[c] &&
          {hdm2ip_aximm_rid[c],hdm2ip_aximm_rdata[c],hdm2ip_aximm_ruser[c],hdm2ip_aximm_rresp[c],hdm2ip_aximm_rlast[c]}===r_previous)
          else $fatal(1,"MC_BACKEND_RESPONSE_STALL: R c=%0d",c);
        b_stalled=hdm2ip_aximm_bvalid[c]&&!ip2hdm_aximm_bready[c];
        r_stalled=hdm2ip_aximm_rvalid[c]&&!ip2hdm_aximm_rready[c];
        b_previous={hdm2ip_aximm_bid[c],hdm2ip_aximm_buser[c],hdm2ip_aximm_bresp[c]};
        r_previous={hdm2ip_aximm_rid[c],hdm2ip_aximm_rdata[c],hdm2ip_aximm_ruser[c],hdm2ip_aximm_rresp[c],hdm2ip_aximm_rlast[c]};
      end
    end
  end

  initial begin
    logic [511:0] data;
    logic [63:0] mask;
    int c, address;
    logic [255:0] descriptor, changed;
    `include "mc_backend_init.svh"
    emif_avmm_1_axi_0 = `CAPCXL_BOARD_BACKEND_MODE;
    emif_pll_locked = '1; emif_reset_done = '1; emif_cal_success = '1;
    for (int chan=0; chan<2; chan++) for (int a=0; a<64; a++) begin
      memory[chan][a] = 0; expected[chan][a] = 0;
    end
    reset_controller();
    `ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
      sparse_capacity_sweep();
    `endif
    `ifdef CAPCXL_BACKEND_EXTENDED_POLICY
      extended_policy_matrix();
    `endif
    `ifdef CAPCXL_BACKEND_NATIVE
      // Pause in the middle of a real stalled DDR write. An early AXI B
      // response would falsely advertise an idle slice and allow revocation
      // before the old write reached memory. Exercise that race on both slices.
      for (int chan=0;chan<2;chan++) begin
        descriptor=memory_cap;
        fork
          write_line(chan,1,512'h123456789abcdef0,'1,8'had);
          begin
            wait(hdm2emif_avmm_write_emifclk[chan]);
            // The upstream controller launches only after seeing ready.
            // Drop target ready once its registered write is presented,
            // before the following acceptance edge.
            force_backend_stall[chan]=1;
            configure_memory(22'h1c3000,1);
            assert(!memory_idle[chan]) else $fatal(1,"DDR write falsely drained before acceptance");
            configure_memory(22'h1c3020,64'hbad);
            assert(memory_cap===descriptor) else $fatal(1,"Busy grant update was accepted");
            repeat(40) begin
              @(negedge ipclk);
              assert(!memory_idle[chan] && !hdm2ip_aximm_bvalid[chan])
                else $fatal(1,"Stalled DDR write retired during policy drain");
              assert(!hdm2ip_aximm_awready[chan] && !hdm2ip_aximm_arready[chan])
                else $fatal(1,"Paused slice admitted a new address");
            end
            force_backend_stall[chan]=0;
          end
        join
        pause_memory();
        configure_memory(22'h1c3000,5); // clear rejected-update status, stay paused
        configure_memory(22'h1c3000,0);
        read_line(chan,1,8'hae);
      end
      $display("MC_BACKEND_DRAIN_PASS: both slices reject grant changes and new addresses until stalled DDR writes complete");
    `endif
    for (int epoch=0; epoch<3; epoch++) begin
      for (int chan=0; chan<2; chan++) for (int a=1; a<32; a++) begin
        for (int w=0; w<16; w++) data[w*32+:32] = random_word();
        write_line(chan,a,data,'1, a+32*chan);
        read_line(chan,a,a+64);
      end
      for (int n=0; n<240; n++) begin
        c = int'(random_word() & 1); address = 1 + int'(random_word() % 31);
        for (int w=0; w<16; w++) data[w*32+:32] = random_word();
        mask[31:0] = random_word(); mask[63:32] = random_word();
        if (n%5==0) mask = 64'b1 << (n%64);
        if (n%11==0) mask = 0;
        write_line(c,address,data,mask,n%128);
        read_line(c,address,127-n%128);
      end
      `ifdef CAPCXL_BACKEND_SAT
        // Quiesce before changing authority, then prove denied writes did not
        // change memory by reauthorizing and reading the existing data.
        repeat(24) @(negedge ipclk);
        configure_sat(SAT_TEST_ENTRY, 0);
        denied_line(0);
        denied_line(1);
        configure_sat(SAT_TEST_ENTRY, (64'd1 << 48) | (64'd3 << 29) | (64'd1 << 28));
        read_line(1,1,8'hd3);
      `endif
      `ifdef CAPCXL_BACKEND_NATIVE
        descriptor=memory_cap;
        // Each checker must independently deny while SAT remains authorized.
        for(int fault=0; fault<5; fault++) begin
          changed=descriptor;
          case(fault)
            0: changed[196]=0;
            1: changed[197]=1;
            2: changed[195:193]=0;
            3: changed[160:129]=2;
            4: changed[128:64]=65'(TEST_HPA)+64;
          endcase
          program_cap(changed);
          for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
          program_cap(descriptor);
          read_line(0,1,8'he0); read_line(1,1,8'he1);
        end
`ifndef CAPCXL_CEU_ABLATION
        // Production images ignore the reserved laboratory switch. Even a
        // privileged write of bit 198 must not bypass an invalid CEU tag.
        changed=descriptor; changed[196]=0; changed[198]=1;
        program_cap(changed);
        for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
        program_cap(descriptor);
        $display("MC_BACKEND_PRODUCTION_CEU_LOCK_PASS: reserved bypass bit cannot disable production checking");
`else
        // An invalid tag denies with CEU on, succeeds with CEU bypassed, and
        // denies again after restoration. Both channels still enforce SAT.
        changed=descriptor; changed[196]=0; changed[198]=1;
        program_cap(changed);
        read_line(0,1,8'hb0); read_line(1,1,8'hb1);
        configure_sat(SAT_TEST_ENTRY,0);
        for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
        configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
        pause_memory(); configure_memory(22'h151f20,0); configure_memory(22'h1c3000,0);
        for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
        pause_memory(); configure_memory(22'h151f20,64'h1200); configure_memory(22'h1c3000,0);
        read_line(0,1,8'hb2); read_line(1,1,8'hb3);
        changed[198]=0; program_cap(changed);
        for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
        program_cap(descriptor);
        $display("MC_BACKEND_CEU_ABLATION_PASS: both stripes switch, restore, SAT and HDM retained");
`endif
        // CEU permits, SAT permits, but the HDM decoder is disabled.
        pause_memory(); configure_memory(22'h151f20,0); configure_memory(22'h1c3000,0);
        for(int chan=0;chan<2;chan++) begin denied_line(0,chan); denied_line(1,chan); end
        pause_memory(); configure_memory(22'h151f20,64'h1200); configure_memory(22'h1c3000,0);
        read_line(0,1,8'he2); read_line(1,1,8'he3);
      `endif
      reset_controller();
    end
    `ifdef CAPCXL_BACKEND_NATIVE
      held_response_reset_matrix();
    `endif
    assert (backend_reads > 1500 && backend_writes > 900 && backend_stalls > 0 && merged_write_stalls > 0)
      else $fatal(1, "Missing backend coverage");
    $display("MC_BACKEND_PASS: transactions=%0d partial_writes=%0d backend_reads=%0d backend_writes=%0d backend_stalls=%0d merged_write_stalls=%0d",transactions,partial_writes,backend_reads,backend_writes,backend_stalls,merged_write_stalls);
    `ifdef CAPCXL_BACKEND_SAT
      $display("MC_BACKEND_POLICY_PASS: SAT entry=%0d, allowed data roundtrips, denied reads/writes never reach DDR, revoke/regrant preserves payload",(SAT_TEST_ENTRY-16'h1000)/32);
    `endif
    `ifdef CAPCXL_BACKEND_NATIVE
      $display("MC_BACKEND_NATIVE_PASS: both DDR slices, nonzero HPA translation, independent SAT/CEU/HDM denial, grant updates drain requests");
    `endif
    `ifdef CAPCXL_BACKEND_EXTENDED_POLICY
      $display("MC_BACKEND_TOTALS: allowed=%0d denied=%0d total=%0d",transactions,denied_transactions,transactions+denied_transactions);
    `endif
    $finish;
  end
  initial begin #2000000; $fatal(1,"MC_BACKEND_TIMEOUT: global"); end
endmodule
