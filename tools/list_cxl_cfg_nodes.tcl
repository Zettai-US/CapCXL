load_package project
load_package sdc
project_open ia780i_type3_trace -revision ia780i_type3_trace_bbrev1
create_timing_netlist
set output [expr {$argc ? [lindex $argv 0] : "logs/cxl_io_cfg_registers.txt"}]
set registers [get_registers -nowarn "*cxl_io_cfg_inst|*"]
set total [get_collection_size $registers]
if {$total == 0} {error "No cxl_io_cfg_inst registers in the actual timing netlist"}
set fd [open $output w]
puts $fd "# Actual timing-netlist register names; not a guarantee of SignalTap accessibility"
puts $fd "# Configuration soft-core register count: $total"
set candidates 0
foreach_in_collection reg $registers {
    set name [get_node_info -name $reg]
    puts $fd $name
    if {[regexp -nocase {(req|cpl|compl|tag|ready|valid|state|reset|rst)} $name]} {
        incr candidates
    }
}
close $fd
puts "Saved $total configuration soft-core registers to $output ($candidates name-based candidates)"
delete_timing_netlist
project_close
