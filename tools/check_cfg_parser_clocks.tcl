# Verify added parser candidates against the new fitted image, not an old fit.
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
# Resolve the parser scope once. Thousands of full-netlist wildcard queries
# otherwise dominate this qualification step on the large vendor design.
set registers [dict create]
foreach_in_collection reg [get_registers -nowarn {*|cxl_io_rx_avst_parser_multiseg_top|*}] {
    set physical [get_register_info -name $reg]
    dict lappend registers [regsub {~.*$} $physical {}] $reg
}
set input [open $candidates r]
set out [open $output w]
puts $out "rtl_alias\tphysical_register\tclock_domain\tperiod_ns"
set total 0
set failures {}
try {
    gets $input header
    if {$header ne "rtl_alias\tclock_domain\tperiod_ns"} {error "invalid candidate header"}
    while {[gets $input line] >= 0} {
        if {$line eq ""} {continue}
        if {[llength [split $line \t]] != 3} {error "invalid candidate row"}
        lassign [split $line \t] alias expected period
        incr total
        if {![dict exists $registers $alias]} {
            lappend failures "missing fitted parser candidate: $alias"
            continue
        }
        set matches 0
        foreach reg [dict get $registers $alias] {
            set physical [get_register_info -name $reg]
            set clocks [get_clocks -nowarn -of_objects $reg]
            incr matches
            if {[get_collection_size $clocks] != 1} {
                lappend failures "ambiguous clock: $physical"
                continue
            }
            foreach_in_collection clock $clocks {
                set actual [get_clock_info -name $clock]
                set actual_period [get_clock_info -period $clock]
                if {$actual ne $expected || abs($actual_period - $period) > 0.0001} {
                    lappend failures "parser clock mismatch: $physical ($actual, $actual_period)"
                    continue
                }
                puts $out "$alias\t$physical\t$actual\t$actual_period"
            }
        }
        if {$matches == 0} {error "missing fitted parser candidate: $alias"}
    }
    if {$total == 0} {error "empty parser candidate list"}
    if {[llength $failures]} {
        foreach failure $failures {puts stderr "REJECT: $failure"}
        error "parser clock qualification rejected [llength $failures] checks across $total aliases"
    }
    puts "PASS: $total parser aliases and all physical copies match acquisition clocks"
} finally {
    close $input
    close $out
    delete_timing_netlist
    project_close
}
