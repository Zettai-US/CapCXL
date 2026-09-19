load_package project
load_package sdc
if {[llength $quartus(args)] == 0} {
    puts [create_timing_netlist -long_help]
    puts [get_pins -long_help]
    exit
}
if {[llength $quartus(args)] != 3} {error "usage: project revision output.txt"}
lassign $quartus(args) project revision output
project_open $project -revision $revision
create_timing_netlist -post_syn
set fd [open $output w]
foreach pattern {*u_cfg_detail_pf*reset_release* *u_cfg_trace_pf*reset_release*} {
    puts $fd "PATTERN: $pattern"
    foreach_in_collection pin [get_pins -compatibility_mode -nocase -nowarn $pattern] {
        puts $fd "PIN: [get_pin_info -name $pin]"
    }
    foreach_in_collection reg [get_registers -nowarn $pattern] {
        puts $fd "REG: [get_register_info -name $reg]"
    }
}
close $fd
delete_timing_netlist
project_close
