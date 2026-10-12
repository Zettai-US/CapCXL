`timescale 1ns/1ps
// Check the complete hardware initialization address sequence at the Avalon
// boundary. No RAM array, PHY, ECC, or metastability model is substituted here.
module tb_capcxl_ddr_init;
  import ddr_mc_top_common_pkg::*;
  import hdm_axi_if_pkg::*;
  localparam MC_SR_STAT_WIDTH = 5;
  localparam longint unsigned LINES = 64'd1 << MCTOP_EMIF_AMM_ADDR_WIDTH;
`ifdef SIM_MC_RAM_INIT_W_ZERO_PARTIAL_ONLY
  localparam longint unsigned START = LINES - 129;
`else
  localparam longint unsigned START = 0;
`endif
  `include "mc_backend_ports.svh"
  `include "mc_backend_dut.svh"
  longint unsigned count[2], cycles = 0;
  logic [1:0] last_seen = 0;
  int last_stall[2];
  logic [1:0] stalled = 0;
  logic [MCTOP_MEMCNTRL_ADDR_WIDTH-1:0] stalled_addr[2];
  always #2 ipclk = ~ipclk;
  always #3 emifclk = ~emifclk;

  always @(negedge emifclk[0]) begin
    cycles++;
    for (int c=0; c<2; c++) begin
      // Different recurring stalls on both channels, including a long stall
      // on the final write. RAM-ready must not precede its acceptance.
      emif2hdm_avmm_ready_emifclk[c] = emifresetn[c] && ((cycles+c*3)%17 >= 4);
      if (hdm2emif_avmm_write_emifclk[c] &&
          hdm2emif_avmm_address_emifclk[c] == LINES-1 && last_stall[c] < 64) begin
        emif2hdm_avmm_ready_emifclk[c] = 0;
        last_stall[c]++;
      end
    end
  end
  always @(posedge emifclk[0]) begin
    for (int c=0; c<2; c++) begin
      if (!emifresetn[c]) begin
        count[c]=0; last_seen[c]=0; last_stall[c]=0; stalled[c]=0;
      end else begin
        assert (!hdm2emif_avmm_read_emifclk[c]) else $fatal(1,"INIT_READ ch=%0d",c);
        if (stalled[c])
          assert (hdm2emif_avmm_write_emifclk[c] &&
                  hdm2emif_avmm_address_emifclk[c] == stalled_addr[c])
            else $fatal(1,"INIT_STABILITY ch=%0d",c);
        if (hdm2emif_avmm_write_emifclk[c]) begin
          assert (hdm2emif_avmm_writedata_emifclk[c] == 0 &&
                  &hdm2emif_avmm_byteenable_emifclk[c])
            else $fatal(1,"INIT_PAYLOAD ch=%0d",c);
          if (emif2hdm_avmm_ready_emifclk[c]) begin
            assert (count[c] < LINES-START && hdm2emif_avmm_address_emifclk[c] == START+count[c])
              else $fatal(1,"INIT_ADDRESS ch=%0d count=%0d addr=%h",c,count[c],hdm2emif_avmm_address_emifclk[c]);
            count[c]++;
            if (count[c] == LINES-START) last_seen[c]=1;
            if (c==0 && count[c]%1048576==0) begin
              $display("DDR_INIT_PROGRESS lines=%0d/%0d",count[c],LINES-START);
              $fflush();
            end
          end
        end
        stalled[c] = hdm2emif_avmm_write_emifclk[c] && !emif2hdm_avmm_ready_emifclk[c];
        stalled_addr[c] = hdm2emif_avmm_address_emifclk[c];
        if (dut.ram_init_done_emifclk[c])
          assert (last_seen[c]) else $fatal(1,"INIT_EARLY_READY ch=%0d count=%0d",c,count[c]);
      end
    end
  end
  initial begin
    `include "mc_backend_init.svh"
    emif_avmm_1_axi_0=1;
    emif_pll_locked='1; emif_reset_done='1; emif_cal_success='1;
    repeat (12) @(negedge ipclk);
    ipresetn=1; emifresetn='1;
    wait (mc_sr_status_ipclk[0] == 5'b11110 && mc_sr_status_ipclk[1] == 5'b11110);
    repeat (100) @(negedge ipclk);
    assert (count[0] == LINES-START && count[1] == LINES-START &&
            last_stall[0] == 64 && last_stall[1] == 64)
      else $fatal(1,"INIT_COVERAGE count=%0d,%0d stall=%0d,%0d",count[0],count[1],last_stall[0],last_stall[1]);
    $display("DDR_INIT_PASS: channels=2 start=%0d lines_per_channel=%0d bytes_per_channel=%0d final_write_stall=64",START,count[0],count[0]*64);
    $finish;
  end
  initial begin
    #20000000000;
    $fatal(1,"DDR_INIT_TIMEOUT count=%0d,%0d status=%h",count[0],count[1],mc_sr_status_ipclk);
  end
endmodule
