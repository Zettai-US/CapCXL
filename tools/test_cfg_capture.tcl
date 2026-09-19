# Exercise the actual capture script with an isolated mock STP API.
set root [file dirname [info script]]
set work [lindex $argv 0]
file mkdir $work
set source [file join $work input.stp]
set fd [open $source w]
puts $fd "mock-session"
close $fd
set expected {cfg_path_0 cfg_path_1 cfg_path_2 cfg_path_0_rx1 cfg_path_0_rx2 cfg_path_0_rx3}
set quartus(args) [list $source [file join $work capture] mock-cable mock-device 1 $expected]
set queued {}
set exported {}
set active 0
set started 0
set closed 0
proc load_package {name} {}
proc open_session {args} {}
proc close_session {} {set ::closed 1}
proc run_multiple_start {} {set ::active 1}
proc run {args} {
    if {!$::active} {error "instance was not queued for simultaneous start"}
    lappend ::queued [lindex $args [expr {[lsearch -exact $args -instance] + 1}]]
}
proc run_multiple_end {} {
    if {$::queued ne $::expected} {error "missing or reordered acquisition instance"}
    set ::active 0
    incr ::started
}
proc export_data_log {args} {
    set instance [lindex $args [expr {[lsearch -exact $args -instance] + 1}]]
    set format [lindex $args [expr {[lsearch -exact $args -format] + 1}]]
    set filename [lindex $args [expr {[lsearch -exact $args -filename] + 1}]]
    lappend ::exported [list $instance $format]
    set fd [open $filename w]
    puts $fd "mock-samples"
    close $fd
}
source [file join $root capture_cfg_completion.tcl]
if {$started != 1 || !$closed || [llength $exported] != 12} {
    error "not all six instances were started/exported"
}
set quartus(args) [list $source [file join $work duplicate] mock-cable mock-device 1 {cfg_path_0 cfg_path_0}]
if {![catch {source [file join $root capture_cfg_completion.tcl]} message] ||
        $message ne "empty or duplicate capture instances"} {
    error "duplicate capture list was not rejected"
}
puts "PASS: simultaneous six-instance acquisition/export and duplicate rejection (mock API only)"
