package require ::quartus::project
package require ::quartus::sta
package require ::quartus::report

project_open capcxl_sat_timing
load_report
# Use the report database rather than scraping display-formatted report tables.
set output [open resources.tsv w]
foreach panel [get_report_panel_names] {
    if {[string match {*Fitter*Resource*} $panel] ||
        [string match {*Fitter*Summary} $panel] ||
        [string match {*Synthesis*Resource*} $panel]} {
        set id [get_report_panel_id $panel]
        # The report tree includes folders as well as tabular panels.
        if {[catch {get_number_of_rows -id $id} rows]} {continue}
        for {set row 0} {$row < $rows} {incr row} {
            puts $output [join [linsert [get_report_panel_row -id $id -row $row] 0 $panel] "\t"]
        }
    }
}
close $output
create_timing_netlist
read_sdc
update_timing_netlist
set entries [dict create]
foreach_in_collection reg [get_registers -nowarn {*u_sat*sat_valid*}] {
    set name [get_node_info -name $reg]
    if {[regexp {\|sat_valid\[([0-9]+)\]} $name unused index]} {
        if {$index < 0 || $index >= 256} {error "Unexpected SAT entry $index"}
        dict incr entries $index
    }
}
puts "CAPCXL_SAT_VALID_ENTRIES [dict size $entries]"
if {[dict size $entries] != 256} {error "SAT was unexpectedly optimized or register naming changed"}
set retained [open retained_entries.tsv w]
puts $retained "index\tregister_copies"
foreach index [lsort -integer [dict keys $entries]] {
    puts $retained "$index\t[dict get $entries $index]"
}
close $retained
set output [open timing.tsv w]
puts $output "corner\tcheck\tslack_ns\tfrom\tto\thas_violation"
set stages [open stages.tsv w]
puts $stages "corner\tcheck\tslack_ns\tfrom\tto"
foreach_in_collection condition [get_available_operating_conditions] {
    set corner [get_operating_conditions_info $condition -name]
    set_operating_conditions $condition
    update_timing_netlist
    report_min_pulse_width -type all -nworst 1 -detail summary \
        -file "${corner}_pulse.rpt" -panel_name "CapCXL Pulse $corner"
    foreach kind {setup hold recovery removal} {
        if {[get_operating_conditions_info $condition -is_hold_only] &&
            ($kind eq "setup" || $kind eq "recovery")} {continue}
        set violated [get_collection_size [get_timing_paths -npaths 1 -$kind -less_than_slack 0]]
        set paths [get_timing_paths -npaths 1 -$kind]
        foreach_in_collection path $paths {
            set from [get_node_info -name [get_path_info $path -from]]
            set to [get_node_info -name [get_path_info $path -to]]
            puts $output [join [list $corner $kind [get_path_info $path -slack] $from $to $violated] "\t"]
        }
        report_timing -$kind -npaths 10 -detail full_path -file "${corner}_${kind}.rpt"
    }
    if {![get_operating_conditions_info $condition -is_hold_only]} {
        foreach {stage patterns} {
            comparison {*u_sat|match_q* *u_sat|allow_q*}
            bank_reduction {*u_sat|bank_hit_q* *u_sat|bank_allow_q*}
            final_reduction {*u_sat|result_hit_q* *u_sat|result_allow_q*}
            cfg_readback {*u_sat|cfg_readdata*}
            cfg_read_banks {*u_sat|cfg_read_bank_q*}
            cfg_region_limit {*u_sat|sat_dcd_region_limit*}
            admission_outputs {*ip_awready_q* *ip_arready_q*}
            request_capture {*u_interceptor|aw_*buf* *u_interceptor|ar_*buf*}
            interceptor_state {*u_interceptor|aw_state* *u_interceptor|ar_state*}
        } {
            set endpoints [get_registers -nowarn $patterns]
            if {[get_collection_size $endpoints] == 0} {continue}
            foreach_in_collection path [get_timing_paths -setup -npaths 1 -to $endpoints] {
                puts $stages [join [list $corner $stage [get_path_info $path -slack] \
                    [get_node_info -name [get_path_info $path -from]] \
                    [get_node_info -name [get_path_info $path -to]]] "\t"]
            }
        }
    }
    if {![get_operating_conditions_info $condition -is_hold_only]} {
        report_clock_fmax_summary -file "${corner}_fmax.rpt" -panel_name "CapCXL Fmax $corner"
    }
}
close $output
close $stages
report_ucp -file unconstrained.rpt -panel_name {CapCXL Unconstrained}
report_clocks -file clocks.rpt
check_timing -include {no_clock multiple_clock loops uncertainty} \
    -file check_timing.rpt -panel_name {CapCXL Checks}
set output [open checks.tsv w]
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
puts "CAPCXL_STA_COMPLETE"
