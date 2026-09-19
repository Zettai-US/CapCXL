load_package project
set project ia780i_parser_cfg
set revision ia780i_parser_cfg_bbrev1
if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite existing parser project"
}
project_new $project -revision $revision
source ia780i_native_cfg_bbrev1.qsf
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_parser_cfg
remove_all_global_assignments -name USE_SIGNALTAP_FILE
remove_all_global_assignments -name SIGNALTAP_FILE
set_global_assignment -name USE_SIGNALTAP_FILE diagnostics/native_cfg_parser_v5.stp
set_global_assignment -name SIGNALTAP_FILE diagnostics/native_cfg_parser_v5.stp
export_assignments
project_close
