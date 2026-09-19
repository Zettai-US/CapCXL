`timescale 1ns/1ps

module test_capcxl_cafu_avmm_router;
  logic clk = 0;
  always #5 clk = !clk;
  logic rst_n = 0;
  logic [21:0] address = 0;
  logic rd = 0, wr = 0;
  logic [63:0] wd = 0;
  logic [7:0] be = 8'hff;
  logic [1:0] waitreq, valid, ceu_rd, ceu_wr, sat_rd, sat_wr;
  logic [63:0] data [2];
  logic [15:0] ceu_addr [2], sat_addr [2];
  logic [63:0] ceu_wd [2], sat_wd [2];
  logic [7:0] ceu_be [2];
  logic [95:0] cfg [2];
  logic ceu_wait = 1, sat_wait = 1;
  logic ceu_valid = 0, sat_valid = 0;

  for (genvar i = 0; i < 2; i++) begin : mode
    capcxl_cafu_avmm_router #(.PRIVATE_CSR_ENABLE(i == 1)) dut (
      .clk(clk), .rst_n(rst_n), .cafu2ip_csr0_cfg_if(cfg[i]),
      .ip2cafu_csr0_cfg_if(7'b0), .ip_address(address),
      .ip_read(rd), .ip_write(wr), .ip_writedata(wd), .ip_byteenable(be),
      .ip_waitrequest(waitreq[i]), .ip_readdata(data[i]),
      .ip_readdatavalid(valid[i]), .ceu_address(ceu_addr[i]),
      .ceu_read(ceu_rd[i]), .ceu_write(ceu_wr[i]),
      .ceu_writedata(ceu_wd[i]), .ceu_byteenable(ceu_be[i]),
      .ceu_readdata(64'h1234), .ceu_readdatavalid(ceu_valid),
      .ceu_waitrequest(ceu_wait), .sat_address(sat_addr[i]),
      .sat_read(sat_rd[i]), .sat_write(sat_wr[i]), .sat_writedata(sat_wd[i]),
      .sat_readdata(64'h5678), .sat_readdatavalid(sat_valid),
      .sat_waitrequest(sat_wait)
    );
  end

  task automatic check_read(input logic [21:0] a,
                             input logic [63:0] expected0,
                             input logic [63:0] expected1);
    @(negedge clk);
    address = a; rd = 1; wr = 0;
    #1;
    assert (waitreq == 0 && valid == 2'b11)
      else $fatal(1, "local read did not complete at %h", a);
    assert (data[0] == expected0 && data[1] == expected1)
      else $fatal(1, "read data mismatch at %h: %h %h", a, data[0], data[1]);
    assert (!(|ceu_rd) && !(|sat_rd)) else $fatal(1, "local read forwarded");
    @(negedge clk); rd = 0;
  endtask

  task automatic check_private(input logic [21:0] a, input bit sat);
    @(negedge clk);
    address = a; rd = 1; wr = 0;
    ceu_wait = 1; sat_wait = 1; ceu_valid = 0; sat_valid = 0;
    #1;
    assert (!waitreq[0] && valid[0] && data[0] == 0)
      else $fatal(1, "disabled private read stalled at %h", a);
    assert (!ceu_rd[0] && !sat_rd[0] && !ceu_wr[0] && !sat_wr[0])
      else $fatal(1, "disabled private block selected");
    assert (waitreq[1] && !valid[1] && (sat ? sat_rd[1] : ceu_rd[1]))
      else $fatal(1, "enabled private read lost backpressure");
    ceu_wait = 0; sat_wait = 0;
    #1;
    assert (!waitreq[1] && !valid[1]) else $fatal(1, "fabricated private response");
    ceu_valid = 1; sat_valid = 1;
    #1;
    assert (valid[1] && data[1] == (sat ? 64'h5678 : 64'h1234))
      else $fatal(1, "private response not routed");
    rd = 0; wr = 1; wd = 64'habcd; be = 8'h0f;
    ceu_valid = 0; sat_valid = 0; ceu_wait = 1; sat_wait = 1;
    #1;
    assert (!waitreq[0] && !valid[0] && !ceu_wr[0] && !sat_wr[0])
      else $fatal(1, "disabled private write stalled/forwarded");
    assert (waitreq[1] && !valid[1] && (sat ? sat_wr[1] : ceu_wr[1]))
      else $fatal(1, "enabled private write lost backpressure");
    assert (ceu_wd[1] == wd && ceu_be[1] == be && sat_wd[1] == wd)
      else $fatal(1, "private write operands changed");
    assert ((sat ? sat_addr[1] : ceu_addr[1]) == (sat ? 16'h1008 : 16'h0008))
      else $fatal(1, "private address mapping changed");
    @(negedge clk); wr = 0;
  endtask

  task automatic hdm_write(input logic [21:0] a, input logic [63:0] value,
                           input logic [7:0] mask);
    @(negedge clk); address = a; wd = value; be = mask; wr = 1; rd = 0;
    #1;
    assert (waitreq == 0 && valid == 0 && !(|ceu_wr) && !(|sat_wr))
      else $fatal(1, "HDM write routing changed");
    @(posedge clk); #1;
    @(negedge clk); wr = 0;
  endtask

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    check_read(22'h1c0ff0, 64'h43415043584c0001, 64'h43415043584c0001);
    check_read(22'h1c0ff8, 0, 15);
    check_private(22'h1c0008, 0);
    check_private(22'h000008, 0);
    check_private(22'h1c1008, 1);
    check_private(22'h001008, 1);
    check_read(22'h151000, 64'hf000000501110001, 64'hf000000501110001);
    check_read(22'h181000, 64'hf000000501110001, 64'hf000000501110001);
    hdm_write(22'h151f10, 64'h11223344, 8'h0f);
    hdm_write(22'h181f14, 64'h5566778800000000, 8'hf0);
    check_read(22'h151f10, 64'h5566778811223344, 64'h5566778811223344);
    check_read(22'h181f10, 64'h5566778811223344, 64'h5566778811223344);
    hdm_write(22'h151f04, 64'h2, 8'h0f);
    check_read(22'h151f00, 64'h0000000200000000, 64'h0000000200000000);
    assert (cfg[0] == cfg[1] && cfg[0][31:0] == 6)
      else $fatal(1, "HDM status changed by private mode");
    check_read(22'h200e00, 0, 0);
    $display("PASS: private CSR modes, backpressure, response validity and HDM aliases");
    $finish;
  end
endmodule
