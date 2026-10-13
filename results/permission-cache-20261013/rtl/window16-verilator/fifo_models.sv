`timescale 1ns/1ps
// Functional show-ahead FIFO model. No metastability or vendor timing claim.
module backend_fifo_model #(parameter W=16, D=256, A=$clog2(D)) (
 input wrclk, rdclk, aclr, wrreq, rdreq, input [W-1:0] data,
 output [W-1:0] q, output full, empty, output [A-1:0] usedw);
 logic [W-1:0] mem [D];
 integer unsigned wp=0, rp=0;
 assign full = wp-rp >= D;
 assign empty = wp == rp;
 assign usedw = A'(wp-rp);
 assign q = mem[rp % D];
 always @(posedge wrclk or posedge aclr)
   if (aclr) wp <= 0;
   else if (wrreq) begin
     assert (!full) else $fatal(1,"FIFO overflow");
     mem[wp % D] <= data; wp <= wp+1;
   end
 always @(posedge rdclk or posedge aclr)
   if (aclr) rp <= 0;
   else if (rdreq) begin
     assert (!empty) else $fatal(1,"FIFO underflow");
     rp <= rp+1;
   end
endmodule
// IA780I bypasses this encoder's output; ECC behavior is outside test scope.
module altecc_enc_latency0(input [63:0] data, output [71:0] q);
 assign q={8'b0,data};
endmodule
module reqfifo(input wrclk,rdclk,aclr,wrreq,rdreq,input [674:0] data,
 output [674:0] q,output [5:0] wrusedw,output wrfull,wrempty,rdempty);
 backend_fifo_model #(.W(675),.D(64)) f(.*,.full(wrfull),.empty(rdempty),.usedw(wrusedw));
 assign wrempty=rdempty;
endmodule
module fifo_12b_256w_show_ahead(input clock,aclr,wrreq,rdreq,input [11:0] data,
 output [11:0] q,output [7:0] usedw,output full,empty);
 backend_fifo_model #(.W(12)) f(.*,.wrclk(clock),.rdclk(clock));
endmodule
module rspfifo_580b_256w(input wrclk,rdclk,aclr,wrreq,rdreq,input [579:0] data,
 output [579:0] q,output [7:0] rdusedw,output wrfull,rdempty,rdfull);
 backend_fifo_model #(.W(580)) f(.*,.full(wrfull),.empty(rdempty),.usedw(rdusedw));
 assign rdfull=wrfull;
endmodule
module rspfifo_16b_256w(input wrclk,rdclk,aclr,wrreq,rdreq,input [15:0] data,
 output [15:0] q,output [7:0] rdusedw,output wrfull,rdempty,rdfull);
 backend_fifo_model #(.W(16)) f(.*,.full(wrfull),.empty(rdempty),.usedw(rdusedw));
 assign rdfull=wrfull;
endmodule
