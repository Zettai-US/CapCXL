package require ::quartus::project
package require ::quartus::sta
package require ::quartus::report
package require ::quartus::device

proc path_clock_name {path side} {
    set id [get_path_info $path -${side}_clock]
    if {$id eq ""} {return "<none>"}
    return [get_clock_info $id -name]
}

if {[llength $quartus(args)] != 1} {error "Expected: fitted_board_directory"}
set directory [file normalize [lindex $quartus(args) 0]]
cd $directory
file mkdir timing_audit
file copy -force [info script] timing_audit/report_script.tcl
project_open -revision ia780i_golden_top_bbrev1 ia780i_golden_top
set board_device [get_global_assignment -name DEVICE]
set output [open timing_audit/device_model.tsv w]
puts $output "device\tfinal_timing_model"
puts $output "$board_device\t[test_part_trait_of $board_device -trait FINAL_TIMING_MODEL]"
close $output
load_report
set output [open timing_audit/signoff.tsv w]
foreach panel [get_report_panel_names] {
    if {![string match {*Design Closure Summary} $panel]} {continue}
    set id [get_report_panel_id $panel]
    for {set row 0} {$row < [get_number_of_rows -id $id]} {incr row} {
        puts $output [join [linsert [get_report_panel_row -id $id -row $row] 0 $panel] "\t"]
    }
}
close $output
set output [open timing_audit/resources.tsv w]
foreach panel [get_report_panel_names] {
    if {![string match {*Fitter*Resource*} $panel] &&
        ![string match {*Fitter*Summary} $panel]} {continue}
    set id [get_report_panel_id $panel]
    if {[catch {get_number_of_rows -id $id} rows]} {continue}
    for {set row 0} {$row < $rows} {incr row} {
        puts $output [join [linsert [get_report_panel_row -id $id -row $row] 0 $panel] "\t"]
    }
}
close $output
create_timing_netlist
read_sdc
update_timing_netlist
# Record the endpoints selected by the SDC itself, rather than reconstructing
# the wildcard after the run. Older snapshots without this exception leave the
# table empty and retain their normal recovery/removal failures.
set output [open timing_audit/response_reset_sync_pins.tsv w]
puts $output "pin"
if {[info exists capcxl_rspfifo_reset_sync_aclr_pins]} {
    foreach_in_collection pin $capcxl_rspfifo_reset_sync_aclr_pins {
        puts $output [get_node_info -name $pin]
    }
}
close $output
if {[info exists capcxl_key_source]} {
    set output [open timing_audit/spdm_key_cdc_nodes.tsv w]
    puts $output "role\tnode"
    foreach {role variable} {source capcxl_key_source destination capcxl_key_destination reset_sync_pin capcxl_key_reset_sync_pins} {
        foreach_in_collection node [set $variable] {
            puts $output "$role\t[get_node_info -name $node]"
        }
    }
    close $output
    if {[get_collection_size $capcxl_key_source] != 6 || [get_collection_size $capcxl_key_destination] != 6} {
        error "SPDM key mailbox payload constraints must match all six source and destination bits"
    }
}
set qsf_input [open ia780i_golden_top_bbrev1.qsf r]
set native_memory [regexp {CAPCXL_NATIVE_MEMORY=1} [read $qsf_input]]
close $qsf_input
proc record_sat_entries {slice required filename} {
    set entries [dict create]
    foreach_in_collection reg [get_registers -nowarn [list "*u_p${slice}_interceptor|u_sat|sat_valid*"]] {
        set name [get_node_info -name $reg]
        if {[regexp {\|sat_valid\[([0-9]+)\]} $name unused index]} {dict incr entries $index}
    }
    puts "CAPCXL_BOARD_SAT_ENTRIES slice=$slice entries=[dict size $entries] required=$required"
    for {set index 0} {$index < $required} {incr index} {
        if {![dict exists $entries $index]} {error "Missing slice $slice SAT entry $index"}
    }
    set output [open $filename w]
    puts $output "index\tregister_copies"
    foreach index [lsort -integer [dict keys $entries]] {puts $output "$index\t[dict get $entries $index]"}
    close $output
}
record_sat_entries 1 [expr {$native_memory ? 256 : 128}] timing_audit/retained_entries.tsv
if {$native_memory} {record_sat_entries 0 256 timing_audit/retained_entries_p0.tsv}

