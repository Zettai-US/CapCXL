load_package project
set project ia780i_native_cfg
set revision ia780i_native_cfg_bbrev1
if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite native configuration project"
}
set original /root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice/cxl_t3_2slice_noipmeta.qip
project_new $project -revision $revision
source ia780i_internal_cfg_bbrev1.qsf
set_global_assignment -remove -name USE_SIGNALTAP_FILE diagnostics/internal_cfg_v2.stp
set_global_assignment -remove -name SIGNALTAP_FILE diagnostics/internal_cfg_v2.stp
set_global_assignment -name USE_SIGNALTAP_FILE diagnostics/native_cfg_packets_v2.stp
set_global_assignment -name SIGNALTAP_FILE diagnostics/native_cfg_packets_v2.stp
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_native_cfg
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
# Flatten only this QIP, retaining every original dependency and parameter.
set_global_assignment -remove -name QIP_FILE $original
set ::quartus(qip_path) [file dirname $original]
source $original
set original_wrapper [file join [file dirname $original] intel_rtile_cxl_ast_2331/synth/cxl_t3_2slice_intel_rtile_cxl_ast_2331_jq7ycoq.sv]
set_global_assignment -remove -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE $original_wrapper
set_global_assignment -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE diagnostics/rtile_cxl_ast_native_trace.sv
set_global_assignment -library intel_rtile_cxl_ast_2331 -name SYSTEMVERILOG_FILE rtl/capcxl_native_tx_observer.sv
set_global_assignment -name SEARCH_PATH [file dirname $original_wrapper]
export_assignments
project_close
