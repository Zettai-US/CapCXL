load_package project
set capcxl_project ia780i_standard_cfg
set capcxl_revision ia780i_standard_cfg_bbrev1
if {[file exists "${capcxl_project}.qpf"] || [file exists "${capcxl_revision}.qsf"]} {
    error "Refusing to overwrite standard configuration project"
}
project_new $capcxl_project -revision $capcxl_revision
source ia780i_type3_cfgtrace_bbrev1.qsf
set_global_assignment -remove -name SDC_FILE constraints/capcxl_cfg_completion.sdc
set_global_assignment -name SDC_FILE constraints/capcxl_standard_cfg.sdc
set_global_assignment -remove -name USE_SIGNALTAP_FILE diagnostics/cfg_completion.stp
set_global_assignment -remove -name SIGNALTAP_FILE diagnostics/cfg_completion.stp
set_global_assignment -name USE_SIGNALTAP_FILE diagnostics/standard_cfg.stp
set_global_assignment -name SIGNALTAP_FILE diagnostics/standard_cfg.stp
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_standard_cfg
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
export_assignments
project_close
