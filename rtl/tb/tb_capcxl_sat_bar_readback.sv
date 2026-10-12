`timescale 1ns/1ps

module tb_capcxl_sat_bar_readback;
`ifdef CAPCXL_PIPELINE_CFG_READ
  localparam bit CFG_PIPELINE = 1;
`else
  localparam bit CFG_PIPELINE = 0;
`endif
  logic clk = 0;
  always #5 clk = ~clk;
  logic rst_n = 0;
  logic [63:0] s_address = 0;
  logic s_read = 0, s_write = 0;
  logic [255:0] s_writedata = 0, s_readdata;
  logic [31:0] s_byteenable = 0;
  logic [4:0] s_burstcount = 1;
  logic s_readdatavalid, s_waitrequest, s_writeresponsevalid;
  logic [1:0] s_response;
  logic [21:0] m_address;
  logic m_read, m_write, m_waitrequest, m_readdatavalid;
  logic [63:0] m_writedata, m_readdata;
  logic [7:0] m_byteenable;
  logic [15:0] sat_address;
  logic sat_read, sat_write, sat_waitrequest, sat_readdatavalid;
  logic [63:0] sat_writedata, sat_readdata;
  int transactions = 0, delayed_reads = 0;
  logic [15:0] ceu_address;
  logic ceu_read, ceu_write, ceu_waitrequest, ceu_readdatavalid;
  logic [63:0] ceu_readdata;
  int clock_count = 0;
  always @(negedge clk) clock_count = int'($time / 10);
  assign ceu_waitrequest = clock_count % 7 < 3;
  always_ff @(posedge clk) begin
    ceu_readdatavalid <= rst_n && ceu_read && !ceu_waitrequest;
    ceu_readdata <= 64'hfedc_ba98_7654_3210 ^ {48'd0, ceu_address};
  end

  capcxl_avmm_256to64 adapter (.*);
  capcxl_cafu_avmm_router router (
    .clk, .rst_n, .cafu2ip_csr0_cfg_if(), .ip2cafu_csr0_cfg_if(7'b0),
    .ip_address(m_address), .ip_read(m_read), .ip_write(m_write),
    .ip_writedata(m_writedata), .ip_byteenable(m_byteenable),
    .ip_waitrequest(m_waitrequest), .ip_readdata(m_readdata),
    .ip_readdatavalid(m_readdatavalid),
    .ceu_address, .ceu_read, .ceu_write, .ceu_writedata(),
    .ceu_byteenable(), .ceu_readdata, .ceu_readdatavalid,
    .ceu_waitrequest, .sat_address, .sat_read, .sat_write,
    .sat_writedata, .sat_readdata, .sat_readdatavalid, .sat_waitrequest
  );
  capcxl_access_control #(.PIPELINE_CFG_READ(CFG_PIPELINE)) sat (
    .clk, .rst_n, .cfg_address(sat_address), .cfg_read(sat_read),
    .cfg_write(sat_write), .cfg_writedata(sat_writedata),
    .cfg_readdata(sat_readdata), .cfg_readdatavalid(sat_readdatavalid),
    .cfg_waitrequest(sat_waitrequest),
    .mem_req_valid(1'b0), .mem_req_addr(64'b0), .mem_req_end(65'b0),
    .mem_req_host_id(16'b0), .mem_req_type(3'b0), .mem_req_data(64'b0),
    .mem_req_ready(), .mem_out_valid(), .mem_out_addr(), .mem_out_type(),
    .mem_out_data(), .mem_out_ready(1'b1), .access_violation(),
    .violation_host_id(), .violation_addr(), .violation_irq()
  );

  task automatic transfer(input bit wr, input logic [21:0] address,
                          input logic [63:0] data);
    int lane, cycles;
    logic [255:0] expected;
    lane = int'(address[4:3]);
    expected = 0;
    expected[lane*64 +: 64] = data;
    @(negedge clk);
    while (s_waitrequest) @(negedge clk);
    s_address = {42'b0, address[21:5], 5'b0};
    s_byteenable = 32'hff << (lane*8);
    s_writedata = expected;
    s_write = wr;
    s_read = !wr;
    @(posedge clk);
    @(negedge clk);
    s_write = 0;
    s_read = 0;
    // The upstream bus may change immediately after acceptance. The real
    // adapter must keep the router's selected target until its response.
    s_address = 64'h1c0000;
    s_byteenable = 0;
    s_writedata = '1;
    cycles = 0;
    do begin
      if (m_address !== address)
        $fatal(1, "BAR adapter changed downstream response owner");
      @(posedge clk);
      #1;
      cycles++;
      if (cycles > 12) $fatal(1, "BAR readback timeout at %h", address);
    end while (!(wr ? s_writeresponsevalid : s_readdatavalid));
    if (s_response !== 0 || (!wr && s_readdata !== expected))
      $fatal(1, "BAR response %h got %h expected %h", address, s_readdata, expected);
    if (!wr && address >= 22'h1c1000 && address < 22'h1c2000) begin
      // Board mode has two input-distribution and two extra reduction stages.
      if (cycles != 3 + 4 * CFG_PIPELINE) $fatal(1, "Unexpected SAT BAR read latency %0d", cycles);
      delayed_reads++;
    end
    transactions++;
  endtask

  initial begin
    logic [63:0] value;
    repeat (3) @(negedge clk);
    rst_n = 1;
    // Exercise all 128 entries currently exposed by the 4 KiB BAR aperture,
    // every 64-bit lane, and immediate CSR replies between delayed SAT reads.
    for (int i = 0; i < 128; i++) begin
      for (int field = 0; field < 3; field++) begin
        value = (64'h8301_fead_b765_4321 ^ (64'(i) << 32)) + 64'(field);
        transfer(1, 22'('h1c1000 + i*32 + field*8), value);
        if (field == 0) value &= 64'hffff_ffff_f000_0000;
        transfer(0, 22'('h1c1000 + i*32 + field*8), value);
      end
      transfer(0, 22'('h1c1000 + i*32 + 24), 0);
      transfer(0, 22'h1c0ff0, 64'h43415043584c0001);
    end
    transfer(0, 22'h001000, 64'h8301_fead_b000_0000);
    for (int i=0; i<64; i++) begin
      transfer(0, 22'('h1c0100+i*8), 64'hfedc_ba98_7654_3210 ^ (64'('h100+i*8)));
      transfer(0, 22'('h000100+i*8), 64'hfedc_ba98_7654_3210 ^ (64'('h100+i*8)));
    end
    transfer(0, 22'h151000, 64'hf000_0005_0111_0001);
    transfer(0, 22'h181000, 64'hf000_0005_0111_0001);
    transfer(0, 22'h151f00, 0);
    transfer(0, 22'h181f00, 0);
    transfer(0, 22'h1c0ff8, 64'hf);
    transfer(0, 22'h3ffff8, 0);
    $display("BAR_READBACK_PASS: %0d transactions, %0d delayed SAT reads",
             transactions, delayed_reads);
    $finish;
  end
  initial begin
    #1000000;
    $fatal(1, "BAR readback test timeout");
  end
endmodule
