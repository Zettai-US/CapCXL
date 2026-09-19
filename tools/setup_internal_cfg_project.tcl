load_package project
set capcxl_project ia780i_internal_cfg
set capcxl_revision ia780i_internal_cfg_bbrev1
if {[file exists "${capcxl_project}.qpf"] || [file exists "${capcxl_revision}.qsf"]} {
    error "Refusing to overwrite internal configuration project"
}
project_new $capcxl_project -revision $capcxl_revision
source ia780i_standard_cfg_bbrev1.qsf
set_global_assignment -remove -name USE_SIGNALTAP_FILE diagnostics/standard_cfg.stp
set_global_assignment -remove -name SIGNALTAP_FILE diagnostics/standard_cfg.stp
set_global_assignment -name USE_SIGNALTAP_FILE diagnostics/internal_cfg_v2.stp
set_global_assignment -name SIGNALTAP_FILE diagnostics/internal_cfg_v2.stp
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_internal_cfg
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
export_assignments
project_close
