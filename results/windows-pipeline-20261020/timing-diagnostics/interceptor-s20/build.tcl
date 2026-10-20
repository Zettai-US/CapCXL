package require ::quartus::project
package require ::quartus::flow

if {[llength $quartus(args)] != 5} {
    error "Expected: source_dir device seed period_ns jobs"
}
lassign $quartus(args) source_dir device seed period jobs
set project capcxl_sat_timing
project_new $project -overwrite
set_global_assignment -name FAMILY "Agilex 7"
set_global_assignment -name DEVICE $device
set top capcxl_sat_timing_top
set sources {capcxl_pkg.sv capcxl_reset_sync.sv capcxl_access_control.sv capcxl_sat_timing_top.sv}
if {[file exists [file join $source_dir capcxl_interceptor_timing_top.sv]]} {
    set top capcxl_interceptor_timing_top
    set sources {capcxl_pkg.sv capcxl_reset_sync.sv capcxl_access_control.sv capcxl_cheri_check.sv capcxl_sat_interceptor.sv capcxl_interceptor_timing_top.sv}
}
set_global_assignment -name TOP_LEVEL_ENTITY $top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name SEED $seed
set_global_assignment -name NUM_PARALLEL_PROCESSORS $jobs
set_global_assignment -name MIN_CORE_JUNCTION_TEMP 0
set_global_assignment -name MAX_CORE_JUNCTION_TEMP 100
foreach source $sources {
    set_global_assignment -name SYSTEMVERILOG_FILE [file join $source_dir $source]
}
# Virtual data pins avoid consuming a board pinout. Clock remains a real clock.
set_instance_assignment -name VIRTUAL_PIN ON -to {*}
set_instance_assignment -name VIRTUAL_PIN OFF -to clk
set sdc [open core.sdc w]
puts $sdc "create_clock -name core_clk -period $period \[get_ports clk\]"
puts $sdc {derive_clock_uncertainty}
puts $sdc {# Only the exterior of the registered shell is excluded.}
puts $sdc {set_false_path -from [remove_from_collection [all_inputs] [get_ports clk]]}
puts $sdc {set_false_path -to [all_outputs]}
close $sdc
set_global_assignment -name SDC_FILE core.sdc
export_assignments
execute_module -tool syn
execute_module -tool fit
project_close
puts "CAPCXL_FIT_COMPLETE"
