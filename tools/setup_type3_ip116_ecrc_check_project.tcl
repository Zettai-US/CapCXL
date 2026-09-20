load_package project

set project ia780i_type3_ip116_ecrc_check_active
set revision ia780i_type3_ip116_ecrc_check_active_bbrev1
set baseline_revision ia780i_type3_mem_bbrev1.qsf
set old_qip /root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice/cxl_t3_2slice_noipmeta.qip
set source_dir [file dirname $old_qip]
set candidate_dir diagnostics/internal_cfg_ip_ecrc_check_active_20260920/cxl_t3_2slice
set new_qip ${candidate_dir}/cxl_t3_2slice.qip
set patch_tool tools/enable_generated_pf0_ecrc_checker.py

if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite existing active ECRC-check candidate project"
}
if {![file isfile $baseline_revision] || ![file isdirectory $source_dir]} {
    error "missing baseline revision or installed CXL IP generated tree"
}
if {![file isfile $patch_tool]} {
    error "missing generated-tree ECRC metadata patch tool"
}

if {![file exists $candidate_dir]} {
    file mkdir [file dirname $candidate_dir]
    file copy $source_dir $candidate_dir
}
if {[catch {exec python3 $patch_tool $candidate_dir} patch_output]} {
    error "failed to enable the generated PF0 ECRC checker contract: $patch_output"
}
if {![file isfile $new_qip]} {
    error "patched candidate QIP was not generated"
}

project_new $project -revision $revision
source $baseline_revision

set_global_assignment -remove -name QIP_FILE $old_qip
set_global_assignment -name QIP_FILE $new_qip
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_type3_ip116_ecrc_check_active
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
set_global_assignment -name SEED 5

export_assignments
project_close