set timing [open timing_audit/timing.tsv w]
puts $timing "corner\tcheck\tslack_ns\tfrom\tto\thas_violation"
set failures [open timing_audit/violating_pairs.tsv w]
puts $failures "corner\tcheck\tslack_ns\tfrom\tto\tfrom_clock\tto_clock\tdata_delay_ns\tlogic_levels\tclock_skew_ns"
set counts [open timing_audit/violation_counts.tsv w]
puts $counts "corner\tcheck\tstart_end_pairs\tendpoints"
set reset_release [get_registers -nowarn {*u_capcxl_reset_sync*sync_ff[2]* *u_capcxl_reset_sync*release_q*}]
puts "CAPCXL_BOARD_RESET_RELEASE_REGS [get_collection_size $reset_release]"
if {[get_collection_size $reset_release] == 0} {error "CapCXL reset release register was not found"}
set corners [open timing_audit/corners.tsv w]
puts $corners "corner\thold_only"
set reset_timing [open timing_audit/reset_exception_timing.tsv w]
puts $reset_timing "corner\tcheck\tslack_ns\tfrom\tto"
set reset_failures [open timing_audit/reset_exception_paths.tsv w]
puts $reset_failures "corner\tcheck\tslack_ns\tfrom\tto"
foreach_in_collection condition [get_available_operating_conditions] {
    set corner [get_operating_conditions_info $condition -name]
    puts $corners "$corner\t[get_operating_conditions_info $condition -is_hold_only]"
    set_operating_conditions $condition
    update_timing_netlist
    foreach kind {setup hold recovery removal} {
        if {[get_operating_conditions_info $condition -is_hold_only] &&
            ($kind eq "setup" || $kind eq "recovery")} {continue}
        # Enumerate every violating start/end pair. Reconvergent routes for a
        # pair are represented by its worst path, with no pair/endpoint cap.
        set paths [get_timing_paths -$kind -npaths 0 -pairs_only -less_than_slack 0]
        set count [get_collection_size $paths]
        set endpoints [dict create]
        foreach_in_collection path $paths {
            set from [get_node_info -name [get_path_info $path -from]]
            set to [get_node_info -name [get_path_info $path -to]]
            dict set endpoints $to 1
            puts $failures [join [list $corner $kind [get_path_info $path -slack] $from $to \
                [path_clock_name $path from] [path_clock_name $path to] \
                [get_path_info $path -data_delay] [get_path_info $path -num_logic_levels] \
                [get_path_info $path -clock_skew]] "\t"]
        }
        puts $counts "$corner\t$kind\t$count\t[dict size $endpoints]"
        foreach_in_collection path [get_timing_paths -$kind -npaths 1] {
            puts $timing [join [list $corner $kind [get_path_info $path -slack] \
                [get_node_info -name [get_path_info $path -from]] \
                [get_node_info -name [get_path_info $path -to]] [expr {$count > 0}]] "\t"]
        }
        report_timing -$kind -npaths 30 -detail full_path \
            -file "timing_audit/${corner}_${kind}.rpt"
        puts "CAPCXL_BOARD_VIOLATIONS $corner $kind $count"
        flush $timing
        flush $failures
        flush $counts
    }
    report_min_pulse_width -type all -nworst 1 -detail summary \
        -file "timing_audit/${corner}_pulse.rpt" -panel_name "CapCXL Pulse $corner"
    if {![get_operating_conditions_info $condition -is_hold_only]} {
        report_clock_fmax_summary -file "timing_audit/${corner}_fmax.rpt"
    }
    # Independently audit any excluded path from the synchronously released
    # CapCXL reset. -false_path evaluates paths as if their cuts were absent;
    # it does not change the fitted constraints or the normal results.
    if {[get_collection_size $reset_release] > 0} {
        foreach kind {recovery removal} {
            if {$kind eq "recovery" && [get_operating_conditions_info $condition -is_hold_only]} {continue}
            foreach_in_collection path [get_timing_paths -$kind -false_path -from $reset_release -npaths 1] {
                puts $reset_timing [join [list $corner $kind [get_path_info $path -slack] \
                    [get_node_info -name [get_path_info $path -from]] \
                    [get_node_info -name [get_path_info $path -to]]] "\t"]
            }
            foreach_in_collection path [get_timing_paths -$kind -false_path -from $reset_release \
                                            -npaths 0 -pairs_only -less_than_slack 0] {
                puts $reset_failures [join [list $corner $kind [get_path_info $path -slack] \
                    [get_node_info -name [get_path_info $path -from]] \
                    [get_node_info -name [get_path_info $path -to]]] "\t"]
            }
            report_timing -$kind -false_path -from $reset_release -npaths 10 -detail full_path \
                -file "timing_audit/${corner}_reset_${kind}.rpt"
        }
    }
}
close $timing
close $failures
close $counts
close $reset_timing
close $reset_failures
close $corners
report_clocks -file timing_audit/clocks.rpt -panel_name {CapCXL Clocks}
report_ucp -file timing_audit/unconstrained.rpt -panel_name {CapCXL Unconstrained}
if {[get_collection_size $reset_release] > 0} {
    report_exceptions -false_path -recovery -from $reset_release -npaths 20 \
        -detail full_path -file timing_audit/reset_release_exceptions.rpt
}
check_timing -include {no_clock multiple_clock loops uncertainty} \
    -file timing_audit/check_timing.rpt -panel_name {CapCXL Checks}
