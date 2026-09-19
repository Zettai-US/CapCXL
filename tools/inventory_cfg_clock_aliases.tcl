load_package project
load_package sdc
if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
lassign $quartus(args) project revision output
project_open $project -revision $revision
create_timing_netlist
read_sdc
update_timing_netlist
set fd [open $output w]
puts $fd "node\tclock_domain\tconstraint_period_ns"
foreach_in_collection net [get_nets -nowarn {*cam*clk* *sbr*clk* *coreclkout* *ip2hdm_clk *avmm_clk *gen_clkrst*clk*}] {
    set name [get_net_info -name $net]
    foreach_in_collection clock [get_clocks -nowarn -of_objects $net] {
        puts $fd "$name\t[get_clock_info -name $clock]\t[get_clock_info -period $clock]"
    }
}
# Source RTL wires ip2hdm_clk directly to this recorder's capture clock.
set reference [get_registers -nowarn {u_capcxl|u_pcie_trace|u_recorder|cycles[0]}]
if {[get_collection_size $reference] != 1} {error "missing recorder clock reference"}
set clocks [get_clocks -nowarn -of_objects $reference]
if {[get_collection_size $clocks] != 1} {error "ambiguous recorder clock"}
foreach_in_collection clock $clocks {
    puts $fd "u_capcxl|ip2hdm_clk\t[get_clock_info -name $clock]\t[get_clock_info -period $clock]"
}
close $fd
delete_timing_netlist
project_close
