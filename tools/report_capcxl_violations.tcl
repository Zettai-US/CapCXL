package require ::quartus::project
package require ::quartus::sta

if {[llength $quartus(args)] != 2} {error "Expected: fitted_project_dir output_dir"}
lassign $quartus(args) project_dir output_dir
file mkdir $output_dir
project_open [file join $project_dir capcxl_sat_timing]
create_timing_netlist
read_sdc
update_timing_netlist
set output [open [file join $output_dir violations.tsv] w]
puts $output "corner\tcheck\tslack_ns\tfrom\tto\tarrival_ns\trequired_ns"
set summary [open [file join $output_dir violation_counts.tsv] w]
puts $summary "corner\tcheck\tpaths\tstart_end_pairs\tendpoints"
foreach_in_collection condition [get_available_operating_conditions] {
    set corner [get_operating_conditions_info $condition -name]
    set_operating_conditions $condition
    update_timing_netlist
    foreach kind {setup hold recovery removal} {
        if {[get_operating_conditions_info $condition -is_hold_only] &&
            ($kind eq "setup" || $kind eq "recovery")} {continue}
        # -npaths 0 means unlimited; omit -nworst so no per-endpoint cap hides
        # failures. Retain every returned timing path, not only ten worst paths.
        set paths [get_timing_paths -$kind -npaths 0 -less_than_slack 0]
        set pairs [dict create]
        set endpoints [dict create]
        foreach_in_collection path $paths {
            set from [get_node_info -name [get_path_info $path -from]]
            set to [get_node_info -name [get_path_info $path -to]]
            dict set pairs [list $from $to] 1
            dict set endpoints $to 1
            puts $output [join [list $corner $kind [get_path_info $path -slack] $from $to \
                [get_path_info $path -arrival_time] [get_path_info $path -required_time]] "\t"]
        }
        set count [get_collection_size $paths]
        puts $summary "$corner\t$kind\t$count\t[dict size $pairs]\t[dict size $endpoints]"
        if {$count > 0} {
            report_timing -$kind -npaths 0 -less_than_slack 0 -detail full_path \
                -file [file join $output_dir "${corner}_${kind}_violations.rpt"]
        }
        puts "CAPCXL_VIOLATIONS $corner $kind $count"
    }
    # A nonnegative global minimum proves there are no pulse/period failures;
    # avoid dumping half a million passing checks per corner.
    report_min_pulse_width -type all -nworst 1 -detail summary \
        -file [file join $output_dir "${corner}_pulse.rpt"]
    if {![get_operating_conditions_info $condition -is_hold_only]} {
        foreach {stage patterns} {
            read_bank {*u_sat|cfg_read_bank_q*}
            read_output {*u_sat|cfg_readdata*}
        } {
            set endpoints [get_registers -nowarn $patterns]
            if {[get_collection_size $endpoints] > 0} {
                report_timing -setup -npaths 1 -to $endpoints -detail full_path \
                    -file [file join $output_dir "${corner}_${stage}.rpt"]
            }
        }
    }
}
close $output
close $summary
delete_timing_netlist
project_close
puts "CAPCXL_VIOLATIONS_COMPLETE"
