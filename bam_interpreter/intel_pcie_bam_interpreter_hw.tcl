# (C) 2001-2025 Altera Corporation. All rights reserved.
# Your use of Altera Corporation's design tools, logic functions and other 
# software and tools, and its AMPP partner logic functions, and any output 
# files from any of the foregoing (including device programming or simulation 
# files), and any associated documentation or information are expressly subject 
# to the terms and conditions of the Altera Program License Subscription 
# Agreement, Altera IP License Agreement, or other applicable 
# license agreement, including, without limitation, that your use is for the 
# sole purpose of programming logic devices manufactured by Altera and sold by 
# Altera or its authorized distributors.  Please refer to the applicable 
# agreement for further details.


package require -exact qsys 19.4
 
global env
set QUARTUS_ROOTDIR $env(QUARTUS_ROOTDIR)
 
set_module_property NAME pcie_bam_interpreter
set_module_property DESCRIPTION "BAM interface BAR/PF/VF Interpreter"
set_module_property VERSION 1.1	
#set_module_property GROUP "Interface Protocols/PCI Express/QSYS Example Designs"
set_module_property AUTHOR "Intel Corporation"
set_module_property DISPLAY_NAME "BAM interface BAR/PF/VF Interpreter"
set_module_property ELABORATION_CALLBACK elaboration_callback
set_module_property EDITABLE true
set_module_property REPORT_TO_TALKBACK false
set_module_property ALLOW_GREYBOX_GENERATION false
set_module_property INSTANTIATE_IN_SYSTEM_MODULE true
set_module_property HIDE_FROM_QSYS false
set_module_property INTERNAL false
set_module_property SUPPORTED_DEVICE_FAMILIES {"Stratix 10" "Agilex 7" "Agilex 9"}
 
 
add_fileset synth QUARTUS_SYNTH proc_quartus_synth
set_fileset_property synth TOP_LEVEL intel_pcie_bam_interpreter_hw
 
add_fileset sim_verilog SIM_VERILOG proc_sim_verilog
set_fileset_property sim_verilog TOP_LEVEL intel_pcie_bam_interpreter_hw
 
 
proc proc_quartus_synth {name} {
   global QUARTUS_ROOTDIR
   add_fileset_file intel_pcie_bam_interpreter_hw.sv SYSTEM_VERILOG PATH intel_pcie_bam_interpreter_hw.sv TOP_LEVEL_FILE
}
 
proc proc_sim_verilog {name} {
	global QUARTUS_ROOTDIR
   add_fileset_file intel_pcie_bam_interpreter_hw.sv SYSTEM_VERILOG PATH intel_pcie_bam_interpreter_hw.sv TOP_LEVEL_FILE
}
 
