load_package stp
if {[llength $quartus(args)] ni {2 3}} {error "usage: saved-capture.stp new-output-directory ?instance-list?"}
set instances {cfg_path_0 cfg_path_1 cfg_path_2}
if {[llength $quartus(args)] == 3} {set instances [lindex $quartus(args) 2]}
if {![llength $instances] || [llength [lsort -unique $instances]] != [llength $instances]} {
    error "empty or duplicate export instances"
}
foreach instance $instances {
    if {![regexp {^cfg_path_[0-9]+(_rx[0-9]+)?$} $instance]} {error "invalid export instance"}
}
set source [file normalize [lindex $quartus(args) 0]]
set output [file normalize [lindex $quartus(args) 1]]
if {![file isfile $source]} {error "Saved capture session missing"}
if {[file exists $output]} {error "Refusing to overwrite an existing evidence directory"}
file mkdir $output
set session [file join $output capture-session.stp]
file copy $source $session
open_session -name $session
set failed 0
set fd [open [file join $output export-status.txt] w]
puts $fd "Export UTC: [clock format [clock seconds] -gmt true -format {%Y-%m-%dT%H:%M:%SZ}]"
puts $fd "Saved data only: no acquisition, reset, program or host access"
foreach instance $instances {
    foreach format {csv vcd} {
        set filename [file join $output "$instance.$format"]
        if {[catch {export_data_log -instance $instance -signal_set signal_set_1 -trigger trigger_1 -filename $filename -format $format} message]} {
            puts $fd "FAIL $instance $format: $message"
            set failed 1
        } elseif {![file exists $filename] || [file size $filename] == 0} {
            puts $fd "FAIL $instance $format: empty output"
            set failed 1
        } else {puts $fd "PASS $instance $format"}
    }
}
close $fd
close_session
if {$failed} {error "Partial export: preserve export-status.txt; do not claim complete capture"}
