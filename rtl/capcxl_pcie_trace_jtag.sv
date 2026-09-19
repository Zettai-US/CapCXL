module capcxl_pcie_trace_jtag (
  input logic capture_clk, ref_clk, reset_n,
  input logic [2047:0] sample_data,
  input logic [7:0] events, triggers, reset_levels,
  input logic [255:0] config_stats,
  input logic [1:0] config_stats_snapshot_ack,
  output logic config_stats_snapshot_req,
  input logic debug_waitrequest, debug_readdatavalid,
  input logic [31:0] debug_readdata,
  output logic debug_read,
  output logic [31:0] debug_address
);
  wire tck, tdi, tdo, cdr, sdr, udr;
  wire [7:0] ir;
  sld_virtual_jtag #(
    .sld_auto_instance_index("NO"), .sld_instance_index(42), .sld_ir_width(8)
  ) u_virtual_jtag (
    .tck(tck), .tdi(tdi), .tdo(tdo), .ir_in(ir), .ir_out(8'h01),
    .virtual_state_cdr(cdr), .virtual_state_sdr(sdr), .virtual_state_udr(udr)
  );
  capcxl_pcie_trace u_recorder (
    .capture_clk(capture_clk), .ref_clk(ref_clk), .reset_n(reset_n),
    .sample_data(sample_data), .events(events), .triggers(triggers),
    .reset_levels(reset_levels), .config_stats(config_stats),
    .config_stats_snapshot_ack(config_stats_snapshot_ack),
    .config_stats_snapshot_req(config_stats_snapshot_req),
    .scan_clk(tck), .scan_tdi(tdi),
    .scan_tdo(tdo), .scan_ir(ir), .scan_cdr(cdr), .scan_sdr(sdr), .scan_udr(udr),
    .debug_waitrequest(debug_waitrequest), .debug_readdatavalid(debug_readdatavalid),
    .debug_readdata(debug_readdata), .debug_read(debug_read), .debug_address(debug_address)
  );
endmodule
