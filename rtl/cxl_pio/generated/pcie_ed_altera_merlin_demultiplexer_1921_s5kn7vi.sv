// (C) 2001-2024 Intel Corporation. All rights reserved.
// Your use of Intel Corporation's design tools, logic functions and other 
// software and tools, and its AMPP partner logic functions, and any output 
// files from any of the foregoing (including device programming or simulation 
// files), and any associated documentation or information are expressly subject 
// to the terms and conditions of the Intel Program License Subscription 
// Agreement, Intel FPGA IP License Agreement, or other applicable 
// license agreement, including, without limitation, that your use is for the 
// sole purpose of programming logic devices manufactured by Intel and sold by 
// Intel or its authorized distributors.  Please refer to the applicable 
// agreement for further details.


// (C) 2001-2023 Intel Corporation. All rights reserved.
// Your use of Intel Corporation's design tools, logic functions and other 
// software and tools, and its AMPP partner logic functions, and any output 
// files from any of the foregoing (including device programming or simulation 
// files), and any associated documentation or information are expressly subject 
// to the terms and conditions of the Intel Program License Subscription 
// Agreement, Intel FPGA IP License Agreement, or other applicable 
// license agreement, including, without limitation, that your use is for the 
// sole purpose of programming logic devices manufactured by Intel and sold by 
// Intel or its authorized distributors.  Please refer to the applicable 
// agreement for further details.


// -------------------------------------
// Merlin Demultiplexer
//
// Asserts valid on the appropriate output
// given a one-hot channel signal.
// -------------------------------------

`timescale 1 ns / 1 ns

// ------------------------------------------
// Generation parameters:
//   output_name:         pcie_ed_altera_merlin_demultiplexer_1921_s5kn7vi
//   ST_DATA_W:           1267
//   ST_CHANNEL_W:        1
//   NUM_OUTPUTS:         1
//   VALID_WIDTH:         1
// ------------------------------------------

//------------------------------------------
// Message Supression Used
// QIS Warnings
// 15610 - Warning: Design contains x input pin(s) that do not drive logic
//------------------------------------------

// altera message_off 16753
module pcie_ed_altera_merlin_demultiplexer_1921_s5kn7vi
(
    // -------------------
    // Sink
    // -------------------
    input  [1-1      : 0]   sink_valid,
    input  [1267-1    : 0]   sink_data, // ST_DATA_W=1267
    input  [1-1 : 0]   sink_channel, // ST_CHANNEL_W=1
    input                         sink_startofpacket,
    input                         sink_endofpacket,
    output                        sink_ready,

    // -------------------
    // Sources 
    // -------------------
    output reg                      src0_valid,
    output reg [1267-1    : 0] src0_data, // ST_DATA_W=1267
    output reg [1-1 : 0] src0_channel, // ST_CHANNEL_W=1
    output reg                      src0_startofpacket,
    output reg                      src0_endofpacket,
    input                           src0_ready,


    // -------------------
    // Clock & Reset
    // -------------------
    (*altera_attribute = "-name MESSAGE_DISABLE 15610" *) // setting message suppression on clk
    input clk,
    (*altera_attribute = "-name MESSAGE_DISABLE 15610" *) // setting message suppression on reset
    input reset

);

    localparam NUM_OUTPUTS = 1;
    wire [NUM_OUTPUTS - 1 : 0] ready_vector;

    // -------------------
    // Demux
    // -------------------
    always @* begin
        src0_data          = sink_data;
        src0_startofpacket = sink_startofpacket;
        src0_endofpacket   = sink_endofpacket;
        src0_channel       = sink_channel >> NUM_OUTPUTS;

        src0_valid         = sink_channel[0] && sink_valid;

    end

    // -------------------
    // Backpressure
    // -------------------
    assign ready_vector[0] = src0_ready;

    assign sink_ready = |(sink_channel & ready_vector);

endmodule

`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "swxC1cyBeM4mGlu/VUqBotiiOh8vVrW+2i0o+JyeZngTDWeWFUU0zpH1ZnXXqxZOPMozjYgJssVVSbEnRKrPZfDV8p+kFMdv3bzUIHvg52FXyczeOKEWkU0DTXynE36voF57lALaZI91uF1sgjq+2Loh9eTeUB22ep31OELbYMZK3Rk5QqgMYZY74zMRYeImZXKZuOJNHrbPHMl9T189w3KAuPybtvYyTZbeGIy/zU8kiG2njBr+Qil57eRm/p4jO4v5/0WbE3xyOhzw5u7YPO2T91O9sRXrNkRFftK2Vm3pEYWDdtCE69UM7IbGgawAvqgU4rj2vsXYqdU1HkSj73lX/yfGCdSos9aQ2RlmeUOqjVq7zcML3IPWs1ulL6wZpHj3MMOdieq1GjifOJt6e0s5W3bDGjmU5/5OivXckbTopiwvwpGwEj1ZMs0/E1vdgcpP/EXO+SsPT2KUtelU6tgGRROFRvqaUA9pheBnLZfK4v2D0nz6rgAWXMc3wq5xbCuY/rv0GDVea8jUxb8RT5CitO+TSs3sGv0x0SZANGQGD1gV3hz4Ous12UXdgCmsvB3UsyiqeDSVof5HbwkANG3n++Aqb/1+smeRJRc5m+RSiGpwbrMH0747H8T2ys/hUDWnuwQcX1scTYNHCMhsuRDzJUmOtLGGZFxmKdmMivz1dXaG81MtHSXchehNiu23Cz47p5vbGkSYUGdqjiYnHc/YvUClmfm49dden2kcY5VA68IPIj3rO7wplIkm8fxPbx50NRSbc5Va9gTcP67S1qqaHnrkcCGKWYD9W6WV4feYmHyFPILjeuWf+m6lIl/hJj0IeVPbhvVGZo9h9/ajPI+hPRuA6ucVKzswNHkiyL8X8P0PiGNCXfHbiPiHGB5Yf27ZHwxxysdZE15OgsuuU6FiT7Lkcn4OEjZciMsnFwswzOPzk4W6kLKnbLdBjouajrs5kue8FjJqN2QEgKBBtxntusg0KosPzdg8MJLnyjINlGIaSFbDGRKDVBcATZhG"
`endif