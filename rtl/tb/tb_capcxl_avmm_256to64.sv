`timescale 1ns/1ps

module tb_capcxl_avmm_256to64;
  logic clk = 1'b0;
  logic rst_n = 1'b0;

  logic [63:0]  s_address;
  logic         s_read;
  logic [255:0] s_readdata;
  logic         s_readdatavalid;
  logic         s_write;
  logic [255:0] s_writedata;
  logic [31:0]  s_byteenable;
  logic [4:0]   s_burstcount;
  logic         s_waitrequest;
  logic [1:0]   s_response;
  logic         s_writeresponsevalid;

  logic [21:0] m_address;
  logic        m_read;
  logic        m_write;
  logic [63:0] m_writedata;
  logic [7:0]  m_byteenable;
  logic        m_waitrequest;
  logic [63:0] m_readdata;
  logic        m_readdatavalid;

  always #5 clk = ~clk;

  capcxl_avmm_256to64 dut (
    .clk,
    .rst_n,
    .s_address,
    .s_read,
    .s_readdata,
    .s_readdatavalid,
    .s_write,
    .s_writedata,
    .s_byteenable,
    .s_burstcount,
    .s_waitrequest,
    .s_response,
    .s_writeresponsevalid,
    .m_address,
    .m_read,
    .m_write,
    .m_writedata,
    .m_byteenable,
    .m_waitrequest,
    .m_readdata,
    .m_readdatavalid
  );

  task automatic clear_slave_request;
    s_address = '0;
    s_read = 1'b0;
    s_write = 1'b0;
    s_writedata = '0;
    s_byteenable = '0;
    s_burstcount = 5'd1;
  endtask

  task automatic start_read(
    input logic [63:0] address,
    input logic [31:0] byteenable,
    input logic [4:0] burstcount
  );
    @(negedge clk);
    s_address = address;
    s_byteenable = byteenable;
    s_burstcount = burstcount;
    s_read = 1'b1;
    @(posedge clk);
    if (s_waitrequest)
      $fatal(1, "read was not accepted in idle state");
    @(negedge clk);
    s_read = 1'b0;
  endtask

  task automatic start_write(
    input logic [63:0] address,
    input logic [255:0] writedata,
    input logic [31:0] byteenable,
    input logic [4:0] burstcount
  );
    @(negedge clk);
    s_address = address;
    s_writedata = writedata;
    s_byteenable = byteenable;
    s_burstcount = burstcount;
    s_write = 1'b1;
    @(posedge clk);
    if (s_waitrequest)
      $fatal(1, "write was not accepted in idle state");
    @(negedge clk);
    s_write = 1'b0;
  endtask

  initial begin
    clear_slave_request();
    m_waitrequest = 1'b0;
    m_readdata = '0;
    m_readdatavalid = 1'b0;

    repeat (3) @(posedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);

    // A 64-bit read at 0x1c0ff0 arrives in lane 2 of a 32-byte aligned beat.
    start_read(64'h1c0fe0, 32'h00ff0000, 5'd1);
    wait (m_read);
    if (m_address !== 22'h1c0ff0)
      $fatal(1, "read lane address mismatch: %h", m_address);
    @(negedge clk);
    m_readdata = 64'h43415043584c0001;
    m_readdatavalid = 1'b1;
    @(posedge clk);
    @(negedge clk);
    m_readdatavalid = 1'b0;
    wait (s_readdatavalid);
    if (s_response !== 2'b00)
      $fatal(1, "read response was not OKAY");
    if (s_readdata[191:128] !== 64'h43415043584c0001)
      $fatal(1, "read data returned in wrong lane: %h", s_readdata);
    @(posedge clk);

    // A partial write in lane 1 preserves lane-local data and byte enables.
    start_write(
      64'h1c0000,
      {128'b0, 64'h1122334455667788, 64'b0},
      32'h00000f00,
      5'd1
    );
    wait (m_write);
    if (m_address !== 22'h1c0008)
      $fatal(1, "write lane address mismatch: %h", m_address);
    if (m_writedata !== 64'h1122334455667788)
      $fatal(1, "write data mismatch: %h", m_writedata);
    if (m_byteenable !== 8'h0f)
      $fatal(1, "write byte enable mismatch: %h", m_byteenable);
    wait (s_writeresponsevalid);
    if (s_response !== 2'b00)
      $fatal(1, "write response was not OKAY");
    @(posedge clk);

    // Private CSRs intentionally support one 64-bit lane per request.
    start_read(64'h1c0000, 32'h0000ffff, 5'd1);
    wait (s_readdatavalid);
    if (s_response !== 2'b11)
      $fatal(1, "multi-lane read did not return DECERR");
    if (m_read)
      $fatal(1, "multi-lane read reached the CSR router");
    @(posedge clk);

    start_write(64'h1c0000, '0, 32'h000000ff, 5'd2);
    wait (s_writeresponsevalid);
    if (s_response !== 2'b11)
      $fatal(1, "burst write did not return DECERR");
    if (m_write)
      $fatal(1, "burst write reached the CSR router");
    @(posedge clk);

    // Payload must hold while the downstream command is stalled, even when
    // idle upstream buses change after their request was accepted.
    @(negedge clk);
    m_waitrequest = 1'b1;
    start_write(64'h3fffe0, {64'hfedcba9876543210, 192'b0},
                32'h81000000, 5'd1);
    repeat (5) begin
      @(negedge clk);
      s_address = ~s_address;
      s_writedata = ~s_writedata;
      s_byteenable = ~s_byteenable;
      #1;
      if (!m_write || m_address !== 22'h3ffff8 ||
          m_writedata !== 64'hfedcba9876543210 || m_byteenable !== 8'h81)
        $fatal(1, "stalled write payload changed");
    end

    // Reset discards the stalled command; unreset payload must never issue
    // until a new command has captured its own address/data/lane.
    rst_n = 1'b0;
    #1;
    if (m_read || m_write || s_readdatavalid || s_writeresponsevalid)
      $fatal(1, "reset did not flush the stalled command");
    clear_slave_request();
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    m_waitrequest = 1'b0;
    start_read(64'h1c0020, 32'h000000ff, 5'd1);
    if (!m_read || m_address !== 22'h1c0020)
      $fatal(1, "new command used stale payload after reset");
    @(negedge clk);
    m_readdata = 64'h13579bdf2468ace0;
    m_readdatavalid = 1'b1;
    @(negedge clk);
    m_readdatavalid = 1'b0;
    if (!s_readdatavalid || s_readdata !== {192'b0, 64'h13579bdf2468ace0})
      $fatal(1, "post-reset response used stale lane/data");

    $display("PASS: capcxl_avmm_256to64");
    $finish;
  end
endmodule
