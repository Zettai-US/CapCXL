`timescale 1ns/1ps
// Two trusted host-extension ports and one full-key endpoint, over an on-chip
// ready/valid CKT1 link. Neither a PCIe/CXL PHY nor an x86 core is instantiated.
// This uncached profile has no host data/permission cache to retain authority.
module capcxl_keyed_transport #(parameter int GRANTS=16, TIMEOUT_CYCLES=65536)(
  input logic clk, rst_n, freeze,
  input logic backend_fault,
  output logic quiesced, fault,
  input logic cfg_valid,
  output logic cfg_ready, cfg_done, cfg_error,
  input logic [1:0] cfg_command,
  input logic [63:0] cfg_domain, cfg_base, cfg_extent,
  input logic [127:0] cfg_key,
  input logic [1:0] cfg_rights,
  output logic [63:0] domain, epoch,
  input logic [1:0] cpu_valid,
  output logic [1:0] cpu_ready,
  input logic [1:0][15:0] cpu_id,
  input logic [1:0][63:0] cpu_va,
  input logic [1:0][127:0] cpu_key,
  input logic [1:0] cpu_write, cpu_lam_u57,
  input logic [1:0][511:0] cpu_wdata,
  output logic [1:0] cpu_rsp_valid,
  input logic [1:0] cpu_rsp_ready,
  output logic [1:0][15:0] cpu_rsp_id,
  output logic [1:0][2:0] cpu_status,
  output logic [1:0][511:0] cpu_rdata,
  output logic [1:0] xlate_valid,
  input logic [1:0] xlate_ready,
  output logic [1:0][63:0] xlate_va, xlate_id,
  output logic [1:0] xlate_write,
  input logic [1:0] xlate_rsp_valid,
  output logic [1:0] xlate_rsp_ready,
  input logic [1:0][63:0] xlate_rsp_id, xlate_pa,
  input logic [1:0] xlate_error,
  output logic mem_valid,
  input logic mem_ready,
  output logic [63:0] mem_address,
  output logic mem_write,
  output logic [511:0] mem_wdata,
  input logic mem_rsp_valid,
  output logic mem_rsp_ready,
  input logic [511:0] mem_rdata,
  input logic mem_error
);
  logic [1:0] host_ack, host_idle, host_fault, host_cfg_ready, sync_epoch;
  logic [1:0][63:0] host_domain, host_epoch;
  logic [1:0] tx_valid, tx_ready, rx_valid, rx_ready;
  logic [1:0][511:0] tx_header, tx_data;
  logic dev_req_ready, dev_rsp_valid, dev_rsp_ready, dev_rsp_channel;
  logic [511:0] dev_rsp_header, dev_rsp_data;
  logic [2:0] dev_rsp_status;
  logic dev_idle, dev_fault, dev_cfg_ready;
  logic selected, selection_valid, next_host;
  assign fault=(|host_fault) || dev_fault || backend_fault;
  assign quiesced=freeze && (&host_ack) && dev_idle && !selection_valid &&
                  !(|sync_epoch) && !fault;
  assign cfg_ready=dev_cfg_ready && quiesced;
  for(genvar h=0;h<2;h++) begin: hosts
    assign sync_epoch[h]=host_domain[h]!=domain || host_epoch[h]!=epoch;
    capcxl_keyed_host #(.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) host (
      .clk, .rst_n, .freeze(freeze || sync_epoch[h] || dev_fault),
      .fence_ack(host_ack[h]), .idle(host_idle[h]), .fault(host_fault[h]),
      .cfg_valid(sync_epoch[h] && domain!=0), .cfg_ready(host_cfg_ready[h]),
      .cfg_domain(domain), .cfg_epoch(epoch), .domain(host_domain[h]), .epoch(host_epoch[h]),
      .cpu_valid(cpu_valid[h]), .cpu_ready(cpu_ready[h]), .cpu_id(cpu_id[h]),
      .cpu_va(cpu_va[h]), .cpu_key(cpu_key[h]), .cpu_write(cpu_write[h]),
      .cpu_lam_u57(cpu_lam_u57[h]), .cpu_wdata(cpu_wdata[h]),
      .cpu_rsp_valid(cpu_rsp_valid[h]), .cpu_rsp_ready(cpu_rsp_ready[h]),
      .cpu_rsp_id(cpu_rsp_id[h]), .cpu_status(cpu_status[h]), .cpu_rdata(cpu_rdata[h]),
      .xlate_valid(xlate_valid[h]), .xlate_ready(xlate_ready[h]),
      .xlate_va(xlate_va[h]), .xlate_id(xlate_id[h]), .xlate_write(xlate_write[h]),
      .xlate_rsp_valid(xlate_rsp_valid[h]), .xlate_rsp_ready(xlate_rsp_ready[h]),
      .xlate_rsp_id(xlate_rsp_id[h]), .xlate_pa(xlate_pa[h]), .xlate_error(xlate_error[h]),
      .tx_valid(tx_valid[h]), .tx_ready(tx_ready[h]), .tx_header(tx_header[h]), .tx_data(tx_data[h]),
      .rx_valid(rx_valid[h]), .rx_ready(rx_ready[h]), .rx_header(dev_rsp_header),
      .rx_data(dev_rsp_data), .rx_status(dev_rsp_status));
  end
  always_comb begin
    tx_ready=0; rx_valid=0;
    if(selection_valid) tx_ready[selected]=dev_req_ready;
    if(dev_rsp_valid) rx_valid[dev_rsp_channel]=1;
    dev_rsp_ready=rx_ready[dev_rsp_channel];
  end
  // Hold the chosen packet through backpressure; never join a key and address
  // from different hosts or change arbitration while a header is stalled.
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin selected<=0; selection_valid<=0; next_host<=0; end
    else if(selection_valid) begin
      if(tx_valid[selected] && dev_req_ready) begin selection_valid<=0; next_host<=!selected; end
    end else if(tx_valid[next_host]) begin selected<=next_host; selection_valid<=1; end
    else if(tx_valid[!next_host]) begin selected<=!next_host; selection_valid<=1; end
  end
  capcxl_keyed_endpoint #(.GRANTS(GRANTS),.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) endpoint (
    .clk, .rst_n, .quiesced,
    // Management cannot block draining requests before ALL hosts acknowledge.
    .cfg_valid(cfg_valid && quiesced), .cfg_ready(dev_cfg_ready), .cfg_done, .cfg_error,
    .cfg_command, .cfg_domain, .cfg_base, .cfg_extent, .cfg_key, .cfg_rights,
    .domain, .epoch, .idle(dev_idle), .fault(dev_fault),
    .req_valid(selection_valid && tx_valid[selected]), .req_ready(dev_req_ready),
    .req_channel(selected), .req_header(tx_header[selected]), .req_data(tx_data[selected]),
    .rsp_valid(dev_rsp_valid), .rsp_ready(dev_rsp_ready), .rsp_channel(dev_rsp_channel),
    .rsp_header(dev_rsp_header), .rsp_data(dev_rsp_data), .rsp_status(dev_rsp_status),
    .mem_valid, .mem_ready, .mem_address, .mem_write, .mem_wdata,
    .mem_rsp_valid, .mem_rsp_ready, .mem_rdata, .mem_error);
endmodule
