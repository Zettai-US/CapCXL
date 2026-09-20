# Read-only fitted-register inventory upstream of the native RX observation.
# This reports connectivity, not encrypted LUT equations or wire semantics.
load_package project
load_package sdc
if {[llength $quartus(args)] != 3} {
    error "usage: project revision fresh-output-prefix"
}
lassign $quartus(args) project revision output
foreach suffix {.registers.tsv .edges.tsv .complete} {
    if {[file exists ${output}${suffix}]} {error "refusing to overwrite evidence"}
}
project_open $project -revision $revision
create_timing_netlist
read_sdc
update_timing_netlist
proc clock_fields {node} {
    set names {}; set periods {}
    foreach_in_collection clock [get_clocks -nowarn -of_objects $node] {
        lappend names [get_clock_info -name $clock]
        lappend periods [get_clock_info -period $clock]
    }
    return [list [join $names ,] [join $periods ,]]
}
set regs [open ${output}.registers.tsv {WRONLY CREAT EXCL}]
set edges [open ${output}.edges.tsv {WRONLY CREAT EXCL}]
puts $regs "physical_register\trtl_alias\tclock_domain\tperiod_ns"
puts $edges "seed\tfanin\tnode_type\tclock_domain\tperiod_ns"
set total 0
set seeds 0
try {
    set found [dict create]
    foreach_in_collection reg [get_registers -nowarn {*|u_rnr_cxl_ehp_wrapper|*}] {
        set physical [get_register_info -name $reg]
        set alias [regsub {~.*$} $physical {}]
        puts $regs [join [concat [list $physical $alias] [clock_fields $reg]] \t]
        incr total
        # Native validity/last-DWORD signals locate the immediately preceding
        # registered boundary. Data/header registers remain in the inventory.
        if {![regexp {\|u_rnr_cxl_ehp_wrapper\|rx_st[0-3]_(empty\[[0-2]\]|eop|dvalid|hvalid)$} $alias]} {continue}
        dict set found $alias 1
        incr seeds
        set fanins [get_fanins -synch $reg]
        if {[get_collection_size $fanins] == 0} {
            puts $edges [join [list $physical {} unresolved {} {}] \t]
        }
        foreach_in_collection node $fanins {
            puts $edges [join [concat [list $physical [get_node_info -name $node] [get_node_info -type $node]] [clock_fields $node]] \t]
        }
    }
    if {$total == 0 || $seeds == 0} {error "missing EHP registers or native RX seeds"}
    foreach required {rx_st0_empty[0] rx_st0_empty[1] rx_st0_empty[2] rx_st0_eop rx_st0_dvalid rx_st0_hvalid} {
        set matched 0
        foreach alias [dict keys $found] {
            if {[lindex [split $alias |] end] eq $required} {set matched 1}
        }
        if {!$matched} {error "missing native RX0 seed: $required"}
    }
} finally {
    close $regs
    close $edges
    delete_timing_netlist
    project_close
}
set marker [open ${output}.complete {WRONLY CREAT EXCL}]
puts $marker "registers=$total physical_seeds=$seeds"
puts $marker "connectivity_only=true digest_contract_proven=false wire_capture=false"
close $marker
puts "Inventoried $total EHP registers and $seeds native RX physical seeds."
puts "Not a capture-connection, timing-signoff, ECRC-validation, or board-success gate."
