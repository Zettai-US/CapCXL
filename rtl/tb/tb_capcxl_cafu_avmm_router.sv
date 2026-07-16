`timescale 1ns/1ps

module tb_capcxl_cafu_avmm_router;
  logic         clk;
  logic         rst_n;
  logic [95:0]  cafu2ip_csr0_cfg_if;
  logic [6:0]   ip2cafu_csr0_cfg_if;
  logic [21:0]  ip_address;
  logic         ip_read;
  logic         ip_write;
  logic [63:0]  ip_writedata;
  logic [7:0]   ip_byteenable;
  logic         ip_waitrequest;
  logic [63:0]  ip_readdata;
  logic         ip_readdatavalid;
  logic [15:0]  ceu_address;
  logic         ceu_read;
  logic         ceu_write;
  logic [63:0]  ceu_writedata;
  logic [7:0]   ceu_byteenable;
  logic [63:0]  ceu_readdata;
  logic         ceu_readdatavalid;
  logic         ceu_waitrequest;
  logic [15:0]  sat_address;
  logic         sat_read;
  logic         sat_write;
  logic [63:0]  sat_writedata;
  logic [63:0]  sat_readdata;
  logic         sat_readdatavalid;
  logic         sat_waitrequest;

  int pass_count;
  int fail_count;

  capcxl_cafu_avmm_router dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic check(input string name, input logic condition);
    if (condition) begin
      $display("[PASS] %s", name);
      pass_count++;
    end else begin
      $display("[FAIL] %s", name);
      fail_count++;
    end
  endtask

  task automatic avmm_read(input logic [21:0] addr,
                           output logic [63:0] data);
    @(negedge clk);
    ip_address = addr;
    ip_read = 1'b1;
    ip_write = 1'b0;
    #1;
    data = ip_readdata;
    @(negedge clk);
    ip_read = 1'b0;
  endtask

  task automatic avmm_write(input logic [21:0] addr,
                            input logic [63:0] data);
    @(negedge clk);
    ip_address = addr;
    ip_read = 1'b0;
    ip_write = 1'b1;
    ip_writedata = data;
    ip_byteenable = 8'hff;
    @(posedge clk);
    @(negedge clk);
    ip_write = 1'b0;
  endtask

  initial begin
    logic [63:0] data;

    pass_count = 0;
    fail_count = 0;
    rst_n = 1'b0;
    ip2cafu_csr0_cfg_if = '0;
    ip_address = '0;
    ip_read = 1'b0;
    ip_write = 1'b0;
    ip_writedata = '0;
    ip_byteenable = 8'hff;
    ceu_readdata = 64'hce00_ce00_ce00_ce00;
    ceu_readdatavalid = 1'b1;
    ceu_waitrequest = 1'b0;
    sat_readdata = 64'h5a70_5a70_5a70_5a70;
    sat_readdatavalid = 1'b1;
    sat_waitrequest = 1'b0;

    repeat (3) @(posedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);

    avmm_read(22'h1c0ff0, data);
    check("CapCXL identity", data == 64'h43415043584c0001);
    check("identity read excluded from CEU", !ceu_read);

    avmm_read(22'h1c0ff8, data);
    check("CapCXL capabilities", data == 64'h000000000000000f);
    check("capability read excluded from CEU", !ceu_read);

    avmm_read(22'h151000, data);
    check("live component capability header",
          data == 64'hf0000005_01110001);

    avmm_read(22'h181000, data);
    check("reference component capability header",
          data == 64'hf0000005_01110001);

    avmm_write(22'h151f10, 64'h0000000080000000);
    avmm_write(22'h151f14, 64'h0000000000000018);
    avmm_write(22'h151f18, 64'h0000000000000000);
    avmm_write(22'h151f1c, 64'h0000000000000001);
    avmm_write(22'h151f24, 64'h0000000000000000);
    avmm_write(22'h151f28, 64'h0000000000000000);
    avmm_write(22'h151f20, 64'h0000000000001200);

    avmm_read(22'h151f10, data);
    check("HDM base readback", data == 64'h00000018_80000000);
    avmm_read(22'h151f18, data);
    check("HDM size readback", data == 64'h00000001_00000000);
    avmm_read(22'h151f20, data);
    check("HDM commit accepted", data[10:9] == 2'b11);
    check("HDM Type3 host-only mode retained", data[12] == 1'b1);

    avmm_read(22'h1c0020, data);
    check("CEU read data routed", data == ceu_readdata);
    check("CEU relative address", ceu_address == 16'h0020);

    avmm_write(22'h1c0030, 64'h123456789abcdef0);
    check("CEU write routed", ceu_address == 16'h0030 &&
          ceu_writedata == 64'h123456789abcdef0 &&
          ceu_byteenable == 8'hff);

    avmm_read(22'h1c1010, data);
    check("SAT read data routed", data == sat_readdata);
    check("SAT module address", sat_address == 16'h1010);

    avmm_write(22'h1c1018, 64'h0fedcba987654321);
    check("SAT write routed", sat_address == 16'h1018 &&
          sat_writedata == 64'h0fedcba987654321);

    $display("tb_capcxl_cafu_avmm_router: %s (%0d passed, %0d failed)",
             fail_count == 0 ? "PASS" : "FAIL", pass_count, fail_count);
    if (fail_count != 0)
      $fatal(1, "router regression failed");
    $finish;
  end

endmodule
