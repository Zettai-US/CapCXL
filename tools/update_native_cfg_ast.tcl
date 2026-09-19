load_package project
project_open ia780i_native_cfg -revision ia780i_native_cfg_bbrev1
set root /root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice
set_global_assignment -remove -library intel_rtile_cxl_top_1150 -name VERILOG_FILE diagnostics/rtile_cxl_ip_native_trace.v
set_global_assignment -remove -library intel_rtile_cxl_top_1150 -name SYSTEMVERILOG_FILE rtl/capcxl_native_tx_observer.sv
set_global_assignment -library intel_rtile_cxl_top_1150 -name VERILOG_FILE [file join $root intel_rtile_cxl_top_1150/synth/rtile_cxl_ip.v]
set original [file join $root intel_rtile_cxl_ast_2331/synth/cxl_t3_2slice_intel_rtile_cxl_ast_2331_jq7ycoq.sv]
set_global_assignment -remove -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE $original
set_global_assignment -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE diagnostics/rtile_cxl_ast_native_trace.sv
set_global_assignment -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE rtl/capcxl_native_tx_observer.sv
set_global_assignment -name SEARCH_PATH [file dirname $original]
export_assignments
project_close
