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


package intel_cxl_pio_parameters;
    parameter ENABLE_ONLY_DEFAULT_CONFIG= 0;
    parameter ENABLE_ONLY_PIO           = 0;
    parameter ENABLE_BOTH_DEFAULT_CONFIG_PIO = 1;
    parameter PFNUM_WIDTH               = 3;
    parameter VFNUM_WIDTH               = 12;
    parameter DATA_WIDTH                = 1024;
    parameter BAM_DATAWIDTH             = DATA_WIDTH;
    parameter DEVICE_FAMILY             = "Agilex";
    //parameter CXL_IO_DWIDTH = 256; // Data width for each channel
    //parameter CXL_IO_PWIDTH = 32;  // Prefix Width
    //parameter CXL_IO_CHWIDTH = 1;  // Prefix Width

endpackage
`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "swxC1cyBeM4mGlu/VUqBotiiOh8vVrW+2i0o+JyeZngTDWeWFUU0zpH1ZnXXqxZOPMozjYgJssVVSbEnRKrPZfDV8p+kFMdv3bzUIHvg52FXyczeOKEWkU0DTXynE36voF57lALaZI91uF1sgjq+2Loh9eTeUB22ep31OELbYMZK3Rk5QqgMYZY74zMRYeImZXKZuOJNHrbPHMl9T189w3KAuPybtvYyTZbeGIy/zU9ty9y2RksLko5GYr/+ZmTA/naq7x/lWzbhg7Km3qRP0YT4jPRJ0ecubFO4REvLuocuIwf29LTmC1/3zHYHnqMijiMlMAqSQBJhWeMJ9w0mYdk2VboOEJ/20KNqKPanJVogCdXlYg0SYy2+9oaSoQozZBc3MCFCnC7TKrKCiGyg0bFL22ZQp6/Tz2KjJod9higrySC5mWs5VBl0luv9NINtnX92p3X6kp6U7fjaZOajt6HQkSaGvLn9pBWyenmUIYlQtDkB8x3evOKbhIIq4/yftJnlQ7jfi9dqvlBVX8BhWAwPPGcZMItNgGBzslpiDYfeCyYYfB5oDzBObmVzYKBlvS0VOOWDp1Ia7L7aBkUywfpD9BjBoyjs67oaUE1RNUsswe62yQh3R9+ZxIebe+QB6hxrB8YL04f0pE1NV80TQdqULJEHTCbeB8sY0+1/74iDxFTwg7AHAgR6y5/ysFWJCKqSAGULx87wGXRupcxI85LDV0Olxk1KTVpfSFl32UjUQP2dvdP4wW+WSFV3woyaMtV3SHQ1sKveIxS51b/sMvp5bgaJUUs0f36gTq9zIKT522gMsy9XdVkYhr2+ROoLupy9VmhWaARIrVHv7jIf+Mvu9mVtgt3aeneV6JeS23hc58aQWgfpF36ZnsUUIqESmHGXiejeSv0XVu5o+rGuAW+HeExIhJDKv/JDGA1knuYS3Dx7w09AQzMXWBQkdLicancqBc9CPhplgcTFO67TQaPdXSGU5uMt1elpRrMODTnsxVrw1Z/4Z62FPwS1etxj"
`endif