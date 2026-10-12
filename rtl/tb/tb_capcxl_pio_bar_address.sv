`timescale 1ns/1ps

// Exercise the actual PIO header decoder and BAM, ahead of the width adapter.
module tb_capcxl_pio_bar_address;
  logic clk = 0;
  always #5 clk = ~clk;
  logic rst_n = 0;
  logic [127:0] header = 0;
  logic valid = 0, ready;
  logic [63:0] address;
  logic read_cmd, write_cmd;
  logic [31:0] byteenable;
  logic [4:0] burstcount;
  int checked = 0;

  capcxl_cxl_pio_ed_top dut (
    .Clk_i(clk), .Rstn_i(rst_n), .pio_rx_bar(3'b0),
    .pio_rx_eop(valid), .pio_rx_header(header), .pio_rx_payload(256'b0),
    .pio_rx_sop(valid), .pio_rx_valid(valid), .pio_rx_ready(ready),
    .pio_txc_eop(), .pio_txc_header(), .pio_txc_payload(),
    .pio_txc_sop(), .pio_txc_valid(), .pio_to_send_cpl(), .pio_txc_ready(1'b1),
    .ed_rx_bus_number(8'b0), .ed_rx_device_number(5'b0),
    .bar_avmm_address(address), .bar_avmm_read(read_cmd),
    .bar_avmm_readdata(256'b0), .bar_avmm_readdatavalid(1'b0),
    .bar_avmm_write(write_cmd), .bar_avmm_writedata(),
    .bar_avmm_byteenable(byteenable), .bar_avmm_burstcount(burstcount),
    .bar_avmm_waitrequest(1'b0), .bar_avmm_response(2'b0),
    .bar_avmm_writeresponsevalid(1'b0)
  );

  task automatic check_read(input logic [31:0] target);
    int cycles;
    @(negedge clk);
    rst_n = 0;
    valid = 0;
    repeat (16) @(negedge clk);
    rst_n = 1;
    repeat (16) @(negedge clk);
    // One 8-byte MRd, 3DW header. PF0 comes from the real PIO wrapper.
    header = 0;
    header[9:0] = 10'd2;
    header[39:32] = 8'hff;
    header[95:64] = target;
    valid = 1;
    cycles = 0;
    do begin
      @(posedge clk);
      cycles++;
      if (cycles > 100) $fatal(1, "PIO ingress timeout");
    end while (!ready);
    @(negedge clk);
    valid = 0;
    cycles = 0;
    while (!read_cmd) begin
      @(negedge clk);
      cycles++;
      if (cycles > 200) $fatal(1, "PIO BAR timeout at %h", target);
    end
    if (write_cmd || address !== {32'b0, target[31:5], 5'b0} ||
        byteenable !== (32'hff << (target[4:3]*8)) || burstcount !== 5'd1)
      $fatal(1, "PIO BAR target=%h address=%h byteenable=%h burst=%0d",
             target, address, byteenable, burstcount);
    checked++;
  endtask

  initial begin
    // All currently routed SAT entries, each lane, both supported aliases.
    for (int i = 0; i < 128; i++)
      for (int field = 0; field < 4; field++)
        check_read(32'h1c1000 + 32'(i*32 + field*8));
    check_read(32'h1c0ff0);
    check_read(32'h1000);
    check_read(32'h1ff8);
    $display("PIO_BAR_ADDRESS_PASS: %0d host requests", checked);
    $finish;
  end
  initial begin
    #5000000;
    $fatal(1, "PIO BAR test timeout");
  end
endmodule
