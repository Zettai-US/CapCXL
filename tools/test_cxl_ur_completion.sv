`timescale 1ns/1ps
module test_cxl_ur_completion;
  import intel_cxl_pio_parameters::*;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic req_valid = 0, req_sop = 0, req_eop = 0;
  logic [127:0] req_header = 0;
  logic [BAM_DATAWIDTH-1:0] req_data = 0;
  logic ready, cpl_valid, cpl_sop, cpl_eop, passthrough;
  logic [127:0] cpl_header;
  logic [BAM_DATAWIDTH-1:0] cpl_data;
  intel_cxl_default_config dut (
    .clk(clk), .rst_n(rst_n), .default_config_rx_bar(3'b0),
    .default_config_rx_sop_i(req_sop), .default_config_rx_eop_i(req_eop),
    .default_config_rx_header_i(req_header), .default_config_rx_payload_i(req_data),
    .default_config_rx_valid_i(req_valid), .default_config_rx_bus_number(8'h01),
    .default_config_rx_device_number(5'b0), .default_config_rx_function_number(3'b1),
    .default_config_rx_st_ready_o(ready), .default_config_tx_st_ready_i(1'b1),
    .default_config_txc_eop(cpl_eop), .default_config_txc_header(cpl_header),
    .default_config_txc_payload(cpl_data), .default_config_txc_sop(cpl_sop),
    .default_config_txc_valid(cpl_valid), .ed_tx_st0_passthrough_o(passthrough)
  );
  task automatic send(input logic [7:0] opcode, input logic expect_ur);
    @(negedge clk);
    req_header = {32'b0, 32'h01010284, 32'h0010ab0f,
                  opcode, 24'h880001};
    req_valid = 1;
    req_sop = 1;
    req_eop = 1;
    @(posedge clk); #1;
    assert (cpl_valid == expect_ur) else $fatal(1, "valid mismatch opcode=%h", opcode);
    if (expect_ur) begin
      assert (cpl_sop && cpl_eop && passthrough) else $fatal(1, "bad framing");
      assert (cpl_header[31:24] == 8'h0a) else $fatal(1, "not a completion");
      assert (cpl_header[47:45] == 3'd1) else $fatal(1, "expected Unsupported Request");
      assert (cpl_header[63:48] == 16'h0101)
        else $fatal(1, "PF1 completer ID lost");
      assert (cpl_header[95:80] == 16'h0010) else $fatal(1, "requester ID lost");
      assert ({cpl_header[23], cpl_header[19], cpl_header[79:72]} == 10'h3ab)
        else $fatal(1, "10-bit tag lost");
      assert (cpl_data == 0) else $fatal(1, "UR must not invent config data");
    end
    @(negedge clk);
    req_valid = 0;
    req_sop = 0;
    req_eop = 0;
    @(posedge clk); #1;
    assert (!cpl_valid) else $fatal(1, "unexpected repeated completion");
  endtask
  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1;
    repeat (2) @(negedge clk);
    assert (ready) else $fatal(1, "UR block not ready after reset");
    send(8'h04, 1);
    send(8'h44, 1);
    send(8'h05, 1);
    send(8'h45, 1);
    send(8'h40, 0);
    send(8'h60, 0);
    $display("PASS: PF1 CfgRd/CfgWr UR preserves completer/requester/tag; posted requests drop");
    $finish;
  end
  initial begin
    #2000;
    $fatal(1, "timeout");
  end
endmodule