# Preserve connectivity evidence for every No Clock warning. This is diagnostic
# only: it does not waive warnings, create clocks, or alter the coverage gate.
set no_clock_names [dict create]
foreach panel [get_report_panel_names] {
    if {![string match {*CapCXL Checks||No Clock} $panel]} {continue}
    set id [get_report_panel_id $panel]
    for {set row 1} {$row < [get_number_of_rows -id $id]} {incr row} {
        dict set no_clock_names [lindex [get_report_panel_row -id $id -row $row] 0] 1
    }
}
set nodes_output [open timing_audit/no_clock_nodes.tsv w]
puts $nodes_output "node\tregister_matches\tregister_type\tclock_fanin_count"
set edges_output [open timing_audit/no_clock_edges.tsv w]
puts $edges_output "node\ttype\tdisabled\tdestination\tdestination_type"
foreach name [lsort [dict keys $no_clock_names]] {
    set registers [get_registers -nowarn [list $name]]
    set matches [get_collection_size $registers]
    if {$matches == 0} {puts $nodes_output "$name\t0\t<not_register>\t<unknown>"}
    foreach_in_collection reg $registers {
        puts $nodes_output [join [list $name $matches [get_register_info -type $reg] \
            [get_collection_size [get_fanins $registers -clock]]] "\t"]
        foreach edge [get_node_info -fanout_edges $reg] {
            set destination [get_edge_info -dst $edge]
            puts $edges_output [join [list $name [get_edge_info -type $edge] \
                [get_edge_info -is_disabled $edge] [get_node_info -name $destination] \
                [get_node_info -type $destination]] "\t"]
        }
    }
}
close $nodes_output
close $edges_output
set output [open timing_audit/checks.tsv w]
foreach panel [get_report_panel_names] {
    if {![string match {*CapCXL*} $panel]} {continue}
    set id [get_report_panel_id $panel]
    if {[catch {get_number_of_rows -id $id} rows]} {continue}
    for {set row 0} {$row < $rows} {incr row} {
        puts $output [join [linsert [get_report_panel_row -id $id -row $row] 0 $panel] "\t"]
    }
}
close $output
delete_timing_netlist
unload_report
project_close
puts "CAPCXL_BOARD_STA_COMPLETE"
