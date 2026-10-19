`timescale 1ns/1ps
// CKT1 logical interchange from the architectural contract. This is NOT a
// native CXL flit. The ready/valid link must be inside trusted hardware or
// protected by a separately implemented authenticated transport.
package capcxl_key_transport_pkg;
  localparam logic [31:0] CKT_MAGIC = 32'h31544b43;
  localparam logic [7:0] CKT_READ=1, CKT_WRITE=3;
  localparam logic [2:0] CKT_OK=0, CKT_DENIED=1, CKT_PROTOCOL=2, CKT_BACKEND=3;
  localparam logic [1:0] CKT_INIT=0, CKT_MINT=1, CKT_REVOKE=2;
  typedef struct packed {
    logic [63:0] domain, epoch, txn;
    logic [127:0] key;
    logic [63:0] address;
    logic [7:0] op;
  } ckt_request_t;
  function automatic logic [511:0] ckt_encode(input ckt_request_t r);
    logic [511:0] h;
    h=0; h[31:0]=CKT_MAGIC; h[39:32]=r.op; h[63:48]=16'd64;
    h[127:64]=r.txn; h[191:128]=r.epoch; h[319:192]=r.key;
    h[383:320]=r.address; h[447:384]=r.domain;
    return h;
  endfunction
  function automatic ckt_request_t ckt_decode(input logic [511:0] h);
    ckt_request_t r;
    r.op=h[39:32]; r.txn=h[127:64]; r.epoch=h[191:128];
    r.key=h[319:192]; r.address=h[383:320]; r.domain=h[447:384];
    return r;
  endfunction
  function automatic logic ckt_well_formed(input logic [511:0] h);
    ckt_request_t r;
    r=ckt_decode(h);
    return h[31:0]==CKT_MAGIC && h[47:40]==0 && h[63:48]==64 &&
      h[511:448]==0 && r.txn!=0 && r.epoch!=0 && r.domain!=0 && r.key!=0 &&
      r.address[63:52]==0 && r.address[5:0]==0 &&
      (r.op==CKT_READ || r.op==CKT_WRITE);
  endfunction
endpackage