proc add_parameters_ui_system_settings {} {
   
 
   # DEVICE_FAMILY
   add_parameter          DEVICE_FAMILY STRING "Stratix 10"
   set_parameter_property DEVICE_FAMILY ALLOWED_RANGES { "Stratix 10" "Agilex 7" "Agilex 9"}
   set_parameter_property DEVICE_FAMILY VISIBLE true
   set_parameter_property DEVICE_FAMILY HDL_PARAMETER true
   set_parameter_property DEVICE_FAMILY DESCRIPTION "Selects the devicefamily"
 
   # PFNUM_WIDTH
   add_parameter          PFNUM_WIDTH integer 1
   set_parameter_property PFNUM_WIDTH ALLOWED_RANGES {1:3}
   set_parameter_property PFNUM_WIDTH VISIBLE true
   set_parameter_property PFNUM_WIDTH HDL_PARAMETER true
 
   # VFNUM_WIDTH
   add_parameter          VFNUM_WIDTH integer 1
   set_parameter_property VFNUM_WIDTH ALLOWED_RANGES {1:11}
   set_parameter_property VFNUM_WIDTH VISIBLE true
   set_parameter_property VFNUM_WIDTH HDL_PARAMETER true
  
   # BAM_ENABLE
   add_parameter          BAM_ENABLE integer 0
   set_parameter_property BAM_ENABLE ALLOWED_RANGES {0:1}
   set_parameter_property BAM_ENABLE VISIBLE true
   set_parameter_property BAM_ENABLE HDL_PARAMETER true
   set_parameter_property BAM_ENABLE DESCRIPTION "Selects the Bursting master in Example design"
 
   # MAP_BAR
   add_parameter          MAP_BAR integer 0
   set_parameter_property MAP_BAR ALLOWED_RANGES {0:1}
   set_parameter_property MAP_BAR VISIBLE true
   set_parameter_property MAP_BAR HDL_PARAMETER true
   set_parameter_property MAP_BAR DESCRIPTION "Selects the BAR decoding for BAM address bus"
 
   # MAP_PF
   add_parameter          MAP_PF integer 0
   set_parameter_property MAP_PF ALLOWED_RANGES {0:1}
   set_parameter_property MAP_PF VISIBLE true
   set_parameter_property MAP_PF HDL_PARAMETER true
   set_parameter_property MAP_PF DESCRIPTION "Selects the PF decoding for BAM address bus"
 
   # MAP_VF
   add_parameter          MAP_VF integer 0
   set_parameter_property MAP_VF ALLOWED_RANGES {0:1}
   set_parameter_property MAP_VF VISIBLE true
   set_parameter_property MAP_VF HDL_PARAMETER true
   set_parameter_property MAP_VF DESCRIPTION "Selects the VF decoding for BAM address bus"
 
   # ADDR_WIDTH
   add_parameter          ADDR_WIDTH integer 64 
   set_parameter_property ADDR_WIDTH ALLOWED_RANGES {9:64}
   set_parameter_property ADDR_WIDTH VISIBLE true
   set_parameter_property ADDR_WIDTH HDL_PARAMETER true

   # DATA_WIDTH
   add_parameter          DATA_WIDTH integer 512
   set_parameter_property DATA_WIDTH ALLOWED_RANGES { "512" "256" "128" "64" "32" "16" "8" }
   set_parameter_property DATA_WIDTH VISIBLE true
   set_parameter_property DATA_WIDTH HDL_PARAMETER true

   # BURST_WIDTH
   add_parameter          BURST_WIDTH integer 4
   set_parameter_property BURST_WIDTH ALLOWED_RANGES { "1" "2" "3" "4" "5" "6" "7" }
   set_parameter_property BURST_WIDTH VISIBLE true
   set_parameter_property BURST_WIDTH HDL_PARAMETER true

   # BAS_ENABLE
   add_parameter          BAS_ENABLE integer 0
   set_parameter_property BAS_ENABLE ALLOWED_RANGES {0:1}
   set_parameter_property BAS_ENABLE VISIBLE true
   set_parameter_property BAS_ENABLE HDL_PARAMETER true
   set_parameter_property BAS_ENABLE DESCRIPTION "Selects the Bursting slave in Example design"
}
 
 

 
proc add_ports {} {
   set bam_enable                [ get_parameter_value BAM_ENABLE ]
   set bas_enable                [ get_parameter_value BAS_ENABLE ]
   set map_bar                   [ get_parameter_value MAP_BAR ]
   set map_pf                    [ get_parameter_value MAP_PF ]
   set map_vf                    [ get_parameter_value MAP_VF ]
   set pfnum_width               [ get_parameter_value PFNUM_WIDTH ]
   set vfnum_width               [ get_parameter_value VFNUM_WIDTH ]
   set addr_width                [ get_parameter_value ADDR_WIDTH ]
   set data_width                [ get_parameter_value DATA_WIDTH ]
   set burst_width               [ get_parameter_value BURST_WIDTH ]
   set bam_addr_width            [ expr $addr_width + $pfnum_width + $vfnum_width + 4 ]
   set pio_addr_width            [ expr $addr_width + $pfnum_width + $vfnum_width + 1 ]
   set byte_width                [ expr $data_width/8 ]

   if {$bam_enable == 1} {
      if {$map_bar == 1 && $map_pf == 1 && $map_vf == 1} {
         set map_addr_width [ expr $addr_width + $pfnum_width + $vfnum_width + 4 ]
      } elseif {$map_bar == 1 && $map_pf == 1} {
         set map_addr_width [ expr $addr_width + $pfnum_width + 3 ]
      } elseif {$map_bar == 1} {
         set map_addr_width [ expr $addr_width + 3 ]
      } else {
         set map_addr_width [ expr $addr_width ]
      }
   } else {
      if {$map_bar == 1 && $map_pf == 1 && $map_vf == 1} {
         set map_addr_width [ expr $addr_width + $pfnum_width + $vfnum_width + 1 ]
      } elseif {$map_bar == 1 && $map_pf == 1} {
         set map_addr_width [ expr $addr_width + $pfnum_width ]
      } elseif {$map_bar == 1} {
         set map_addr_width [ expr $addr_width ]
      } else {
         set map_addr_width [ expr $addr_width ]
      }
   }
 
   add_interface clock clock end
   add_interface_port clock clk_i clk Input 1
 
 
   add_interface reset reset end
   add_interface_port reset reset_i reset Input 1
   set_interface_property reset associatedClock clock
   set_interface_property reset synchronousEdges DEASSERT
   
   if {$bam_enable == 1} {

      # connection point AVMM_BAM_Slave
      add_interface AVMM_BAM_Slave avalon slave
      set_interface_property AVMM_BAM_Slave addressGroup 0
      set_interface_property AVMM_BAM_Slave addressUnits SYMBOLS
      set_interface_property AVMM_BAM_Slave associatedClock clock
      set_interface_property AVMM_BAM_Slave associatedReset reset
      set_interface_property AVMM_BAM_Slave bitsPerSymbol 8  
      #set_interface_property AVMM_BAM_Slave explicitAddressSpan 65536
      set_interface_property AVMM_BAM_Slave maximumPendingReadTransactions 32
      set_interface_property AVMM_BAM_Slave maximumPendingWriteTransactions 0
      set_interface_property AVMM_BAM_Slave minimumResponseLatency 1
      set_interface_property AVMM_BAM_Slave waitrequestAllowance 8

      add_interface_port AVMM_BAM_Slave bam_read_i read Input 1
      add_interface_port AVMM_BAM_Slave bam_write_i write Input 1
      add_interface_port AVMM_BAM_Slave bam_address_i address Input $bam_addr_width
      add_interface_port AVMM_BAM_Slave bam_burstcount_i burstcount Input $burst_width
      add_interface_port AVMM_BAM_Slave bam_byteenable_i byteenable Input $byte_width
      add_interface_port AVMM_BAM_Slave bam_writedata_i writedata Input $data_width
      add_interface_port AVMM_BAM_Slave bam_waitrequest_o waitrequest Output 1
      add_interface_port AVMM_BAM_Slave bam_readdata_o readdata Output $data_width
      add_interface_port AVMM_BAM_Slave bam_readdatavalid_o readdatavalid Output 1
      add_interface_port AVMM_BAM_Slave bam_response_o response Output 2

      # connection point AVMM_BAM_Conduit
      add_interface AVMM_BAM_Conduit conduit start
      add_interface_port AVMM_BAM_Conduit bam_vfactive_o vfenable Output 1
      add_interface_port AVMM_BAM_Conduit bam_pfnum_o pfnum Output $pfnum_width
      add_interface_port AVMM_BAM_Conduit bam_vfnum_o vfnum Output $vfnum_width

      # connection point AVMM_BAM_Master
      add_interface AVMM_BAM_Master avalon master
      set_interface_property AVMM_BAM_Master addressGroup 1
      set_interface_property AVMM_BAM_Master addressUnits SYMBOLS
      set_interface_property AVMM_BAM_Master associatedClock clock
      set_interface_property AVMM_BAM_Master associatedReset reset
      set_interface_property AVMM_BAM_Master bitsPerSymbol 8  
      #set_interface_property AVMM_BAM_Master explicitAddressSpan 65536
      set_interface_property AVMM_BAM_Master maximumPendingReadTransactions 32
      set_interface_property AVMM_BAM_Master maximumPendingWriteTransactions 0
      set_interface_property AVMM_BAM_Master minimumResponseLatency 1
      set_interface_property AVMM_BAM_Master waitrequestAllowance 8

      add_interface_port AVMM_BAM_Master bam_read_o read Output 1
      add_interface_port AVMM_BAM_Master bam_write_o write Output 1
      add_interface_port AVMM_BAM_Master bam_address_o address Output $map_addr_width
      add_interface_port AVMM_BAM_Master bam_burstcount_o burstcount Output $burst_width
      add_interface_port AVMM_BAM_Master bam_byteenable_o byteenable Output $byte_width
      add_interface_port AVMM_BAM_Master bam_writedata_o writedata Output $data_width
      add_interface_port AVMM_BAM_Master bam_waitrequest_i waitrequest Input 1
      add_interface_port AVMM_BAM_Master bam_readdata_i readdata Input $data_width
      add_interface_port AVMM_BAM_Master bam_readdatavalid_i readdatavalid Input 1

   } else {

      # connection point AVMM_PIO_Slave
      add_interface AVMM_PIO_Slave avalon slave
      set_interface_property AVMM_PIO_Slave addressGroup 0
      set_interface_property AVMM_PIO_Slave addressUnits SYMBOLS
      set_interface_property AVMM_PIO_Slave associatedClock clock
      set_interface_property AVMM_PIO_Slave associatedReset reset
      set_interface_property AVMM_PIO_Slave bitsPerSymbol 8  
      #set_interface_property AVMM_PIO_Slave explicitAddressSpan 65536
      set_interface_property AVMM_PIO_Slave maximumPendingReadTransactions 1
      set_interface_property AVMM_PIO_Slave maximumPendingWriteTransactions 1
      set_interface_property AVMM_PIO_Slave minimumResponseLatency 1
      set_interface_property AVMM_PIO_Slave waitrequestAllowance 0

      add_interface_port AVMM_PIO_Slave pio_read_i read Input 1
      add_interface_port AVMM_PIO_Slave pio_write_i write Input 1
      add_interface_port AVMM_PIO_Slave pio_address_i address Input $pio_addr_width
      add_interface_port AVMM_PIO_Slave pio_burstcount_i burstcount Input $burst_width
      add_interface_port AVMM_PIO_Slave pio_byteenable_i byteenable Input $byte_width
      add_interface_port AVMM_PIO_Slave pio_writedata_i writedata Input $data_width
      add_interface_port AVMM_PIO_Slave pio_waitrequest_o waitrequest Output 1
      add_interface_port AVMM_PIO_Slave pio_readdata_o readdata Output $data_width
      add_interface_port AVMM_PIO_Slave pio_readdatavalid_o readdatavalid Output 1
      add_interface_port AVMM_PIO_Slave pio_response_o response Output 2
      add_interface_port AVMM_PIO_Slave pio_writeresponsevalid_o writeresponsevalid Output 1

      # connection point AVMM_PIO_Conduit
      add_interface AVMM_PIO_Conduit conduit start
      add_interface_port AVMM_PIO_Conduit pio_vfactive_o vfenable Output 1
      add_interface_port AVMM_PIO_Conduit pio_pfnum_o pfnum Output $pfnum_width
      add_interface_port AVMM_PIO_Conduit pio_vfnum_o vfnum Output $vfnum_width

      # connection point AVMM_PIO_Master
      add_interface AVMM_PIO_Master avalon master
      set_interface_property AVMM_PIO_Master addressGroup 1
      set_interface_property AVMM_PIO_Master addressUnits SYMBOLS
      set_interface_property AVMM_PIO_Master associatedClock clock
      set_interface_property AVMM_PIO_Master associatedReset reset
      set_interface_property AVMM_PIO_Master bitsPerSymbol 8  
      #set_interface_property AVMM_PIO_Master explicitAddressSpan 65536
      set_interface_property AVMM_PIO_Master maximumPendingReadTransactions 1
      set_interface_property AVMM_PIO_Master maximumPendingWriteTransactions 1
      set_interface_property AVMM_PIO_Master minimumResponseLatency 1
      set_interface_property AVMM_PIO_Master waitrequestAllowance 0

      add_interface_port AVMM_PIO_Master pio_read_o read Output 1
      add_interface_port AVMM_PIO_Master pio_write_o write Output 1
      add_interface_port AVMM_PIO_Master pio_address_o address Output $map_addr_width
      add_interface_port AVMM_PIO_Master pio_burstcount_o burstcount Output $burst_width
      add_interface_port AVMM_PIO_Master pio_byteenable_o byteenable Output $byte_width
      add_interface_port AVMM_PIO_Master pio_writedata_o writedata Output $data_width
      add_interface_port AVMM_PIO_Master pio_waitrequest_i waitrequest Input 1
      add_interface_port AVMM_PIO_Master pio_readdata_i readdata Input $data_width
      add_interface_port AVMM_PIO_Master pio_readdatavalid_i readdatavalid Input 1
      add_interface_port AVMM_PIO_Master pio_response_i response Input 2
      add_interface_port AVMM_PIO_Master pio_writeresponsevalid_i writeresponsevalid Input 1

   }

   if {$bas_enable == 1} {

      # connection point AVMM_BAS_Slave
      add_interface AVMM_BAS_Slave avalon slave
      set_interface_property AVMM_BAS_Slave addressGroup 2
      set_interface_property AVMM_BAS_Slave addressUnits SYMBOLS
      set_interface_property AVMM_BAS_Slave associatedClock clock
      set_interface_property AVMM_BAS_Slave associatedReset reset
      set_interface_property AVMM_BAS_Slave bitsPerSymbol 8  
      #set_interface_property AVMM_BAS_Slave explicitAddressSpan 65536
      set_interface_property AVMM_BAS_Slave maximumPendingReadTransactions 32
      set_interface_property AVMM_BAS_Slave maximumPendingWriteTransactions 0
      set_interface_property AVMM_BAS_Slave minimumResponseLatency 1
      set_interface_property AVMM_BAS_Slave waitrequestAllowance 8

      add_interface_port AVMM_BAS_Slave bas_read_i read Input 1
      add_interface_port AVMM_BAS_Slave bas_write_i write Input 1
      add_interface_port AVMM_BAS_Slave bas_address_i address Input 64
      add_interface_port AVMM_BAS_Slave bas_burstcount_i burstcount Input $burst_width
      add_interface_port AVMM_BAS_Slave bas_byteenable_i byteenable Input $byte_width
      add_interface_port AVMM_BAS_Slave bas_writedata_i writedata Input $data_width
      add_interface_port AVMM_BAS_Slave bas_waitrequest_o waitrequest Output 1
      add_interface_port AVMM_BAS_Slave bas_readdata_o readdata Output $data_width
      add_interface_port AVMM_BAS_Slave bas_readdatavalid_o readdatavalid Output 1
      add_interface_port AVMM_BAS_Slave bas_response_o response Output 2

      # connection point AVMM_BAS_Conduit
      add_interface AVMM_BAS_Conduit conduit start
      add_interface_port AVMM_BAS_Conduit bas_vfactive_o vfenable Output 1
      add_interface_port AVMM_BAS_Conduit bas_pfnum_o pfnum Output 3
      add_interface_port AVMM_BAS_Conduit bas_vfnum_o vfnum Output 11

      # connection point AVMM_BAS_Master
      add_interface AVMM_BAS_Master avalon master
      set_interface_property AVMM_BAS_Master addressGroup 3
      set_interface_property AVMM_BAS_Master addressUnits SYMBOLS
      set_interface_property AVMM_BAS_Master associatedClock clock
      set_interface_property AVMM_BAS_Master associatedReset reset
      set_interface_property AVMM_BAS_Master bitsPerSymbol 8  
      #set_interface_property AVMM_BAS_Master explicitAddressSpan 65536
      set_interface_property AVMM_BAS_Master maximumPendingReadTransactions 32
      set_interface_property AVMM_BAS_Master maximumPendingWriteTransactions 0
      set_interface_property AVMM_BAS_Master minimumResponseLatency 1
      set_interface_property AVMM_BAS_Master waitrequestAllowance 8

      add_interface_port AVMM_BAS_Master bas_read_o read Output 1
      add_interface_port AVMM_BAS_Master bas_write_o write Output 1
      add_interface_port AVMM_BAS_Master bas_address_o address Output 64
      add_interface_port AVMM_BAS_Master bas_burstcount_o burstcount Output $burst_width
      add_interface_port AVMM_BAS_Master bas_byteenable_o byteenable Output $byte_width
      add_interface_port AVMM_BAS_Master bas_writedata_o writedata Output $data_width
      add_interface_port AVMM_BAS_Master bas_waitrequest_i waitrequest Input 1
      add_interface_port AVMM_BAS_Master bas_readdata_i readdata Input $data_width
      add_interface_port AVMM_BAS_Master bas_readdatavalid_i readdatavalid Input 1

   }
}
 
proc elaboration_callback {} {
  
 
   # Port updates
   add_ports
}
 
 
add_parameters_ui_system_settings
