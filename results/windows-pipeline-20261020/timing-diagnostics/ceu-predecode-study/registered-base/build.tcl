package require ::quartus::project
package require ::quartus::flow
project_new ceu_read_timing -overwrite
set_global_assignment -name FAMILY "Agilex 7"
set_global_assignment -name DEVICE AGIB023R18A1E2VR0
set_global_assignment -name TOP_LEVEL_ENTITY ceu_read_timing
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS 1
set_global_assignment -name SEED 16
set_global_assignment -name MIN_CORE_JUNCTION_TEMP 0
set_global_assignment -name MAX_CORE_JUNCTION_TEMP 100
foreach source {capcxl_pkg.sv capability_extension_unit.sv ceu_read_timing.sv} {
 set_global_assignment -name SYSTEMVERILOG_FILE $source
}
set_instance_assignment -name VIRTUAL_PIN ON -to {*}
set_instance_assignment -name VIRTUAL_PIN OFF -to clk
set_global_assignment -name SDC_FILE core.sdc
export_assignments
execute_module -tool syn
execute_module -tool fit
project_close
