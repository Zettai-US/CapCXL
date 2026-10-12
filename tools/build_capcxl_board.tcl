package require ::quartus::project
package require ::quartus::flow

if {[llength $quartus(args)] != 2} {error "Expected: seed jobs"}
lassign $quartus(args) seed jobs
project_open -revision ia780i_golden_top_bbrev1 ia780i_golden_top
set_global_assignment -name SEED $seed
set_global_assignment -name NUM_PARALLEL_PROCESSORS $jobs
export_assignments
execute_module -tool syn
puts [exec python3 check_backend.py --build-dir [pwd]]
execute_module -tool fit
execute_module -tool sta
project_close
puts "CAPCXL_BOARD_FIT_COMPLETE"
