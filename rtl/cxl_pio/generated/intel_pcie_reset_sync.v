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


// (C) 2001-2016 Altera Corporation. All rights reserved.
// Your use of Altera Corporat's design                tools, logic functions and other
// software and tools, and its AMPP partner logic functions, and any output
// files any of the foregoing (including device programming or simulation
// files), and any associated documentation or information are expressly subject
// to the terms and conditions of the Altera Program License Subscription
// Agreement, Altera MegaCore Function License Agreement, or other applicable
// license agreement, including, without limitation, that your use is for the
// sole purpose of programming logic devices manufactured by Altera and sold by
// Altera or its authorized distributors.  Please refer to the applicable
// agreement for further details.

// synthesis translate_off
`timescale 1ns / 1ps
// synthesis translate_on

//`default_nettype none

module intel_pcie_reset_sync #(
  parameter                  WIDTH_RST              = 1
) (
  input                      clk,
  input                      rst_n,
  output [WIDTH_RST-1:0]     srst_n
);

  wire                       sync_rst_n;

  reg   [WIDTH_RST-1:0]      sync_rst_n_r /* synthesis dont_merge */;
  reg   [WIDTH_RST-1:0]      sync_rst_n_rr /* synthesis dont_merge */;

  assign srst_n              = sync_rst_n_rr;

  intel_std_synchronizer_nocut sync (.clk (clk), .reset_n (rst_n), .din (1'b1), .dout (sync_rst_n) );

  always @(posedge clk) begin
    sync_rst_n_r             <= {(WIDTH_RST){sync_rst_n}};
    sync_rst_n_rr            <= {(WIDTH_RST){sync_rst_n_r}};
  end 


endmodule
`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "swxC1cyBeM4mGlu/VUqBotiiOh8vVrW+2i0o+JyeZngTDWeWFUU0zpH1ZnXXqxZOPMozjYgJssVVSbEnRKrPZfDV8p+kFMdv3bzUIHvg52FXyczeOKEWkU0DTXynE36voF57lALaZI91uF1sgjq+2Loh9eTeUB22ep31OELbYMZK3Rk5QqgMYZY74zMRYeImZXKZuOJNHrbPHMl9T189w3KAuPybtvYyTZbeGIy/zU+FCmnuhHLGbgMSZQjODFy+ygHHbj5n3aafef9YVXys3M9RF1wPDP1mZTClt1elWYXzBNztQ9upjybwCn8+i0rLDN2FYOaQs81VP+3ffeJrG+7OE6qFlmvqV+VK/uSe0Jm3NPgu17tbf2rZ8PKwWbUoGQVkXp9Tkt1GqfQpvCK02npHn2TxCaQ5P3gesy8w4iTnUEGqGUCG2KjOUO1Q6OWNgIVD9LtSZSdXgYMGP0xxdjz5rc6qybi3rzro2UaRWcsTbPDeJuwjCSq+x9tYHjykjE54KoByryjOlX2MCGpo7w5TFCzz1JsHGv4b/uAVfVfb4UTEn2DE0krwN5OyDFgK7fZomHhMRhMfek0UxMg3x0LbE1HiCWvjYQnPGiTP6lzu5FFjJRyW9SmEfXG1ykCr80ot/2rNjJie4nqq3LbFC1p6EL3Tm8GcQfRFKun+SONZnWjM/nqnSXDmcGtwhhssu8metOOshp6ONJQrjg+cmrKZ8lsMWhnX4eBWRbm02NuBHXHeu03lbgvRfsXInzADMU28VyjUuM2qi44RsnAYFEWMbfoVdLoJrfHryK+ilDE0+LEIP+GrkHRdBBv3hQ5ldZc90REiH/BCNHgVY9G2FW1J3Ni9dr6cjZiBpW09ekUEXLHHLIwDV+DutoJvB/OBLNUwWj9oufnuRB4y3yw2sEZqnzaWOBuuDpIYq7Nv6bzv/BT9EIWaWSDJxKnduL4aQ7BvgxjpgGR2+cOvAF0Z+qyv5Ux6HYnf2wCP0NwVWR2EAZCZajOmIHKBKISrmt+k"
`endif