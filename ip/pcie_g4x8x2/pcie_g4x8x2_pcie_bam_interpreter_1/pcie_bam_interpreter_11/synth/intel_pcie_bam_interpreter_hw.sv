// (C) 2001-2025 Altera Corporation. All rights reserved.
// Your use of Altera Corporation's design tools, logic functions and other 
// software and tools, and its AMPP partner logic functions, and any output 
// files from any of the foregoing (including device programming or simulation 
// files), and any associated documentation or information are expressly subject 
// to the terms and conditions of the Altera Program License Subscription 
// Agreement, Altera IP License Agreement, or other applicable 
// license agreement, including, without limitation, that your use is for the 
// sole purpose of programming logic devices manufactured by Altera and sold by 
// Altera or its authorized distributors.  Please refer to the applicable 
// agreement for further details.


 
// synopsys translate_off
`timescale 1 ps / 1 ps
// synopsys translate_on

module intel_pcie_bam_interpreter_hw #(
   parameter DEVICE_FAMILY    = "Stratix 10",
   parameter PFNUM_WIDTH      = 3,
   parameter VFNUM_WIDTH      = 11,
   parameter BAM_ENABLE       = 0,
   parameter BAS_ENABLE       = 0,
   parameter MAP_BAR          = 0,
   parameter MAP_PF           = 0,
   parameter MAP_VF           = 0,
   parameter ADDR_WIDTH       = 64,
   parameter DATA_WIDTH       = 512,
   parameter BURST_WIDTH      = 4,
   parameter BAM_ADDR_WIDTH   = (BAM_ENABLE ? (ADDR_WIDTH+PFNUM_WIDTH+VFNUM_WIDTH+4) : (ADDR_WIDTH+PFNUM_WIDTH+VFNUM_WIDTH+1)),
   parameter MAP_ADDR_WIDTH   = (BAM_ENABLE ? 
                                 ((MAP_BAR&MAP_PF&MAP_VF) ? (ADDR_WIDTH+PFNUM_WIDTH+VFNUM_WIDTH+4) : 
                                 (MAP_BAR&MAP_PF) ? (ADDR_WIDTH+PFNUM_WIDTH+3) : 
                                 (MAP_BAR) ? (ADDR_WIDTH+3) : (ADDR_WIDTH))
                                 :
                                 ((MAP_BAR&MAP_PF&MAP_VF) ? (ADDR_WIDTH+PFNUM_WIDTH+VFNUM_WIDTH+1) : 
                                 (MAP_BAR&MAP_PF) ? (ADDR_WIDTH+PFNUM_WIDTH) : 
                                 (MAP_BAR) ? (ADDR_WIDTH) : (ADDR_WIDTH))
                                 )
) (
   input  logic                        clk_i,
   input  logic                        reset_i,

   // AVMM Master PIO interface
   input  logic                        pio_read_i,
   input  logic                        pio_write_i,
   input  logic [BAM_ADDR_WIDTH-1:0]   pio_address_i,
   input  logic [BURST_WIDTH-1:0]      pio_burstcount_i,
   input  logic [DATA_WIDTH/8-1:0]     pio_byteenable_i,
   input  logic [DATA_WIDTH-1:0]       pio_writedata_i,
   output logic                        pio_waitrequest_o,
   output logic [DATA_WIDTH-1:0]       pio_readdata_o,
   output logic                        pio_readdatavalid_o,
   output logic [1:0]                  pio_response_o,
   output logic                        pio_writeresponsevalid_o,

   // AVMM Master PIO Conduit
   output logic                        pio_vfactive_o,
   output logic [PFNUM_WIDTH-1:0]      pio_pfnum_o,
   output logic [VFNUM_WIDTH-1:0]      pio_vfnum_o,
   // AVMM Master PIO interface
   output logic                        pio_read_o,
   output logic                        pio_write_o,
   output logic [MAP_ADDR_WIDTH-1:0]   pio_address_o,
   output logic [BURST_WIDTH-1:0]      pio_burstcount_o,
   output logic [DATA_WIDTH/8-1:0]     pio_byteenable_o,
   output logic [DATA_WIDTH-1:0]       pio_writedata_o,
   input  logic                        pio_waitrequest_i,
   input  logic [DATA_WIDTH-1:0]       pio_readdata_i,
   input  logic                        pio_readdatavalid_i,
   input  logic [1:0]                  pio_response_i,
   input  logic                        pio_writeresponsevalid_i,

   // Bursting Master AVMM Interface
   input  logic                        bam_read_i,
   input  logic                        bam_write_i,
   input  logic [BAM_ADDR_WIDTH-1:0]   bam_address_i,
   input  logic [BURST_WIDTH-1:0]      bam_burstcount_i,
   input  logic [DATA_WIDTH/8-1:0]     bam_byteenable_i,
   input  logic [DATA_WIDTH-1:0]       bam_writedata_i,
   output logic                        bam_waitrequest_o,
   output logic [DATA_WIDTH-1:0]       bam_readdata_o,
   output logic                        bam_readdatavalid_o,
   output logic [1:0]                  bam_response_o,

   // Bursting Master AVMM Conduit
   output logic                        bam_vfactive_o,
   output logic [PFNUM_WIDTH-1:0]      bam_pfnum_o,
   output logic [VFNUM_WIDTH-1:0]      bam_vfnum_o,
   // Bursting Master AVMM Interface
   output logic                        bam_read_o,
   output logic                        bam_write_o,
   output logic [MAP_ADDR_WIDTH-1:0]   bam_address_o,
   output logic [BURST_WIDTH-1:0]      bam_burstcount_o,
   output logic [DATA_WIDTH/8-1:0]     bam_byteenable_o,
   output logic [DATA_WIDTH-1:0]       bam_writedata_o,
   input  logic                        bam_waitrequest_i,
   input  logic [DATA_WIDTH-1:0]       bam_readdata_i,
   input  logic                        bam_readdatavalid_i,
   input  logic [1:0]                  bam_response_i,

   // Bursting Master AVMM Interface
   input  logic                        bas_read_i,
   input  logic                        bas_write_i,
   input  logic [64-1:0]               bas_address_i,
   input  logic [BURST_WIDTH-1:0]      bas_burstcount_i,
   input  logic [DATA_WIDTH/8-1:0]     bas_byteenable_i,
   input  logic [DATA_WIDTH-1:0]       bas_writedata_i,
   output logic                        bas_waitrequest_o,
   output logic [DATA_WIDTH-1:0]       bas_readdata_o,
   output logic                        bas_readdatavalid_o,
   output logic [1:0]                  bas_response_o,

   // Bursting Master AVMM Conduit
   output logic                        bas_vfactive_o,
   output logic [3-1:0]                bas_pfnum_o,
   output logic [11-1:0]               bas_vfnum_o,
   // Bursting Master AVMM Interface
   output logic                        bas_read_o,
   output logic                        bas_write_o,
   output logic [64-1:0]               bas_address_o,
   output logic [BURST_WIDTH-1:0]      bas_burstcount_o,
   output logic [DATA_WIDTH/8-1:0]     bas_byteenable_o,
   output logic [DATA_WIDTH-1:0]       bas_writedata_o,
   input  logic                        bas_waitrequest_i,
   input  logic [DATA_WIDTH-1:0]       bas_readdata_i,
   input  logic                        bas_readdatavalid_i,
   input  logic [1:0]                  bas_response_i
   );
`ifdef DBG_ENABLE
  wire [63:0]  bam_bus_trg;
  assign bam_bus_trg[0]      = bam_write_i;
  assign bam_bus_trg[1]      = bam_read_i;
  assign bam_bus_trg[2]      = bam_waitrequest_o;
  assign bam_bus_trg[3]      = bam_readdatavalid_o;
  assign bam_bus_trg[63:8]   = bam_address_i;

  av_mm_256 cfg_bus_mon (
    .acq_clk        (clk_i),
    .acq_trigger_in (bam_bus_trg),
    .acq_data_in    ({bam_address, bam_bus_trg})
  );
