`timescale 1ns/1ps
// The FIFO primitive is abstracted to exercise its input interface under
// independently controlled full/init stalls. This does not verify CDC logic.
module reqfifo (
  input logic wrclk, rdclk, aclr, wrreq, rdreq,
  input logic [674:0] data,
  output logic [5:0] wrusedw,
  output logic wrfull, wrempty, rdempty,
  output logic [674:0] q
);
  logic test_full = 0, test_auto = 0, test_drain = 0, test_almost_full = 0;
  logic [6:0] occupancy = 0;
  always @(posedge wrclk or posedge aclr) begin
    if (aclr) occupancy <= 0;
    else if (test_auto) begin
      case ({wrreq, test_drain && occupancy != 0})
        2'b10: occupancy <= occupancy + 1'b1;
        2'b01: occupancy <= occupancy - 1'b1;
        default: occupancy <= occupancy;
      endcase
      if (wrreq && occupancy >= 64) $fatal(1, "MC_STAGE: FIFO overflow");
    end
  end
  assign wrfull = test_full || occupancy >= 64;
  assign wrusedw = (test_full || test_almost_full) ? 6'd62 : 6'(occupancy);
  assign wrempty = occupancy == 0;
  assign rdempty = 1;
  assign q = 0;
endmodule

module tb_capcxl_mc_input_stage #(parameter bit HEADROOM = 0);
  import ddr_mc_top_common_pkg::*;
  logic ipclk = 0, emifclk = 0;
  always #2 ipclk = !ipclk;
  always #3 emifclk = !emifclk;
  logic ipresetn = 0, emifresetn = 0;
  logic i_mc_baseaddr_cl_valid = 1, i_ram_init_done_ipclk = 1;
  logic [MCTOP_MC_HA_DP_ADDR_WIDTH-1:0] i_mc_baseaddr_cl = 0;
  t_reqfifo_data i_ip2reqfifo_new_req_ipclk;
  t_reqfifo_data drive_req = '0, front_req;
  logic front_awready, front_wready, front_arready;
  assign i_ip2reqfifo_new_req_ipclk = HEADROOM ? front_req : drive_req;
  logic o_mem_cntrl_ready_post_ram_init_ipclk;
  logic o_cdc_reqfifo_full_ipclk, o_cdc_reqfifo_empty_ipclk;
  logic [5:0] o_cdc_reqfifo_fill_level_ipclk;
  logic i_from_rmw_clear_reqfifo_write_valid_emifclk = 1;
  logic i_from_rmw_clear_reqfifo_read_valid_emifclk = 1;
  logic i_from_rmw_memory_ready_emifclk = 0;
  logic i_rmw2reqfifo_ren_emifclk = 0;
  logic o_clocked_reqfifo_rdempty_emifclk, o_real_reqfifo_rdempty_emifclk;
  t_reqfifo_data o_reqfifo2rmw_new_req_emifclk;
  logic i_ram_init_wr_en_emifclk = 0, i_ram_init_done_emifclk = 1;
  logic i_rmw2raminit_ren_emifclk = 0;
  logic [MCTOP_MEMCNTRL_ADDR_WIDTH-1:0] i_ram_init_addr_emifclk = 0;
  logic [MC_LOCAL_AXI_WAC_ID_BW-1:0] i_ram_init_wr_id_emifclk = 0;
  mc_single_chan_cdc_reqfifo_ver2 #(.REG_ON_REQFIFO_INPUT_EN(1)) dut (.*);


  mc_single_chan_ip2hdm_axi_req_chans frontend (
    .ipclk(ipclk),
    .ipresetn(ipresetn),
    .i_mem_cntrl_ready_post_ram_init_ipclk(o_mem_cntrl_ready_post_ram_init_ipclk),
    .i_cdc_reqfifo_full_ipclk(o_cdc_reqfifo_full_ipclk),
    .i_cdc_reqfifo_empty_ipclk(o_cdc_reqfifo_empty_ipclk),
    .i_cdc_reqfifo_fill_level_ipclk(o_cdc_reqfifo_fill_level_ipclk),
    .o_ip2reqfifo_new_req_ipclk(front_req),
    .ip2hdm_aximm_awvalid(drive_req.write),
    .ip2hdm_aximm_awid(drive_req.wr_id[7:0]),
    .ip2hdm_aximm_awaddr({drive_req.address,6'b0}),
    .ip2hdm_aximm_awlen('0),
    .ip2hdm_aximm_awregion('0),
    .ip2hdm_aximm_awuser('0),
    .ip2hdm_aximm_awsize('0),
    .ip2hdm_aximm_awburst('0),
    .ip2hdm_aximm_awprot('0),
    .ip2hdm_aximm_awqos('0),
    .ip2hdm_aximm_awcache('0),
    .ip2hdm_aximm_awlock('0),
    .hdm2ip_aximm_awready(front_awready),
    .ip2hdm_aximm_wvalid(drive_req.write),
    .ip2hdm_aximm_wdata(drive_req.writedata),
    .ip2hdm_aximm_wstrb(drive_req.byteenable),
    .ip2hdm_aximm_wlast('0),
    .ip2hdm_aximm_wuser(drive_req.write_poison),
    .hdm2ip_aximm_wready(front_wready),
    .ip2hdm_aximm_arvalid(drive_req.read),
    .ip2hdm_aximm_arid(drive_req.rd_id[7:0]),
    .ip2hdm_aximm_araddr({drive_req.address,6'b0}),
    .ip2hdm_aximm_arlen('0),
    .ip2hdm_aximm_arregion('0),
    .ip2hdm_aximm_aruser('0),
    .ip2hdm_aximm_arsize('0),
    .ip2hdm_aximm_arburst('0),
    .ip2hdm_aximm_arprot('0),
    .ip2hdm_aximm_arqos('0),
    .ip2hdm_aximm_arcache('0),
    .ip2hdm_aximm_arlock('0),
    .hdm2ip_aximm_arready(front_arready)
  );

  t_reqfifo_data expected[$];
  t_reqfifo_data item;
  int accepted = 0, emitted = 0, stalls = 0, resets = 0, admission_stalls = 0;
  int cancelled_by_reset = 0;
  logic [31:0] stimulus [7];
  bit checking = 0;
  logic [31:0] rng = 32'h58e140d3;
  function automatic logic [31:0] random_word;
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return rng;
  endfunction

  always @(posedge ipclk) begin
    if (!ipresetn) begin
      cancelled_by_reset += expected.size();
      expected.delete();
    end else if (checking) begin
      if (HEADROOM && ((drive_req.write && front_awready) || (drive_req.read && front_arready))) begin
        if (!o_mem_cntrl_ready_post_ram_init_ipclk)
          $fatal(1, "MC_HEADROOM: accepted AXI request while FIFO input stalled");
      end
      if (HEADROOM && !front_awready) admission_stalls++;
      if (dut.reqfifo_wen_ipclk) begin
        if (expected.size() != 1) $fatal(1, "MC_STAGE: missing or duplicate request");
        item = expected.pop_front();
        if (dut.reqfifo_data_in_ipclk[MC_LOCAL_REQFIFO_DATA_BW-1:0] !== item)
          $fatal(1, "MC_STAGE: staged payload changed during stall");
        emitted++;
      end
      if (o_mem_cntrl_ready_post_ram_init_ipclk &&
          (i_ip2reqfifo_new_req_ipclk.read || i_ip2reqfifo_new_req_ipclk.write)) begin
        item = i_ip2reqfifo_new_req_ipclk;
        item.address -= i_mc_baseaddr_cl;
        expected.push_back(item);
        accepted++;
      end
      if (!o_mem_cntrl_ready_post_ram_init_ipclk && expected.size()) stalls++;
      if (expected.size() > 1) $fatal(1, "MC_STAGE: overwritten request");
    end
  end

  task automatic drive(input bit request);
    logic [MC_LOCAL_REQFIFO_DATA_BW-1:0] bits;
    for (int i = 0; i < MC_LOCAL_REQFIFO_DATA_BW; i++) bits[i] = 1'(random_word());
    drive_req = t_reqfifo_data'(bits);
    drive_req.write = request && bits[0];
    drive_req.read = request && !bits[0];
  endtask

  initial begin
    repeat (3) @(negedge ipclk);
    ipresetn = 1;
    emifresetn = 1;
    checking = 1;
    // A request followed immediately by a full FIFO detects the old
    // unconditional payload capture, which erased this pending request.
    if (!HEADROOM) begin
    drive(1);
    @(negedge ipclk);
    dut.reqfifo_inst.test_full = 1;
    drive(0);
    repeat (4) @(negedge ipclk);
    dut.reqfifo_inst.test_full = 0;
    repeat (3) @(negedge ipclk);
    end
    if (!HEADROOM) begin
      // Raise only the occupancy warning, leaving the hard full flag low.
      // Accept a payload on the warning-capture edge, then perturb the inputs
      // through the entire registered-warning stall and release.
      @(negedge ipclk);
      dut.reqfifo_inst.test_almost_full = 1;
      drive(1);
      @(negedge ipclk);
      drive(0);
      repeat (4) @(negedge ipclk);
      dut.reqfifo_inst.test_almost_full = 0;
      repeat (4) @(negedge ipclk);
    end
    dut.reqfifo_inst.test_auto = HEADROOM;
    for (int cycle = 0; cycle < 20000; cycle++) begin
      @(negedge ipclk);
      // Evaluate PRNG calls separately so both simulators use the same stream.
      for (int i = 0; i < 7; i++) stimulus[i] = random_word();
      if ((cycle % 257) == 0) begin
        ipresetn = 0;
        resets++;
      end else ipresetn = 1;
      dut.reqfifo_inst.test_full = !HEADROOM && stimulus[0] % 5 == 0;
      dut.reqfifo_inst.test_drain = HEADROOM && ((cycle % 512) >= 160) && (stimulus[1] % 3 != 0);
      i_mc_baseaddr_cl_valid = HEADROOM || stimulus[2] % 13 != 0;
      i_ram_init_done_ipclk = HEADROOM || stimulus[3] % 17 != 0;
      i_mc_baseaddr_cl = {stimulus[4], stimulus[5]};
      #0.1;
      drive(ipresetn && (HEADROOM || o_mem_cntrl_ready_post_ram_init_ipclk) && stimulus[6] % 5 != 0);
    end
    @(negedge ipclk);
    ipresetn = 1;
    dut.reqfifo_inst.test_full = 0;
    dut.reqfifo_inst.test_drain = 1;
    i_mc_baseaddr_cl_valid = 1;
    i_ram_init_done_ipclk = 1;
    drive(0);
    repeat (80) @(negedge ipclk);
    if (HEADROOM && admission_stalls < 1000) $fatal(1, "MC_HEADROOM: no saturation");
    if (expected.size() || accepted != emitted + cancelled_by_reset || emitted < 5000 || (!HEADROOM && stalls < 1000) || resets < 70)
      $fatal(1, "MC_STAGE: incomplete coverage");
    $display("MC_STAGE_PASS: %0d accepted, %0d emitted, %0d cancelled by reset, %0d pending stall cycles, %0d resets", accepted, emitted, cancelled_by_reset, stalls, resets);
    if (HEADROOM) $display("MC_HEADROOM_PASS: %0d admission stalls, no accepted request lost", admission_stalls);
    $finish;
  end
endmodule

module tb_capcxl_mc_headroom;
  tb_capcxl_mc_input_stage #(.HEADROOM(1)) test();
endmodule
