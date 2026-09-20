load_package project

set project ia780i_type3_ip116_ecrc_strip
set revision ia780i_type3_ip116_ecrc_strip_bbrev1
set baseline_revision ia780i_type3_mem_bbrev1.qsf
set old_qip /root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice/cxl_t3_2slice_noipmeta.qip
set new_qip diagnostics/internal_cfg_ip_ecrc_strip_20260920/cxl_t3_2slice/cxl_t3_2slice.qip

if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite existing ECRC-strip candidate project"
}
if {![file isfile $baseline_revision] || ![file isfile $new_qip]} {
    error "missing baseline revision or ECRC-strip candidate CXL IP"
}

project_new $project -revision $revision
source $baseline_revision

set_global_assignment -remove -name QIP_FILE $old_qip
set_global_assignment -name QIP_FILE $new_qip
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_type3_ip116_ecrc_strip
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8

export_assignments
project_close