`endif
   generate if (BAM_ENABLE) begin : bam_design

      logic                         bam_vfactive;
      logic [PFNUM_WIDTH-1:0]       bam_pfnum;
      logic [VFNUM_WIDTH-1:0]       bam_vfnum;
      logic [2:0]                   bam_bar;
      logic [ADDR_WIDTH-1:0]        bam_address;

      assign {bam_vfactive,bam_pfnum,bam_vfnum,bam_bar,bam_address} = bam_address_i;

      if (MAP_BAR&MAP_PF&MAP_VF) begin
         assign bam_address_o = {bam_vfactive,bam_pfnum,bam_vfnum,bam_bar,bam_address};
      end else if (MAP_BAR&MAP_PF) begin
         assign bam_address_o = {bam_pfnum,bam_bar,bam_address};
      end else if (MAP_BAR) begin
         assign bam_address_o = {bam_bar,bam_address};
      end else begin
         assign bam_address_o = {bam_address};
      end

      assign bam_vfactive_o      = bam_vfactive        ;
      assign bam_pfnum_o         = bam_pfnum           ;
      assign bam_vfnum_o         = bam_vfnum           ;
      assign bam_read_o          = bam_read_i          ;
      assign bam_write_o         = bam_write_i         ;
      assign bam_burstcount_o    = bam_burstcount_i    ;
      assign bam_byteenable_o    = bam_byteenable_i    ;
      assign bam_writedata_o     = bam_writedata_i     ;
      assign bam_waitrequest_o   = bam_waitrequest_i   ;
      assign bam_readdata_o      = bam_readdata_i      ;
      assign bam_readdatavalid_o = bam_readdatavalid_i ;
      assign bam_response_o      = bam_response_i      ;

   end else begin : pio_design

      logic                         pio_vfactive;
      logic [PFNUM_WIDTH-1:0]       pio_pfnum;
      logic [VFNUM_WIDTH-1:0]       pio_vfnum;
      logic [ADDR_WIDTH-1:0]        pio_address;

      assign {pio_vfactive,pio_pfnum,pio_vfnum,pio_address} = pio_address_i;

      if (MAP_BAR&MAP_PF&MAP_VF) begin
         assign pio_address_o = {pio_vfactive,pio_pfnum,pio_vfnum,pio_address};
      end else if (MAP_BAR&MAP_PF) begin
         assign pio_address_o = {pio_pfnum,pio_address};
      end else if (MAP_BAR) begin
         assign pio_address_o = {pio_address};
      end else begin
         assign pio_address_o = {pio_address};
      end

      assign pio_vfactive_o            = pio_vfactive             ;
      assign pio_pfnum_o               = pio_pfnum                ;
      assign pio_vfnum_o               = pio_vfnum                ;
      assign pio_read_o                = pio_read_i               ;
      assign pio_write_o               = pio_write_i              ;
      assign pio_burstcount_o          = pio_burstcount_i         ;
      assign pio_byteenable_o          = pio_byteenable_i         ;
      assign pio_writedata_o           = pio_writedata_i          ;
      assign pio_waitrequest_o         = pio_waitrequest_i        ;
      assign pio_readdata_o            = pio_readdata_i           ;
      assign pio_readdatavalid_o       = pio_readdatavalid_i      ;
      assign pio_response_o            = pio_response_i           ;
      assign pio_writeresponsevalid_o  = pio_writeresponsevalid_i ;

   end endgenerate

      assign bas_vfactive_o      = 'h0                 ;
      assign bas_pfnum_o         = 'h0                 ;
      assign bas_vfnum_o         = 'h0                 ;

      assign bas_address_o       = bas_address_i       ;
      assign bas_read_o          = bas_read_i          ;
      assign bas_write_o         = bas_write_i         ;
      assign bas_burstcount_o    = bas_burstcount_i    ;
      assign bas_byteenable_o    = bas_byteenable_i    ;
      assign bas_writedata_o     = bas_writedata_i     ;
      assign bas_waitrequest_o   = bas_waitrequest_i   ;
      assign bas_readdata_o      = bas_readdata_i      ;
      assign bas_readdatavalid_o = bas_readdatavalid_i ;
      assign bas_response_o      = bas_response_i      ;
endmodule
 
`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "ngFE4I4T2Rp8bjmuo5Cw/dvDtxejwIM5i+YRVztfiK2tk/ZQr9D6BTnQprqjeYrspisjuE5AIz5mFlBFklB239Ip9oi6eiDagIMYWcPLfOlCq6FGXKJ1xsK/CLIrY7lngrj/Gt1eX5ySZHG4MSOkhMM82P8FeSz8KAUFjnkIdq4nDdCVzc/kYVFgEsKpzNaoM2PAFSYqwZZIadiwCZdSZxaSyMrQu3zMGX1+9dHjKiWivXw1IQ3qUSvYoNzPOkdhxtwW3liahwsfPLP/JQFFoQZ38TFrZpBM6Vx/7cAGeHsU2uuFPWZAd3hEwZSniGs/kKB2EOEzmCqiRt39sLw95eVo0tle9oWNFu6ZvMZduyOkenPpmpNWxsJAzr+ElhLPEWi/XrRTFyDDVNTzd4H247d43OYRWqwsQwNkkUtpSKO0fpRC8msUoLwp78LNS72gJ0YBy6jzUSg2h5Q93rK/foVlYxyeVc9L9BRup2Pn0xlgrR+91/uoeBnyKJepJawRUpypC1szz+DnheOk7/56KLFxLpAfICWYbpvR/HDtJk8oyhdV2r+zI6XLPdNbullplFA6GRYochT84baIISzlTAQmhIhS1GJqD6J3ondggZjfWvpl7W6T06i5wzwdP4MDfstmYk5SBK08ZK/IOUFqAgZ0IosylchK7qfFwBw5S7cwm8NsaLEIcVTy0qEtCzQ04cAng3HS4+e5N46ePXhZwWKsXXliBtCVvrAB264apHFv1fR/plqkzXjZltanNtlorTE01w706exL5egKGCrWfDqo7M5GJ5wMYN1a7+ameUirL5s2YvNy8jg1B+LcUS9GLj/kGFeI1wGfvMxmhHWBYKwRLnECYRHn2VDwFhEM/svKJWdp1mTPdwpIrtrXlXnHClkOdwechGZAHHpUKBORwLbNsJDgESPDRG6YvHksbxC7vDrNbEMae70wxcHfJO2ZJL9qKhadG9SzO4as+2/4afuI1pGVDJ8aTEK9Cv9jmDrXkI4/NhhK77h88itso0Ax"
`endif
