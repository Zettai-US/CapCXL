# Mock the JTAG transport; this test never opens or writes a physical device.
load_package jtag
set trace_test_ir 0
set trace_test_address 0
set trace_test_case [expr {$argc ? [lindex $argv 0] : "dump"}]
set trace_test_stats_reads 0
set trace_test_snapshot_status 8
proc get_device_names {args} {return [list mock-fpga]}
proc open_device {args} {}
proc close_device {} {}
proc device_lock {args} {}
proc device_unlock {} {}
proc device_virtual_ir_shift {args} {
    global trace_test_ir
    set trace_test_ir [lindex $args [expr {[lsearch -exact $args -ir_value]+1}]]
}
proc device_virtual_dr_shift {args} {
    global trace_test_ir trace_test_address trace_test_case trace_test_stats_reads trace_test_snapshot_status
    set value_arg [lsearch -exact $args -dr_value]
    if {$value_arg < 0} {error "Missing -dr_value option"}
    scan [lindex $args [expr {$value_arg+1}]] %x value
    if {$trace_test_ir == 1} {set trace_test_address $value}
    if {$trace_test_ir == 5 && ($value & 1)} {
        if {$trace_test_case eq "snapshot_timeout"} {
            set trace_test_snapshot_status 1
        } else {
            set trace_test_snapshot_status 15
        }
    }
    set metadata [dict create 65536 1129599555 65537 2 65538 64 65539 256 65540 1 65541 1 65542 1 65561 $trace_test_snapshot_status]
    set result 0
    if {$trace_test_ir == 2} {
        if {[dict exists $metadata $trace_test_address]} {
            set result [dict get $metadata $trace_test_address]
        } elseif {$trace_test_address == 0} {set result 42}
    }
    return [format %08x $result]
}
set argc 4
set argv [list mock-cable 0 "/tmp/capcxl-trace-mock-$trace_test_case.txt" \
    [expr {$trace_test_case eq "status" ? "status" : "dump"}]]
if {$trace_test_case eq "snapshot_timeout"} {
    if {![catch {source [file join [file dirname [info script]] dump_pcie_trace.tcl]} message] ||
        ![string match "*snapshot timed out*" $message]} {
        error "Unacknowledged AVMM snapshot was not rejected: $message"
    }
    puts "PASS: unacknowledged AVMM snapshot rejected"
} else {
    source [file join [file dirname [info script]] dump_pcie_trace.tcl]
}
puts "PASS: dump script exercised with mock JTAG transport"
