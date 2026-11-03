`timescale 1ns/1ps
// Full mc_top control/data path, with functional FIFO and Avalon RAM models.
// This test does not model FPGA metastability, DDR PHY, or ECC correction.
module tb_capcxl_object_backend;
  import capcxl_object_pkg::*;
  localparam logic [63:0] TEST_PAYLOAD = 262144;
  logic native_cfg_read=0, native_cfg_readdatavalid;
  logic [63:0] native_cfg_readdata;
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
`ifdef CAPCXL_BACKEND_READ_WINDOW
  bit corrupt_read_id=0, corrupt_read_last=0;
`endif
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
`ifdef CAPCXL_BACKEND_READ_WINDOW
  logic [511:0] queued_data [2][256];
  integer queued_due [2][256];
  integer read_head[2], read_tail[2];
  integer read_latency=0, ipcycles=0, window_peak=0;
  always @(posedge ipclk) ipcycles++;
`endif
  logic [1:0][MCTOP_EMIF_AMM_ADDR_WIDTH-1:0] physical_address;
  for(genvar c=0;c<2;c++) assign physical_address[c] = hdm2emif_avmm_address_emifclk[c][MCTOP_EMIF_AMM_ADDR_WIDTH-1:0];
  integer mem_cycles = 0, backend_reads = 0, backend_writes = 0;
  integer backend_reads_by_channel[2]='{0,0};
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
      if (!emifresetn[c]) begin
        countdown[c] = 0;
`ifdef CAPCXL_BACKEND_READ_WINDOW
        read_head[c]=0; read_tail[c]=0;
`endif
      end
      else begin
`ifdef CAPCXL_BACKEND_READ_WINDOW
        if (read_head[c] < read_tail[c] && mem_cycles >= queued_due[c][read_head[c]%256]) begin
          emif2hdm_avmm_readdata_emifclk[c] <= queued_data[c][read_head[c]%256];
          emif2hdm_avmm_readdatavalid_emifclk[c] <= 1;
          read_head[c]++;
        end
