load_package project
set project ia780i_type3_cfgtrace
set revision ia780i_type3_cfgtrace_bbrev1
project_new $project -revision $revision -overwrite
source ia780i_type3_trace_bbrev1.qsf
# Do not flatten QIP assignments: their entity/library bindings carry IP SDCs.
set_global_assignment -remove -name SYSTEMVERILOG_FILE rtl/capcxl_g5x8x2_top.sv
set_global_assignment -name TOP_LEVEL_ENTITY ia780i_golden_top
set_global_assignment -name SYSTEMVERILOG_FILE rtl/capcxl_g5x8x2_top_cfgtrace.sv
set_global_assignment -name SYSTEMVERILOG_FILE rtl/capcxl_avmm_trace_detail.sv
set_global_assignment -name SDC_FILE constraints/capcxl_cfg_completion.sdc
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_type3_cfgtrace
set_global_assignment -name ENABLE_SIGNALTAP ON
set_global_assignment -name USE_SIGNALTAP_FILE diagnostics/cfg_completion.stp
set_global_assignment -name SIGNALTAP_FILE diagnostics/cfg_completion.stp
export_assignments
project_close
