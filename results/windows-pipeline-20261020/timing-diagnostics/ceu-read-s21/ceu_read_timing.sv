module ceu_read_timing (
 input logic clk,rst_n,
 input logic [15:0] address,
 input logic read,write,
 input logic [63:0] writedata,
 input logic [7:0] byteenable,
 input logic [5:0] key_data,
 input logic key_valid,
 output logic [63:0] readdata,
 output logic readdatavalid,waitrequest
);
 capability_extension_unit #(.PIPELINE_MMIO(1)) u_ceu (
  .clk,.rst_n,.req_valid(1'b0),.req_addr('0),.req_is_cxl(1'b0),
  .req_access_type(3'b0),.req_ready(),.rsp_valid(),.rsp_addr(),
  .rsp_fault(),.rsp_status(),.rsp_ready(1'b1),.shadow_regs(),
  .avmm_address(address),.avmm_read(read),.avmm_write(write),
  .avmm_writedata(writedata),.avmm_byteenable(byteenable),
  .avmm_readdata(readdata),.avmm_readdatavalid(readdatavalid),
  .avmm_waitrequest(waitrequest),.spdm_derived_key(key_data),
  .spdm_key_valid(key_valid),.fault_irq());
endmodule
