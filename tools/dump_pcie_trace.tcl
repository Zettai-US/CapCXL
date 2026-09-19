# quartus_stp -t tools/dump_pcie_trace.tcl <cable> <device-index> <output> [dump|status|arm|debug <address>]
load_package jtag
if {$argc < 3} {
    error "usage: <cable> <device-index> <output> \[dump|status|arm|debug <address>\]"
}
set cable [lindex $argv 0]
set device [lindex $argv 1]
set output [lindex $argv 2]
set mode [expr {$argc > 3 ? [lindex $argv 3] : "dump"}]
set node 42
proc exchange {ir data} {
    global node
    device_virtual_ir_shift -instance_index $node -ir_value $ir -no_captured_ir_value
    return [device_virtual_dr_shift -instance_index $node -length 32 -dr_value [format %08x $data] -value_in_hex]
}
proc read_word {address} {
    exchange 1 $address
    # Also lets the dual-clock memory settle even with very slow capture clocks.
    exchange 2 0
    set value [exchange 2 0]
    scan $value %x decoded
    return $decoded
}
proc read_config_stats {} {
    set status [read_word 0x10019]
    if {!($status & 8)} {error "Previous AVMM snapshot is still pending"}
    exchange 5 1
    set complete 0
    for {set attempt 0} {$attempt < 100} {incr attempt} {
        set status [read_word 0x10019]
        if {$status & 8} {
            set complete 1
            break
        }
        after 1
    }
    if {!$complete} {error "AVMM snapshot timed out"}
    set values {}
    for {set address 0x10011} {$address <= 0x10018} {incr address} {
        lappend values [read_word $address]
    }
    return $values
}
open_device -hardware_name $cable -device_name [lindex [get_device_names -hardware_name $cable] $device]
device_lock -timeout 10000
try {
    if {[read_word 0x10000] != 0x43545243} {error "Trace signature mismatch"}
    if {[read_word 0x10001] != 2} {error "Unsupported trace layout"}
    if {$mode eq "arm"} {
        exchange 3 2
        after 50
        if {[read_word 0x10010] != 0} {error "Rearm not acknowledged by both capture and reference clocks"}
        puts "Recorder rearmed; PCIe state was not changed."
    } elseif {$mode eq "debug"} {
        if {$argc != 5} {error "debug requires a verified IP debug address"}
        set address [lindex $argv 4]
        set before [read_word 0x1000e]
        if {$before & 11} {error "Debug interface busy, pending or timeout-locked"}
        exchange 4 $address
        after 50
        set status [read_word 0x1000e]
        if {$status & 2} {error "Debug read timed out; further reads are locked out"}
        if {!($status & 4) || ($status & 9)} {error "Debug read has not completed"}
        puts [format "address=0x%08x data=0x%08x" $address [read_word 0x1000f]]
    } elseif {$mode eq "status"} {
        read_config_stats
        set fd [open "$output.partial" w]
        try {
            puts $fd "# Metadata with coherent requested AVMM snapshot; ring is not frozen"
            for {set address 0x10000} {$address <= 0x10019} {incr address} {
                puts $fd [format "M %08x %08x" $address [read_word $address]]
            }
        } finally {close $fd}
        file rename -force "$output.partial" $output
        puts "Saved read-only metadata to $output."
    } elseif {$mode eq "dump"} {
        exchange 3 1
        after 50
        set status [read_word 0x10004]
        if {!($status & 1) && !($status & 4)} {
            error "Recorder has not frozen; refusing an incoherent live dump"
        }
        set words [read_word 0x10002]
        set depth [read_word 0x10003]
        set pointer [read_word 0x10005]
        set count [read_word 0x10006]
        if {$words != 64 || $depth != 256 || $count > $depth || $pointer >= $depth} {
            error "Invalid recorder geometry or metadata"
        }
        read_config_stats
        set fd [open "$output.partial" w]
        try {
            puts $fd "# CapCXL trace v2; coherent AVMM snapshot and raw application-side headers, not a wire analyzer"
            for {set address 0x10000} {$address <= 0x10019} {incr address} {
                puts $fd [format "M %08x %08x" $address [read_word $address]]
            }
            set start [expr {($pointer - $count + $depth) % $depth}]
            for {set i 0} {$i < $count} {incr i} {
                set slot [expr {($start + $i) % $depth}]
                set line "R $slot"
                for {set word 0} {$word < $words} {incr word} {
                    append line [format " %08x" [read_word [expr {$slot*$words+$word}]]]
                }
                puts $fd $line
            }
        } finally {close $fd}
        file rename -force "$output.partial" $output
        puts "Saved $count records to $output (status=[format %08x $status])."
    } else {error "Unknown mode: $mode"}
} finally {
    device_unlock
    close_device
}
