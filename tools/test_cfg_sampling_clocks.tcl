proc load_package {args} {}
proc project_open {args} {incr ::opened}
proc project_close {} {}
proc create_timing_netlist {} {}
proc delete_timing_netlist {} {}
proc update_timing_netlist {} {}
proc read_sdc {} {
    set ::instances {vendor_emif_instance}
    set ::project vendor_project
    set ::output vendor_output
    uplevel 1 {set instances {vendor_emif_instance}; set instance vendor_emif_instance; set project vendor_project; set output vendor_output}
}
proc get_registers {args} {
    set pattern [lindex $args end]
    if {![regexp {auto_signaltap_(cfg_path_[0-9]+(_rx[0-9]+)?)\|\*acq_core} $pattern -> instance]} {
        error "unexpected query pattern: $pattern"
    }
    return [list "${instance}|acq_core|sample_reg"]
}
proc get_collection_size {collection} {llength $collection}
proc foreach_in_collection {var collection body} {
    uplevel 1 [list foreach $var $collection $body]
}
proc get_register_info {args} {lindex $args end}
proc get_clocks {args} {return {native_clock}}
proc get_clock_info {option clock} {
    if {$option eq "-period"} {return 2.222}
    return $clock
}
set fd [file tempfile path]
close $fd
set opened 0
set names {cfg_path_0 cfg_path_1 cfg_path_2 cfg_path_0_rx1 cfg_path_0_rx2 cfg_path_0_rx3}
set quartus(args) [list project revision $path [join $names ,]]
try {
    source [file join [file dirname [info script]] report_cfg_sampling_clocks.tcl]
    set fd [open $path r]
    set rows [split [string trim [read $fd]] \n]
    close $fd
    if {[llength $rows] != 7} {error "expected six collectors plus TSV header"}
    set actual {}
    foreach row [lrange $rows 1 end] {lappend actual [lindex [split $row \t] 0]}
    if {$actual ne $names} {error "SDC global mutation corrupted collector arguments"}
    foreach bad {{cfg_path_0,cfg_path_0} {cfg_path_bad} {cfg_path_0,}} {
        if {![catch {report_cfg_sampling_clocks project revision $path $bad}]} {
            error "invalid collector list accepted: $bad"
        }
    }
    if {$opened != 1} {error "invalid lists reached project_open"}
    puts "PASS: all six collectors survive vendor SDC global mutation; invalid/duplicate lists rejected"
} finally {
    file delete -force $path
}
