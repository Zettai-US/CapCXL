load_package project
load_package sdc
proc report_cfg_sampling_clocks {capcxl_project capcxl_revision capcxl_output {capcxl_instances {cfg_path_0 cfg_path_1 cfg_path_2}}} {
# read_sdc can evaluate vendor scripts in the caller's scope; avoid vendor variable names.
if {[string first "," $capcxl_instances] >= 0} {set capcxl_instances [split $capcxl_instances ","]}
foreach capcxl_instance $capcxl_instances {
    if {![regexp {^cfg_path_[0-9]+(_rx[0-9]+)?$} $capcxl_instance]} {error "invalid acquisition instance: $capcxl_instance"}
}
if {[llength [lsort -unique $capcxl_instances]] != [llength $capcxl_instances]} {error "duplicate acquisition instance"}
project_open $capcxl_project -revision $capcxl_revision
create_timing_netlist
read_sdc
update_timing_netlist
set fd [open $capcxl_output w]
puts $fd "instance\tregister\tclock_domain\tconstraint_period_ns"
foreach capcxl_instance $capcxl_instances {
    set regs [get_registers -nowarn "*auto_signaltap_${capcxl_instance}|*acq_core*"]
    if {[get_collection_size $regs] == 0} {error "No acquisition-core registers for $capcxl_instance"}
    set counts [dict create]
    foreach_in_collection reg $regs {
        set name [get_register_info -name $reg]
        set clocks [get_clocks -nowarn -of_objects $reg]
        if {[get_collection_size $clocks] != 1} {error "Unclocked/ambiguous acquisition register: $name"}
        foreach_in_collection clock $clocks {
            set domain [get_clock_info -name $clock]
            puts $fd "$capcxl_instance\t$name\t$domain\t[get_clock_info -period $clock]"
            dict incr counts $domain
        }
    }
    puts "$capcxl_instance acquisition clock membership: $counts"
}
close $fd
delete_timing_netlist
project_close
}
if {[llength $quartus(args)] ni {3 4}} {error "usage: project revision output.tsv ?instance-list-or-comma-separated-names?"}
report_cfg_sampling_clocks {*}$quartus(args)
