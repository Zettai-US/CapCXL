package require ::quartus::project
package require ::quartus::flow

if {[llength $quartus(args)] != 4} {error "Expected: directory stage seed jobs"}
lassign $quartus(args) directory stage seed jobs
if {$stage ni {syn fit sta}} {error "Invalid build stage"}
foreach value [list $seed $jobs] {
    if {![string is integer -strict $value] || $value < 1} {error "Seed/jobs must be positive integers"}
}
cd [file normalize $directory]
project_open -revision ia780i_golden_top_bbrev1 ia780i_golden_top
if {$stage eq "syn"} {
    set_global_assignment -name SEED $seed
    set_global_assignment -name NUM_PARALLEL_PROCESSORS $jobs
    export_assignments
} elseif {[get_global_assignment -name SEED] != $seed ||
          [get_global_assignment -name NUM_PARALLEL_PROCESSORS] != $jobs} {
    error "Build settings differ from the requested seed/jobs"
}
if {$stage eq "fit"} {
    puts [exec python3 check_backend.py --build-dir [pwd]]
}
execute_module -tool $stage
project_close
puts "CAPCXL_STAGE_COMPLETE $stage seed=$seed jobs=$jobs"
