load_package project

set project ia780i_type3_ip116_aer_ecrc_ast_diag
set revision ia780i_type3_ip116_aer_ecrc_ast_diag_bbrev1
set baseline_revision ia780i_type3_mem_bbrev1.qsf
set old_qip /root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice/cxl_t3_2slice_noipmeta.qip
set regenerated_baseline diagnostics/internal_cfg_ip_regen_20260918/cxl_t3_2slice
set candidate_root diagnostics/internal_cfg_ip_aer_ecrc_active_20260920
set candidate_dir ${candidate_root}/cxl_t3_2slice
set new_qip ${candidate_dir}/cxl_t3_2slice.qip
set patch_tool tools/enable_generated_pf0_ecrc_checker.py

if {[file exists ${project}.qpf] || [file exists ${revision}.qsf]} {
    error "refusing to overwrite existing PF0 AER/ECRC candidate project"
}
if {![file isfile $baseline_revision] || ![file isdirectory $regenerated_baseline]} {
    error "missing baseline revision or attested 1.16.0 regenerated CXL IP tree"
}
if {![file isfile $patch_tool]} {
    error "missing generated-tree patch tool"
}
if {![info exists ::env(CAPCXL_ALLOW_AST_ONLY_DIAGNOSTIC)] ||
    $::env(CAPCXL_ALLOW_AST_ONLY_DIAGNOSTIC) ne "1"} {
    error "retired as a repair path: this project changes only AST metadata while Full TLP Bypass configuration writes remain in encrypted soft CXL.io; set CAPCXL_ALLOW_AST_ONLY_DIAGNOSTIC=1 only to reproduce the diagnostic"
}

if {![file exists $candidate_root]} {
    file mkdir $candidate_root
    file copy $regenerated_baseline $candidate_dir
} elseif {![file isdirectory $candidate_dir]} {
    error "candidate root exists without the expected generated CXL IP tree"
}
if {[catch {exec python3 $patch_tool --acknowledge-ast-only --baseline-generated-dir $regenerated_baseline $candidate_dir 2>@1} patch_output]} {
    error "failed to create the AST-only PF0 AER/ECRC diagnostic: $patch_output"
}
if {[catch {exec python3 $patch_tool --check --baseline-generated-dir $regenerated_baseline $candidate_dir 2>@1} check_output]} {
    error "generated AST-only PF0 AER/ECRC diagnostic is not idempotent: $check_output"
}
if {![file isfile $new_qip]} {
    error "patched candidate QIP was not generated"
}

project_new $project -revision $revision
source $baseline_revision

set_global_assignment -remove -name QIP_FILE $old_qip
set_global_assignment -name QIP_FILE $new_qip
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files_type3_ip116_aer_ecrc_ast_diag
set_global_assignment -name NUM_PARALLEL_PROCESSORS 8
set_global_assignment -name SEED 5

export_assignments
project_close
