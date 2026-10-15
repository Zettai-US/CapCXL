`timescale 1ns/1ps
module tb_capcxl_avmm_write_commit;
  import ddr_mc_top_common_pkg::*;
  logic clk=0, rst_n=0, ready=0;
  always #5 clk=~clk;
  t_reqfifo_data_post_ecc_avmm req;
  t_emif_fsm_cntrl_to_ecc ctrl;
  logic wr, rd, ack;
  logic [MC_LOCAL_AXI_WAC_ID_BW-1:0] ack_id;
  logic [MCTOP_EMIF_AMM_DATA_WIDTH-1:0] data;
  logic [MCTOP_MEMCNTRL_ADDR_WIDTH-1:0] addr;
  int accepted=0, responses=0;
  mc_single_chan_avmm_fsm dut (
    .emifclk(clk), .emifresetn(rst_n), .emif_avmm_1_axi_0(1'b1),
    .from_mceccreq_new_req_emifclk(req), .to_mceccreq_cntrl_emifclk(ctrl),
    .from_emif_avmm_mem_ready_emifclk(ready),
    .to_emif_avmm_writedata_emifclk(data), .to_emif_avmm_byteenable_emifclk(),
    .to_emif_avmm_address_emifclk(addr), .to_emif_avmm_write_emifclk(wr),
    .to_emif_avmm_read_emifclk(rd), .to_avmm_rsp_rd_id_emifclk(),
    .to_avmm_rsp_wr_id_emifclk(ack_id), .to_avmm_rsp_valid_wr_id_emifclk(ack),
    .to_avmm_rsp_valid_rd_id_emifclk()
  );
  always @(posedge clk) if(rst_n) begin
    if(wr && ready) accepted++;
    if(ack) responses++;
    assert(!ack || (wr && ready && ack_id==req.wr_id))
      else $fatal(1,"WRITE_COMMIT_EARLY: response before DDR accepted write");
  end
  initial begin
    req='0;
    repeat(3) @(negedge clk); rst_n=1;
    @(negedge clk);
    req.write=1; req.wr_id=12'h15a; req.address=7; req.writedata='1;
    repeat(40) begin
      @(negedge clk);
      assert(wr && !ack && addr==7 && data=='1) else $fatal(1,"Write was lost while DDR stalled");
    end
    ready=1;
    @(negedge clk); req='0;
    repeat(4) @(negedge clk);
    assert(accepted==1 && responses==1) else $fatal(1,"Lost or duplicate stalled write completion");
    req.write=1; req.wr_id=12'h12b; req.address=9;
    @(negedge clk); req='0;
    repeat(4) @(negedge clk);
    assert(accepted==2 && responses==2) else $fatal(1,"Unstalled write completion mismatch");
    $display("WRITE_COMMIT_PASS: stalled and unstalled writes complete exactly once after DDR acceptance");
    $finish;
  end
  initial begin #2000; $fatal(1,"WRITE_COMMIT_TIMEOUT"); end
endmodule
