load_package project
load_package sdc
load_package sdc_ext
project_open ia780i_type3_trace -revision ia780i_type3_trace_bbrev1
create_timing_netlist -snapshot synthesized
read_sdc
update_timing_netlist
foreach stage {freeze_sync\[0\] rearm_sync\[0\] debug_sync\[0\] ref_rearm_sync\[0\] hb_sync\[0\] lost_sync\[0\]} {
    set regs [get_registers -nowarn "*u_pcie_trace|*u_recorder|$stage"]
    set count [get_collection_size $regs]
    if {$count != 1} {error "Expected exactly one first-stage register for $stage; found $count"}
}
puts "PASS: trace SDC loaded and all single-bit first-stage synchronizers resolved"
delete_timing_netlist
project_close
