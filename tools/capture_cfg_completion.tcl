# Simultaneous runtime capture through the documented STP multi-instance API.
# Does not issue PCIe configuration accesses or program/reconfigure the FPGA.
load_package stp
if {[llength $quartus(args)] ni {5 6}} {
    error "usage: input.stp new-output-dir cable device timeout-seconds ?instance-list?"
}
lassign $quartus(args) source output cable device timeout instances
if {[llength $quartus(args)] == 5} {set instances {cfg_path_0 cfg_path_1 cfg_path_2}}
if {![llength $instances] || [llength [lsort -unique $instances]] != [llength $instances]} {
    error "empty or duplicate capture instances"
}
foreach instance $instances {
    if {![regexp {^cfg_path_[0-9]+(_rx[0-9]+)?$} $instance]} {error "invalid capture instance"}
}
if {![string is integer -strict $timeout] || $timeout < 1 || $timeout > 120} {
    error "timeout must be 1..120 seconds"
}
if {![file isfile $source]} {error "missing STP"}
if {[file exists $output]} {error "refusing to overwrite evidence directory"}
file mkdir $output
set session [file join $output capture-session.stp]
file copy $source $session
open_session -name $session
puts "SESSION_OPENED: [clock format [clock seconds] -gmt true -format {%Y-%m-%dT%H:%M:%SZ}]"
flush stdout
set failed 0
try {
    run_multiple_start
    foreach instance $instances {
        puts "QUEUE_REQUEST: $instance"
        flush stdout
        run -instance $instance -signal_set signal_set_1 -trigger trigger_1 \
            -data_log cfg_completion_capture -hardware_name $cable -device_name $device -timeout $timeout
    }
    puts "MULTI_INSTANCE_REQUESTS_QUEUED: invoking simultaneous acquisition; not an armed-state receipt"
    flush stdout
    if {[catch {run_multiple_end} message]} {
        puts "ACQUISITION_FAILED: $message"
        set failed 1
    }
    set fd [open [file join $output capture-status.txt] w]
    puts $fd "UTC: [clock format [clock seconds] -gmt true -format {%Y-%m-%dT%H:%M:%SZ}]"
    puts $fd "Acquisition failure: $failed"
    foreach instance $instances {
        foreach format {csv vcd} {
            set filename [file join $output "$instance.$format"]
            if {[catch {export_data_log -instance $instance -signal_set signal_set_1 \
                    -trigger trigger_1 -data_log cfg_completion_capture -filename $filename -format $format} message]} {
                puts $fd "FAIL $instance $format: $message"
                set failed 1
            } elseif {![file exists $filename] || [file size $filename] == 0} {
                puts $fd "FAIL $instance $format: empty output"
                set failed 1
            } else {puts $fd "PASS $instance $format"}
        }
    }
    close $fd
} finally {
    close_session
}
if {$failed} {error "Incomplete acquisition/export; preserve partial evidence"}
