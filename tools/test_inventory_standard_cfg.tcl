proc load_package {args} {}
proc project_open {args} {set ::opened $args}
proc project_close {} {}
proc create_timing_netlist {} {}
proc delete_timing_netlist {} {}
proc update_timing_netlist {} {}
proc read_sdc {} {
    uplevel 1 {set project vendor; set revision vendor; set output vendor; set pattern vendor}
}
proc get_registers {args} {
    set result {}
    foreach name {top|p0_csb2wire|ack~DUPLICATE top|p0_csb2wire|unclocked top|u_cfg_detail|read_event top|parser|hvalid} {
        if {[string match [lindex $args end] $name]} {lappend result $name}
    }
    return $result
}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
proc get_register_info {args} {lindex $args end}
proc get_node_info {args} {lindex $args end}
proc get_clocks {args} {
    if {[string match {*unclocked} [lindex $args end]]} {return {}}
    return {native}
}
proc get_collection_size {value} {llength $value}
proc get_clock_info {option clock} {
    switch -- $option {
        -name {return native}
        -period {return 8.0}
        -targets {return {top|native_clk}}
        default {error "unexpected option $option"}
    }
}
set path [file join /tmp capcxl-standard-inventory-test-[pid].tsv]
set quartus(args) [list testproject testrevision $path]
source [file join [file dirname [info script]] inventory_standard_cfg.tcl]
set fd [open $path r]
set rows [split [string trim [read $fd]] \n]
close $fd
file delete $path
if {$opened ne {testproject -revision testrevision}} {error "project arguments changed"}
if {[llength $rows] != 4} {error "missing/duplicate candidates: $rows"}
set ack [split [lindex $rows 1] \t]
if {[lindex $ack 1] ne {top|p0_csb2wire|ack~DUPLICATE} || [lindex $ack 2] ne {top|p0_csb2wire|ack}} {
    error "physical provenance or RTL alias lost"
}
if {[lindex $ack 7] ne "single_clock_candidate_only"} {error "incorrect clock qualification"}
if {[lindex [split [lindex $rows 2] \t] 7] ne "unresolved_clock"} {error "unclocked candidate silently qualified"}
puts "PASS: standard configuration candidates survive vendor scope mutation; deduplication, provenance, and missing-clock handling verified"
