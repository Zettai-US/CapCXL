package require ::quartus::project
package require ::quartus::sta
package require ::quartus::report
if {[llength $quartus(args)] != 3} {error "Expected: build_directory project revision"}
lassign $quartus(args) directory project revision
cd [file normalize $directory]
file mkdir key_cdc_audit
file copy -force [info script] key_cdc_audit/report_script.tcl
project_open -revision $revision $project
create_timing_netlist
read_sdc
update_timing_netlist
if {![info exists capcxl_key_source]} {
    set capcxl_key_source [get_registers -nowarn {*u_spdm_key_cdc|key_hold_q[*]}]
    set capcxl_key_destination [get_registers -nowarn {*u_spdm_key_cdc|dst_key[*]}]
}
set output [open key_cdc_audit/nodes.tsv w]
puts $output "role\tnode"
foreach {role pattern} {source {*u_spdm_key_cdc|key_hold_q[*]} destination {*u_spdm_key_cdc|dst_key[*]} request_sync {*u_spdm_key_cdc|request_sync_q[*]} acknowledge_sync {*u_spdm_key_cdc|acknowledge_sync_q[*]}} {
    foreach_in_collection node [get_registers -nowarn $pattern] {
        puts $output "$role\t[get_node_info -name $node]"
    }
}
close $output
set focus [get_registers -nowarn {*u_spdm_key_cdc|*}]
puts "CAPCXL_SPDM_CDC_FOCUS: [get_collection_size $focus] registers"
flush stdout
# Full per-topology statistics for every CEU register can take much longer
# than native rule checks. Keep detailed topology reporting on the mailbox;
# the native-rule report below covers the CEU and the board with a 20000-row
# limit per rule (the recorded totals must be checked for truncation).
if {[get_collection_size $focus]} {
    report_asynch_cdc -to $focus -detail full -nentries 100000 -file key_cdc_audit/mailbox_cdc.rpt
}
puts CAPCXL_SPDM_CDC_TOPOLOGY_COMPLETE
flush stdout
set output [open key_cdc_audit/data_delay.tsv w]
puts $output "corner\tfrom\tto\tslack_ns\tdata_delay_ns"
foreach_in_collection condition [get_available_operating_conditions] {
    set corner [get_operating_conditions_info $condition -name]
    puts "CAPCXL_SPDM_CDC_CORNER: $corner"
    flush stdout
    set_operating_conditions $condition
    update_timing_netlist
    if {![get_operating_conditions_info $condition -is_hold_only] &&
        [get_collection_size $capcxl_key_source] && [get_collection_size $capcxl_key_destination]} {
        foreach_in_collection path [get_timing_paths -setup -data_delay -from $capcxl_key_source -to $capcxl_key_destination -npaths 0 -pairs_only] {
            puts $output [join [list $corner [get_node_info -name [get_path_info $path -from]] [get_node_info -name [get_path_info $path -to]] [get_path_info $path -slack] [get_path_info $path -data_delay]] "\t"]
        }
    }
    # npaths applies to each set_max_skew assignment, so this includes the
    # mailbox constraint as well as every generated-IP skew constraint.
    report_max_skew -npaths 1 -detail full_path -file key_cdc_audit/${corner}_max_skew.rpt
}
close $output
load_package drc
set rule_result [::drc::run_checks -executable timing_signoff -enable_rules {{CDC-50001 {max_violations 20000}} {CDC-50002 {max_violations 20000}} {CDC-50003 {max_violations 20000}} {CDC-50004 {max_violations 20000}} {CDC-50005 {max_violations 20000}} {CDC-50006 {max_violations 20000}} {CDC-50007 {max_violations 20000}} {CDC-50011 {max_violations 20000}} {CDC-50012 {max_violations 20000}} {RES-50001 {max_violations 20000}} {RES-50002 {max_violations 20000}} {RES-50003 {max_violations 20000}} {RES-50004 {max_violations 20000}}} -folder_path [::drc::get_da_report_folder -name {CapCXL Native CDC}] -output_file key_cdc_audit/native_rules.rpt]
if {$rule_result eq "" || ![file exists key_cdc_audit/native_rules.rpt]} {error "Native CDC rule execution failed"}
project_close
puts CAPCXL_SPDM_CDC_AUDIT_COMPLETE
