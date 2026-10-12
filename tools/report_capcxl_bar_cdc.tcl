package require ::quartus::project
package require ::quartus::sta
package require ::quartus::report
if {[llength $quartus(args)] != 3} {error "Expected: build_directory project revision"}
lassign $quartus(args) directory project revision
cd [file normalize $directory]
file mkdir bar_cdc_audit
file copy -force [info script] bar_cdc_audit/report_script.tcl
project_open -revision $revision $project
create_timing_netlist
read_sdc
update_timing_netlist
if {![info exists capcxl_bar_cdc_pairs] || [llength $capcxl_bar_cdc_pairs] != 16} {
    error "Expected all sixteen explicit BAR CDC constraints"
}
set nodes [open bar_cdc_audit/nodes.tsv w]
puts $nodes "bar\trole\tnode"
foreach bar $capcxl_bar_cdc_ids pair $capcxl_bar_cdc_pairs {
    foreach role {source first_stage second_stage} collection $pair {
        foreach_in_collection node $collection {
            puts $nodes "$bar\t$role\t[get_node_info -name $node]"
        }
    }
}
close $nodes
set focus [get_registers -nowarn {*cxl_io_rx_avst_parser_inst*|pf1_bar*_valid_sync*}]
report_asynch_cdc -to $focus -detail full -nentries 100000 -file bar_cdc_audit/topology.rpt
set stage_output [open bar_cdc_audit/stages.tsv w]
puts $stage_output "corner\tfrom\tto\tslack_ns"
set output [open bar_cdc_audit/data_delay.tsv w]
puts $output "corner\tfrom\tto\tslack_ns\tdata_delay_ns"
foreach_in_collection condition [get_available_operating_conditions] {
    if {[get_operating_conditions_info $condition -is_hold_only]} {continue}
    set corner [get_operating_conditions_info $condition -name]
    set_operating_conditions $condition
    update_timing_netlist
    foreach pair $capcxl_bar_cdc_pairs {
        lassign $pair src dst next_stage
        foreach_in_collection path [get_timing_paths -setup -from $dst -to $next_stage -npaths 0 -pairs_only] {
            puts $stage_output [join [list $corner [get_node_info -name [get_path_info $path -from]] [get_node_info -name [get_path_info $path -to]] [get_path_info $path -slack]] "\t"]
        }
        foreach_in_collection path [get_timing_paths -setup -data_delay -from $src -to $dst -npaths 0 -pairs_only] {
            puts $output [join [list $corner [get_node_info -name [get_path_info $path -from]] [get_node_info -name [get_path_info $path -to]] [get_path_info $path -slack] [get_path_info $path -data_delay]] "\t"]
        }
    }
}
close $output
close $stage_output
load_package drc
set result [::drc::run_checks -executable timing_signoff -enable_rules {{CDC-50004 {max_violations 20000}} {CDC-50102 {max_violations 20000}}} -folder_path [::drc::get_da_report_folder -name {CapCXL BAR CDC}] -output_file bar_cdc_audit/native_rules.rpt]
if {$result eq "" || ![file exists bar_cdc_audit/native_rules.rpt]} {error "BAR CDC rule execution failed"}
project_close
puts CAPCXL_BAR_CDC_AUDIT_COMPLETE
