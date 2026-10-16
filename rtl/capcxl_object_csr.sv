`timescale 1ns/1ps
// Privileged asynchronous command mailbox at CEU +0x800. CSR accesses never
// wait for DDR: software polls STATUS/COMPLETED, so a large initialization
// cannot time out the PCIe CSR fabric. Commands commit only while BOTH stripes
// are paused and drained; admission remains held until both replicas finish.
module capcxl_object_csr #(
  parameter logic [63:0] RAW_BYTES = capcxl_object_pkg::OBJECT_RAW_BYTES,
  parameter logic [63:0] PAYLOAD_BYTES = capcxl_object_pkg::OBJECT_PAYLOAD_BYTES,
  parameter logic [51:0] RETIRED_PAGE = capcxl_object_pkg::OBJECT_RETIRED_PAGE,
  parameter logic [51:0] SPARE_PAGE = capcxl_object_pkg::OBJECT_SPARE_PAGE
)(
  input logic clk, rst_n, quiesced,
  input logic [7:0] address,
  input logic read, write,
  input logic [63:0] writedata,
  input logic [7:0] byteenable,
  output logic [63:0] readdata,
  output logic readdatavalid,
  output logic admission_hold,
  output logic [1:0] cfg_valid,
  input logic [1:0] cfg_ready, cfg_done, cfg_error, armed, fault,
  output logic [2:0] cfg_command,
  output logic [24:0] cfg_object,
  output logic [127:0] cfg_record,
  input logic [1:0][127:0] cfg_readback,
  input logic [1:0][63:0] lookups, hits, misses, fills, denied, invalidations
);
  import capcxl_object_pkg::*;
  logic busy, error_q, replica_fault;
  logic [1:0] completed;
  logic [63:0] sequence_q;
  wire done_both = &(completed | cfg_done | fault);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      readdatavalid <= 0; readdata <= 0;
      busy <= 0; error_q <= 0; replica_fault <= 0; completed <= 0;
      cfg_valid <= 0; cfg_command <= 0; cfg_object <= 0; cfg_record <= 0;
      sequence_q <= 0; admission_hold <= 1;
    end else begin
      // Break the long stripe-status -> global ingress-ready path. A command
      // raises the registered hold on its acceptance edge (below), before
      // cfg_valid can reach either engine. Release is one cycle conservative.
      // Runtime faults also close each local adapter immediately; this global
      // copy stops additional upstream admissions on the following edge.
      admission_hold <= busy || replica_fault || |fault || !(&armed);
      readdatavalid <= read;
      cfg_valid <= cfg_valid & ~cfg_ready;
      if (read) begin
        readdata <= 0;
        case (address)
          8'h00: readdata <= OBJECT_CSR_MAGIC;
          8'h08: readdata <= {57'b0,replica_fault,error_q,fault,armed,busy};
          8'h10: readdata <= RAW_BYTES;
          8'h18: readdata <= PAYLOAD_BYTES;
          8'h20: readdata <= PAYLOAD_BYTES >> 5;
          8'h28: readdata <= {32'(PAYLOAD_BYTES >> OBJECT_SHIFT),16'd32,16'd1024};
          8'h30: readdata <= {39'b0,cfg_object};
          8'h38: readdata <= cfg_record[63:0];
          8'h40: readdata <= cfg_record[127:64];
          8'h48: readdata <= {61'b0,cfg_command};
          8'h50: readdata <= sequence_q;
          8'h60: readdata <= cfg_readback[0][63:0];
          8'h68: readdata <= cfg_readback[0][127:64];
          8'h70: readdata <= cfg_readback[1][63:0];
          8'h78: readdata <= cfg_readback[1][127:64];
          8'h80: readdata <= lookups[0];
          8'h88: readdata <= hits[0];
          8'h90: readdata <= misses[0];
          8'h98: readdata <= fills[0];
          8'ha0: readdata <= denied[0];
          8'ha8: readdata <= invalidations[0];
          8'hb0: readdata <= lookups[1];
          8'hb8: readdata <= hits[1];
          8'hc0: readdata <= misses[1];
          8'hc8: readdata <= fills[1];
          8'hd0: readdata <= denied[1];
          8'hd8: readdata <= invalidations[1];
          8'he0: readdata <= {12'b0,RETIRED_PAGE};
          8'he8: readdata <= {12'b0,SPARE_PAGE};
          8'hf0: readdata <= 4096;
          default: readdata <= 0;
        endcase
      end
      if (busy) begin
        completed <= completed | cfg_done | fault;
        if (done_both) begin
          busy <= 0; sequence_q <= sequence_q+1;
          error_q <= error_q || |cfg_error || |fault;
          if (cfg_readback[0] != cfg_readback[1] && cfg_command != OBJ_INVALIDATE)
            replica_fault <= 1;
        end
      end
      if (write) begin
        if (busy || !quiesced || byteenable != 8'hff || replica_fault || |fault)
          error_q <= 1;
        else case (address)
          8'h30: begin
            if (writedata >= (PAYLOAD_BYTES >> OBJECT_SHIFT)) error_q <= 1;
            else cfg_object <= writedata[24:0];
          end
          8'h38: cfg_record[63:0] <= writedata;
          8'h40: cfg_record[127:64] <= writedata;
          8'h48: begin
            if (writedata < 1 || writedata > 5 || !(&cfg_ready)) error_q <= 1;
            else begin
              cfg_command <= writedata[2:0]; cfg_valid <= 2'b11;
              busy <= 1; completed <= 0; error_q <= 0; admission_hold <= 1;
            end
          end
          default: error_q <= 1;
        endcase
      end
    end
  end
endmodule
