load_package project
load_package sdc
proc query_standard_cfg_clocks {capcxl_project capcxl_revision capcxl_output} {
    project_open $capcxl_project -revision $capcxl_revision
    create_timing_netlist
    read_sdc
    update_timing_netlist
    set capcxl_fd [open $capcxl_output w]
    puts $capcxl_fd "node\tclock_domain\tperiod_ns"
    foreach_in_collection capcxl_pin [get_pins -nowarn {*pld*clk* *coreclkout* *sbr*clk*}] {
        foreach_in_collection capcxl_clock [get_clocks -nowarn -of_objects $capcxl_pin] {
            puts $capcxl_fd "[get_pin_info -name $capcxl_pin]\t[get_clock_info -name $capcxl_clock]\t[get_clock_info -period $capcxl_clock]"
        }
    }
    close $capcxl_fd
    delete_timing_netlist
    project_close
}
if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
query_standard_cfg_clocks {*}$quartus(args)