`else
        if (countdown[c] > 0) begin
          countdown[c] = countdown[c] - 1;
          if (countdown[c] == 0) begin
            emif2hdm_avmm_readdata_emifclk[c] <= pending_data[c];
            emif2hdm_avmm_readdatavalid_emifclk[c] <= 1;
          end
        end
`endif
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
                memory[c][int'(physical_address[c])][b*8+:8] = hdm2emif_avmm_writedata_emifclk[c][b*8+:8];
                `else
                // Dense tests retain only low addresses. Initialization at
                // the top of DDR must not alias this storage after reset.
                if (hdm2emif_avmm_address_emifclk[c] < 64)
                  memory[c][hdm2emif_avmm_address_emifclk[c][5:0]][b*8+:8] = hdm2emif_avmm_writedata_emifclk[c][b*8+:8];
                `endif
            backend_writes++;
          end
          if (hdm2emif_avmm_read_emifclk[c]) begin
`ifdef CAPCXL_BACKEND_READ_WINDOW
            assert(read_tail[c]-read_head[c]<256) else $fatal(1,"Avalon model read queue overflow");
            queued_data[c][read_tail[c]%256] = memory[c][int'(physical_address[c])];
            queued_due[c][read_tail[c]%256] = mem_cycles + read_latency + 2 + mem_cycles%9;
            if (read_tail[c]>read_head[c] && queued_due[c][read_tail[c]%256] <= queued_due[c][(read_tail[c]-1)%256])
              queued_due[c][read_tail[c]%256] = queued_due[c][(read_tail[c]-1)%256]+1;
            read_tail[c]++;
`else
            assert (countdown[c] == 0) else $fatal(1, "Unexpected concurrent backend read");
            `ifdef CAPCXL_BACKEND_SPARSE_CAPACITY
            pending_data[c] = memory[c][int'(physical_address[c])];
            `else
            pending_data[c] = memory[c][hdm2emif_avmm_address_emifclk[c][5:0]];
            `endif
            countdown[c] = 2 + mem_cycles % 9;
`endif
            backend_reads++;
            backend_reads_by_channel[c]++;
          end
        end
      end
    end
  end

  task automatic configure_memory(input logic [21:0] address, input logic [63:0] data);
    @(negedge ipclk); native_cfg_address=address; native_cfg_writedata=data; native_cfg_write=1;
    @(negedge ipclk); native_cfg_write=0;
    repeat(3) @(negedge ipclk);
  endtask
  task automatic read_csr(input logic [7:0] address, output logic [63:0] data);
    @(negedge ipclk); native_cfg_address=22'h1c0800+22'(address); native_cfg_read=1;
    @(negedge ipclk); native_cfg_read=0;
    for(int n=0;n<20;n++) begin
      if(native_cfg_readdatavalid) begin data=native_cfg_readdata; return; end
      @(negedge ipclk);
    end
    $fatal(1,"CSR response timeout");
  endtask
  task automatic configure_sat(input logic [15:0] address, input logic [63:0] data);
    @(negedge ipclk); sat_cfg_address=address; sat_cfg_writedata=data; sat_cfg_write=1;
    @(negedge ipclk); sat_cfg_write=0;
    repeat(5) @(negedge ipclk);
  endtask
  task automatic pause_memory;
    configure_memory(22'h1c3000,1);
    for(int n=0;n<10000;n++) begin
      @(negedge ipclk);
      if((&memory_idle) && object_idle) return;
    end
    $fatal(1,"Policy drain timeout");
  endtask
  task automatic command(input int cmd, input int obj, input logic [127:0] record_data);
    logic [63:0] status, before_seq, after_seq;
    pause_memory();
    read_csr(8'h50,before_seq);
    configure_memory(22'h1c0830,64'(obj));
    configure_memory(22'h1c0838,record_data[63:0]);
    configure_memory(22'h1c0840,record_data[127:64]);
    configure_memory(22'h1c0848,64'(cmd));
    for(int n=0;n<100000;n++) begin
      read_csr(8'h50,after_seq);
      if(after_seq==before_seq+1) begin
        read_csr(8'h08,status);
        assert(status==6) else $fatal(1,"Object command failed status=%h",status);
        return;
      end
    end
    $fatal(1,"Object command timeout");
  endtask
  task automatic write_line(input int c, input int address, input logic [511:0] data,
                            input logic [63:0] mask, input int id);
    bit aw_done, w_done;
    @(negedge ipclk);
    ip2hdm_aximm_awaddr[c] = TEST_HPA + 52'(address)*128 + 52'(c)*64;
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
    ip2hdm_aximm_araddr[c] = TEST_HPA + 52'(address)*128 + 52'(c)*64;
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

  task automatic denied_line(input bit wr, input int c, input int address);
    bit accepted=0, accepted_w=0;
    @(negedge ipclk);
    ip2hdm_aximm_awaddr[c]=TEST_HPA+52'(address)*128+52'(c)*64;
    ip2hdm_aximm_araddr[c]=ip2hdm_aximm_awaddr[c];
    ip2hdm_aximm_awid[c]=8'hb1; ip2hdm_aximm_arid[c]=8'hb2;
    ip2hdm_aximm_awsize[c]=6; ip2hdm_aximm_arsize[c]=6;
    ip2hdm_aximm_awburst[c]=1; ip2hdm_aximm_arburst[c]=1;
    ip2hdm_aximm_wdata[c]='1; ip2hdm_aximm_wstrb[c]='1; ip2hdm_aximm_wlast[c]=1;
    ip2hdm_aximm_awvalid[c]=wr; ip2hdm_aximm_wvalid[c]=wr; ip2hdm_aximm_arvalid[c]=!wr;
    ip2hdm_aximm_bready[c]=0; ip2hdm_aximm_rready[c]=0;
    for(int n=0;n<2000;n++) begin
      @(posedge ipclk);
      if(wr && ip2hdm_aximm_awvalid[c] && hdm2ip_aximm_awready[c]) accepted=1;
      if(wr && ip2hdm_aximm_wvalid[c] && hdm2ip_aximm_wready[c]) accepted_w=1;
      if(!wr && ip2hdm_aximm_arvalid[c] && hdm2ip_aximm_arready[c]) accepted=1;
      if(wr ? (hdm2ip_aximm_bvalid[c] && ip2hdm_aximm_bready[c]) :
              (hdm2ip_aximm_rvalid[c] && ip2hdm_aximm_rready[c])) begin
        assert(accepted && (wr ? (accepted_w && hdm2ip_aximm_bid[c]==8'hb1 && hdm2ip_aximm_bresp[c]==2) :
          (hdm2ip_aximm_rid[c]==8'hb2 && hdm2ip_aximm_rresp[c]==2 &&
           hdm2ip_aximm_rlast[c] && hdm2ip_aximm_rdata[c]==0))) else $fatal(1,"Denied response ownership");
        @(negedge ipclk); ip2hdm_aximm_bready[c]=0; ip2hdm_aximm_rready[c]=0;
        denied_transactions++; return;
      end
      @(negedge ipclk);
      if(accepted) begin ip2hdm_aximm_awvalid[c]=0; ip2hdm_aximm_arvalid[c]=0; end
      if(accepted_w) ip2hdm_aximm_wvalid[c]=0;
      ip2hdm_aximm_bready[c]=n>40 && n%9>5; ip2hdm_aximm_rready[c]=n>40 && n%7>4;
    end
    $fatal(1,"Denied request timeout");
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

  bit concurrent_go=0, concurrent_done0=0, concurrent_done1=0;
`ifdef CAPCXL_MAPPING_WINDOWS_TEST
  `include "capcxl_mapping_windows_tests.svh"
  `include "capcxl_dax_ablation_tests.svh"
`endif
  bit stalled_go=0, stalled_done=0;
  initial begin
    wait(concurrent_go);
    for(int k=0;k<50;k++) read_line(0,k%32,8'hc1);
    concurrent_done0=1;
  end
  initial begin
    wait(concurrent_go);
    for(int k=0;k<50;k++) write_line(1,k%32,{16{32'h9175246a^32'(k)}},64'h8102040810204081,8'hc2);
    concurrent_done1=1;
  end
  initial begin
    wait(stalled_go);
    read_line(0,0,8'h7a);
    stalled_done=1;
  end
  initial begin
    object_record_t record_data, full_record;
    logic [255:0] descriptor;
    logic [63:0] status, before0, before1, after0, after1, before_seq, after_seq;
    logic [511:0] data;
    int old_reads, old_writes, addr;
    `include "mc_backend_init.svh"
    emif_avmm_1_axi_0=1;
    emif_pll_locked='1; emif_reset_done='1; emif_cal_success='1;
    for(int c=0;c<2;c++) for(int a=0;a<int'(TEST_PAYLOAD/128);a++) begin
      memory[c][a]=0; expected[c][a]=0;
    end
    repeat(12) @(negedge ipclk);
    ipresetn=1; emifresetn='1;
    wait(mc_sr_status_ipclk[0][4] && mc_sr_status_ipclk[1][4]);
`ifdef CAPCXL_DAX_ABLATION
    // A lab bypass never survives a board-domain reset. This exercises the
    // real policy CSR reset bank, not a testbench assignment to memory_cap.
    configure_memory(22'h1c3038,64'h80);
    assert(memory_cap[199]) else $fatal(1,"DAX_RESET_TEST_NOT_ARMED");
    @(negedge ipclk); ipresetn=0; emifresetn=0;
    repeat(12) @(negedge ipclk);
    assert(!memory_cap[199] && memory_pause && object_hold)
      else $fatal(1,"DAX_RESET_DID_NOT_FAIL_CLOSED");
    ipresetn=1; emifresetn='1;
    wait(mc_sr_status_ipclk[0][4] && mc_sr_status_ipclk[1][4]);
    $display("DAX_RESET_PASS bypass_cleared admission_paused");
`endif
    configure_sat(SAT_TEST_ENTRY+8,64'(TEST_HPA));
    configure_sat(SAT_TEST_ENTRY+16,64'd34359738368);
    configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
    configure_memory(22'h151f10,64'(TEST_HPA));
    configure_memory(22'h151f18,64'd34359738368);
    configure_memory(22'h151f20,64'h1200);
    configure_memory(22'h151f00,64'h0000_0002_0000_0000);
    configure_memory(22'h000f08,64'h0000_0006_0000_0000);
    descriptor=0; descriptor[63:0]=64'(TEST_HPA);
    descriptor[128:64]=65'(TEST_HPA)+65'd34359738368;
    descriptor[160:129]=1; descriptor[192:161]=1;
    descriptor[195:193]=3; descriptor[196]=1;
    for(int w=0;w<4;w++) configure_memory(22'h1c3020+22'(8*w),descriptor[64*w+:64]);
    read_csr(0,status); assert(status==OBJECT_CSR_MAGIC) else $fatal(1,"CSR identity");
    read_csr(8'h08,status); assert(status==0 && object_hold) else $fatal(1,"Unsafe initial admission");
    full_record=0; full_record.valid=1; full_record.read_allowed=1;
    full_record.write_allowed=1; full_record.host_id=1; full_record.upper=1024; full_record.generation=1;
`ifdef CAPCXL_MAPPING_WINDOWS_TEST
`ifdef CAPCXL_DAX_ABLATION
    run_dax_ablation(descriptor);
`endif
`endif
    command(OBJ_INIT,0,full_record);
`ifdef CAPCXL_MAPPING_WINDOWS_TEST
`ifndef CAPCXL_DAX_ABLATION
    run_dax_production_lock(descriptor);
`endif
    run_mapping_windows(full_record);
    $display("tb_capcxl_object_backend: PASS"); $finish;
`endif
    configure_memory(22'h1c3000,0);
    assert(!object_hold && memory_hdm_enable) else $fatal(1,"Init did not open admission");
    // Both channels use independent local replicas; demand fill then reuse
    // all four records in the line. No metadata data leaks into AXI R.
    for(int c=0;c<2;c++) begin
      read_csr(c ? 8'hc0 : 8'h90,before0);
      for(int a=0;a<32;a++) begin
        data={16{32'h239104ac ^ 32'(a+c*2048)}};
        write_line(c,a,data,'1,a); read_line(c,a,a+32);
      end
      read_csr(c ? 8'hc0 : 8'h90,after0);
      assert(after0==before0+1) else $fatal(1,"One-line four-object coalescing failed");
    end
    concurrent_go=1;
    wait(concurrent_done0 && concurrent_done1);
    for(int c=0;c<2;c++) for(int k=0;k<250;k++) begin
      addr=int'(random_word()%2048);
      data={16{random_word()}};
      write_line(c,addr,data,64'h123456789abcdef0,8'h3a); read_line(c,addr,8'h3b);
    end
    for(int c=0;c<2;c++) for(int k=0;k<32;k++) begin
      data={16{32'h8d714a29^32'(k+c*32)}};
      write_line(c,1024+k,data,'1,8'h54); read_line(c,1024+k,8'h55);
      assert(memory[c][1024+k]==0 &&
             memory[c][int'(OBJECT_SPARE_PAGE>>7)+k]==data)
        else $fatal(1,"Retired page not isolated or page offset/stripe was lost");
    end
    // Direct mapped conflict (objects 0 and 8) must not alias authority.
    command(OBJ_INVALIDATE,0,0); configure_memory(22'h1c3000,0);
    read_csr(8'h90,before0);
    read_line(0,0,1); read_line(0,64,2); read_line(0,0,3);
    read_csr(8'h90,after0); assert(after0==before0+3) else $fatal(1,"Full cache tags lost");
    // Warm BOTH replicas, revoke one object, check denied writes leave data
    // intact and neighbouring records survive real mc_top partial-write RMW.
    read_line(1,0,4);
    record_data=full_record; record_data.valid=0; record_data.generation=2;
    command(OBJ_UPDATE,0,record_data); configure_memory(22'h1c3000,0);
    for(int c=0;c<2;c++) begin
      denied_line(0,c,0); denied_line(1,c,0); read_line(c,8,5);
    end
    command(OBJ_CHECK,0,full_record);
    read_csr(8'h60,status); assert(status==0) else $fatal(1,"Revoked management probe allowed");
    command(OBJ_CHECK,1,full_record);
    read_csr(8'h60,status); assert(status==1) else $fatal(1,"Allowed management probe denied");
    command(OBJ_UPDATE,0,full_record); configure_memory(22'h1c3000,0);
    read_line(0,0,6); read_line(1,0,7);
    record_data=full_record; record_data.write_allowed=0;
    command(OBJ_UPDATE,0,record_data); configure_memory(22'h1c3000,0);
    for(int c=0;c<2;c++) begin read_line(c,0,8); denied_line(1,c,0); end
    record_data=full_record; record_data.host_id=2;
    command(OBJ_UPDATE,0,record_data); configure_memory(22'h1c3000,0);
    for(int c=0;c<2;c++) begin denied_line(0,c,0); denied_line(1,c,0); end
    record_data=full_record; record_data.lower=128; record_data.upper=256;
    command(OBJ_UPDATE,0,record_data); configure_memory(22'h1c3000,0);
    for(int c=0;c<2;c++) begin denied_line(0,c,0); read_line(c,1,9); denied_line(1,c,2); end
    // Ordinary payload traffic cannot address metadata, even though SAT,
    // context CEU and HDM all deliberately grant the full raw 32 GiB range.
    old_reads=backend_reads; old_writes=backend_writes;
    for(int c=0;c<2;c++) begin
      denied_line(0,c,int'(TEST_PAYLOAD/128)); denied_line(1,c,int'(TEST_PAYLOAD/128));
      denied_line(0,c,32'h0fffffff); denied_line(1,c,32'h0fffffff);
    end
    assert(old_reads==backend_reads && old_writes==backend_writes) else $fatal(1,"Host reached private metadata");
    command(OBJ_UPDATE,0,full_record); configure_memory(22'h1c3000,0);
    // A command arriving during a stalled demand fetch is rejected. Pausing
    // drains the already-owned request without discarding its response.
    command(OBJ_INVALIDATE,0,0); configure_memory(22'h1c3000,0);
    read_csr(8'h50,before_seq);
    stalled_go=1;
    wait(hdm2emif_avmm_read_emifclk[0]); force_backend_stall[0]=1;
    configure_memory(22'h1c3000,1);
    configure_memory(22'h1c0848,OBJ_UPDATE);
    read_csr(8'h08,status);
    assert(status[5] && !objects.cfg_valid) else $fatal(1,"Busy update accepted");
    force_backend_stall[0]=0;
    wait(stalled_done);
    pause_memory(); read_csr(8'h50,after_seq);
    assert(after_seq==before_seq) else $fatal(1,"Rejected command completed");
    command(OBJ_INVALIDATE,0,0);
    read_csr(8'h90,after0); read_csr(8'hc0,after1);
    read_csr(8'h98,before0); read_csr(8'hc8,before1);
    assert(after0==before0 && after1==before1 && &objects.armed && !(|objects.fault))
      else $fatal(1,"Metadata fill accounting/final status");
    $display("OBJECT_BACKEND_PASS transactions=%0d denied=%0d misses0=%0d misses1=%0d DDR_reads=%0d DDR_writes=%0d partial=%0d",
      transactions,denied_transactions,after0,after1,backend_reads,backend_writes,partial_writes);
    $display("OBJECT_PAGE_REMAP_PASS stripes=2 lines=64 original_page_untouched=1");
    $display("tb_capcxl_object_backend: PASS"); $finish;
  end
  initial begin #10000000; $fatal(1,"Global timeout"); end
endmodule
