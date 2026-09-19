proc load_package {args} {}
proc project_open {args} {set ::opened $args}
proc project_close {} {}
proc create_timing_netlist {} {}
proc delete_timing_netlist {} {}
proc read_sdc {} {uplevel 1 {set project vendor; set revision vendor; set output vendor}}
proc update_timing_netlist {} {}
set names [list \
    {top|cxl_io_cfg_inst|cmb_avmm_master_inst|state.WRITE} \
    {top|cxl_io_cfg_inst|cmb_avmm_master_inst|state.WRITE~DUPLICATE} \
    {top|cxl_io_cfg_inst|punit|rdl_wr_req_f.valid} \
    {top|cxl_io_cfg_inst|pcfgwrite1|unclocked} \
    {top|other_ip|cmb_avmm_master_inst|state.WRITE}]
proc get_registers {args} {
    set result {}
    foreach name $::names {
        if {[string match [lindex $args end] $name]} {lappend result $name}
    }
    return $result
}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
proc get_collection_size {collection} {llength $collection}
proc get_register_info {args} {lindex $args end}
proc get_node_info {option node} {
    if {$option eq "-fanout_edges"} {return edge}
    return $node
}
proc get_edge_info {option edge} {
    if {$option eq "-dst"} {return {top|next_stage|d}}
    if {$option eq "-type"} {return comb}
    error "unexpected edge query"
}
proc get_clocks {args} {
    if {[string match {*unclocked} [lindex $args end]]} {return {}}
    return native
}
proc get_clock_info {option clock} {
    switch -- $option {
        -name {return native}
        -period {return 8.0}
        -targets {return clk}
    }
    error "unexpected clock option"
}
proc get_fanins {args} {return {top|cfg_input}}
proc get_fanouts {args} {return {}}
set path [file join /tmp capcxl-internal-test-[pid].tsv]
set quartus(args) [list testproject testrevision $path]
source [file join [file dirname [info script]] inventory_internal_cfg.tcl]
if {$opened ne {testproject -revision testrevision}} {error "vendor SDC overwrote project arguments"}
set fd [open $path r]
set rows [read $fd]
close $fd
if {[llength [split [string trim $rows] \n]] != 5} {error "incorrect scoped candidate count"}
if {[string first {other_ip} $rows] >= 0} {error "out-of-scope IP selected"}
if {![string match {*unclocked*unresolved_clock*} $rows]} {error "unclocked node silently qualified"}
set fd [open ${path}.edges.tsv r]
set edges [read $fd]
close $fd
if {![string match {*missing_seed*NOT_PROOF_OF_DISCONNECTION*} $edges]} {error "missing seed not recorded"}
if {![string match {*fanout_empty_query*NOT_PROOF_OF_DISCONNECTION*} $edges]} {error "empty query treated as disconnection"}
if {![string match {*direct_fanout_comb*top|next_stage|d*} $edges]} {error "direct fanout provenance missing"}
file delete $path ${path}.edges.tsv
puts "PASS: internal configuration scope, vendor SDC isolation, clock and connectivity evidence guards"
