load_package project
set capcxl_project ia780i_bar_scratch
set capcxl_revision ia780i_bar_scratch_bbrev1
if {[file exists "${capcxl_project}.qpf"] || [file exists "${capcxl_revision}.qsf"]} {
    error "Refusing to overwrite scratch project"
}
project_new $capcxl_project -revision $capcxl_revision
source ia780i_standard_cfg_bbrev1.qsf
set_global_assignment -name VERILOG_MACRO "CAPCXL_BAR_SCRATCH=1"
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_bar_scratch
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
export_assignments
project_close
