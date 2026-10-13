// Registered timing shell, not a transaction-level adapter or board top.
module capcxl_sat_timing_top (
  input  logic clk,
  input  logic rst_n,
  input  logic mem_req_valid,
  input  logic [63:0] mem_req_addr,
  input  logic [64:0] mem_req_end,
  input  logic [15:0] mem_req_host_id,
  input  logic [2:0] mem_req_type,
  input  logic [63:0] mem_req_data,
  output logic mem_req_ready,
  output logic mem_out_valid,
  output logic [63:0] mem_out_addr,
  output logic [2:0] mem_out_type,
  output logic [63:0] mem_out_data,
  input  logic mem_out_ready,
  output logic access_violation,
  output logic [15:0] violation_host_id,
  output logic [63:0] violation_addr,
  input  logic [15:0] cfg_address,
  input  logic cfg_read,
  input  logic cfg_write,
  input  logic [63:0] cfg_writedata,
  output logic [63:0] cfg_readdata,
  output logic cfg_readdatavalid,
  output logic cfg_waitrequest,
  output logic violation_irq
);
  typedef struct packed {
    logic valid;
    logic [63:0] addr;
    logic [64:0] limit;
    logic [15:0] host_id;
    logic [2:0] req_type;
    logic [63:0] data;
    logic out_ready;
    logic [15:0] cfg_addr;
    logic cfg_rd, cfg_wr;
    logic [63:0] cfg_data;
  } inputs_t;
  typedef struct packed {
    logic ready, valid;
    logic [63:0] addr;
    logic [2:0] req_type;
    logic [63:0] data;
    logic violation;
    logic [15:0] host_id;
    logic [63:0] violation_address;
    logic [63:0] cfg_data;
    logic cfg_valid, cfg_wait, irq;
  } outputs_t;

  inputs_t in_q;
  outputs_t dut_out, out_q;
  logic core_reset_n;
  capcxl_reset_sync u_reset_sync (
    .clk(clk), .async_reset_n(rst_n), .reset_n(core_reset_n)
  );
  // Free-running boundaries keep all request/configuration bits controllable
  // and all results observable, without imposing a synthetic traffic workload.
  always_ff @(posedge clk) begin
    in_q <= {mem_req_valid, mem_req_addr, mem_req_end, mem_req_host_id,
             mem_req_type, mem_req_data, mem_out_ready, cfg_address,
             cfg_read, cfg_write, cfg_writedata};
    out_q <= dut_out;
  end
  assign {mem_req_ready, mem_out_valid, mem_out_addr, mem_out_type,
          mem_out_data, access_violation, violation_host_id, violation_addr,
          cfg_readdata, cfg_readdatavalid, cfg_waitrequest, violation_irq} = out_q;

  capcxl_access_control #(.PIPELINE_COMPARE(1), .PIPELINE_CFG_READ(1), .LOOKUP_CACHE_ENTRIES(0)) u_sat (
    .clk(clk), .rst_n(core_reset_n),
    .mem_req_valid(in_q.valid), .mem_req_addr(in_q.addr),
    .mem_req_end(in_q.limit), .mem_req_host_id(in_q.host_id),
    .mem_req_type(in_q.req_type), .mem_req_data(in_q.data),
    .mem_req_ready(dut_out.ready), .mem_out_valid(dut_out.valid),
    .mem_out_addr(dut_out.addr), .mem_out_type(dut_out.req_type),
    .mem_out_data(dut_out.data), .mem_out_ready(in_q.out_ready),
    .access_violation(dut_out.violation), .violation_host_id(dut_out.host_id),
    .violation_addr(dut_out.violation_address),
    .cfg_address(in_q.cfg_addr), .cfg_read(in_q.cfg_rd),
    .cfg_write(in_q.cfg_wr), .cfg_writedata(in_q.cfg_data),
    .cfg_readdata(dut_out.cfg_data), .cfg_readdatavalid(dut_out.cfg_valid),
    .cfg_waitrequest(dut_out.cfg_wait), .violation_irq(dut_out.irq)
  );
endmodule
