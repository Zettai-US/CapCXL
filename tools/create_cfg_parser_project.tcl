load_package project
set project ia780i_parser_cfg
set revision ia780i_parser_cfg_bbrev1
set stp diagnostics/native_cfg_parser_v7.stp
set output output_files_parser_cfg
if {[llength $quartus(args)] == 4} {
    lassign $quartus(args) project revision stp output
} elseif {[llength $quartus(args)] != 0} {
    error "usage: ?project revision diagnostic.stp output-directory?"
}
if {![file isfile $stp] || ![file isfile [file rootname $stp].manifest.json]} {
    error "missing diagnostic STP or manifest"
}
if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite existing parser project"
}
project_new $project -revision $revision
source ia780i_native_cfg_bbrev1.qsf
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY $output
remove_all_global_assignments -name USE_SIGNALTAP_FILE
remove_all_global_assignments -name SIGNALTAP_FILE
set_global_assignment -name USE_SIGNALTAP_FILE $stp
set_global_assignment -name SIGNALTAP_FILE $stp
export_assignments
project_close
