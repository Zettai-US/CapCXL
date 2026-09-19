load_package project
load_package sdc

proc inventory_standard_cfg {capcxl_project capcxl_revision capcxl_output} {
    project_open $capcxl_project -revision $capcxl_revision
    create_timing_netlist
    # Vendor SDC scripts execute in this scope; keep arguments namespaced.
    read_sdc
    update_timing_netlist
    set capcxl_fd [open $capcxl_output w]
    puts $capcxl_fd "candidate_group\tphysical_register\trtl_alias\tclock_count\tclock_domains\tperiods_ns\tclock_targets\tqualification"
    set capcxl_counts [dict create]
    set capcxl_patterns [list {*csb*} {*CSB*} {*cii*} {*pcicfg*} {*cfgupdate*} {*cplto*} {*ehp*} {*u_cfg_detail*}]
    set capcxl_seen [dict create]
    foreach capcxl_pattern $capcxl_patterns {
        foreach_in_collection capcxl_reg [get_registers -nowarn $capcxl_pattern] {
            set capcxl_name [get_register_info -name $capcxl_reg]
            if {[dict exists $capcxl_seen $capcxl_name]} {continue}
            dict set capcxl_seen $capcxl_name 1
            set capcxl_group vendor_config_candidate
            if {[string match {*csb*} [string tolower $capcxl_name]]} {set capcxl_group csb_candidate}
            if {[string match {*u_cfg_detail*} $capcxl_name]} {set capcxl_group external_avmm_detail}
            set capcxl_clocks [get_clocks -nowarn -of_objects $capcxl_reg]
            set capcxl_clock_count [get_collection_size $capcxl_clocks]
            set capcxl_domains {}
            set capcxl_periods {}
            set capcxl_targets {}
            foreach_in_collection capcxl_clock $capcxl_clocks {
                lappend capcxl_domains [get_clock_info -name $capcxl_clock]
                lappend capcxl_periods [get_clock_info -period $capcxl_clock]
                foreach_in_collection capcxl_target [get_clock_info -targets $capcxl_clock] {
                    lappend capcxl_targets [get_node_info -name $capcxl_target]
                }
            }
            set capcxl_qualification unresolved_clock
            if {$capcxl_clock_count == 1 && [llength $capcxl_targets] == 1} {
                set capcxl_qualification single_clock_candidate_only
            }
            set capcxl_alias [regsub {~.*$} $capcxl_name ""]
            puts $capcxl_fd "$capcxl_group\t$capcxl_name\t$capcxl_alias\t$capcxl_clock_count\t[join $capcxl_domains {;} ]\t[join $capcxl_periods {;} ]\t[join $capcxl_targets {;} ]\t$capcxl_qualification"
            dict incr capcxl_counts $capcxl_group
        }
    }
    close $capcxl_fd
    puts "Standard configuration candidate counts: $capcxl_counts"
    delete_timing_netlist
    project_close
}

if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
inventory_standard_cfg {*}$quartus(args)
