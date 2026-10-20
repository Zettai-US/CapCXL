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
 logic read_q,write_q,key_valid_q;
 logic [63:0] writedata_q;
 logic [7:0] byteenable_q;
 logic [5:0] key_data_q;
 (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON" *)
 logic [15:0] address_boundary_q;
 always_ff @(posedge clk) begin
  address_boundary_q<=address;
  read_q<=read; write_q<=write; writedata_q<=writedata;
  byteenable_q<=byteenable; key_data_q<=key_data; key_valid_q<=key_valid;
 end
 capability_extension_unit #(.PIPELINE_MMIO(1)) u_ceu (
  .clk,.rst_n,.req_valid(1'b0),.req_addr('0),.req_is_cxl(1'b0),
  .req_access_type(3'b0),.req_ready(),.rsp_valid(),.rsp_addr(),
  .rsp_fault(),.rsp_status(),.rsp_ready(1'b1),.shadow_regs(),
  .avmm_address(address_boundary_q),.avmm_read(read_q),.avmm_write(write_q),
  .avmm_writedata(writedata_q),.avmm_byteenable(byteenable_q),
  .avmm_readdata(readdata),.avmm_readdatavalid(readdatavalid),
  .avmm_waitrequest(waitrequest),.spdm_derived_key(key_data_q),
  .spdm_key_valid(key_valid_q),.fault_irq());
endmodule
