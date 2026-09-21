# Qualify every fitted copy of the AIB-to-EHP pre-strip capture aliases.
load_package project
load_package sdc
if {[llength $quartus(args)] != 4} {
    error "usage: project revision expected-clocks.tsv fresh-output.tsv"
}
lassign $quartus(args) project revision candidates output
if {[file exists $output]} {error "refusing to overwrite clock evidence"}
project_open $project -revision $revision
create_timing_netlist
read_sdc
update_timing_netlist
set registers [dict create]
foreach_in_collection reg [get_registers -nowarn {*|u_rnr_full_aib2ehp|pend_sopeop_ff.*}] {
    set physical [get_register_info -name $reg]
    dict lappend registers [regsub {~.*$} $physical {}] $reg
}
set input [open $candidates r]
set out [open $output {WRONLY CREAT EXCL}]
puts $out "rtl_alias\tphysical_register\tclock_domain\tperiod_ns"
set total 0
set failures {}
try {
    gets $input header
    if {$header ne "rtl_alias\tclock_domain\tperiod_ns"} {error "invalid pre-strip clock header"}
    while {[gets $input line] >= 0} {
        if {$line eq ""} {continue}
        if {[llength [split $line \t]] != 3} {error "invalid pre-strip clock row"}
        lassign [split $line \t] alias expected period
        incr total
        if {![dict exists $registers $alias]} {
            lappend failures "missing fitted pre-strip boundary: $alias"
            continue
        }
        foreach reg [dict get $registers $alias] {
            set physical [get_register_info -name $reg]
            set clocks [get_clocks -nowarn -of_objects $reg]
            if {[get_collection_size $clocks] != 1} {
                lappend failures "ambiguous pre-strip clock: $physical"
                continue
            }
            foreach_in_collection clock $clocks {
                set actual [get_clock_info -name $clock]
                set actual_period [get_clock_info -period $clock]
                puts $out "$alias\t$physical\t$actual\t$actual_period"
                if {$actual ne $expected || abs($actual_period - $period) > 0.0001} {
                    lappend failures "pre-strip clock mismatch: $physical"
                }
            }
        }
    }
    if {$total != 568} {error "expected 568 pre-strip aliases, got $total"}
    if {[llength $failures]} {
        foreach failure $failures {puts stderr "REJECT: $failure"}
        error "pre-strip clock qualification rejected [llength $failures] checks"
    }
    puts "PASS: 568 pre-strip aliases and all physical copies use the expected HIP clock"
    puts "Signal Tap connectivity and live request attribution remain separate gates."
} finally {
    close $input
    close $out
    delete_timing_netlist
    project_close
}
