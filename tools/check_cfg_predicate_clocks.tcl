# Conservative clock-domain gate for new raw combinational predicate taps.
load_package project
load_package sdc
proc check_cfg_predicate_clocks {capcxl_project capcxl_revision capcxl_candidates capcxl_output} {
    if {[file exists $capcxl_output]} {error "refusing to overwrite clock evidence"}
    project_open $capcxl_project -revision $capcxl_revision
    create_timing_netlist
    read_sdc
    update_timing_netlist
    set capcxl_input [open $capcxl_candidates r]
    set capcxl_out [open $capcxl_output {WRONLY CREAT EXCL}]
    puts $capcxl_out "rtl_alias\tphysical_node\tfanin\tclock_domain\tperiod_ns"
    set capcxl_failed {}; set capcxl_count 0
    try {
        gets $capcxl_input header
        if {$header ne "rtl_alias\tkind\tclock_domain\tperiod_ns"} {error "invalid predicate-node header"}
        # Preserve physical suffixes in the evidence; aliases are only lookup keys.
        set capcxl_lookup [dict create]
        foreach_in_collection cell [get_cells -compatibility_mode -nowarn {*|gti1|*}] {
            if {![string match *lcell_comb [get_cell_info -wysiwyg_type $cell]]} {continue}
            set physical [get_cell_info -name $cell]
            set alias [regsub {~.*$} $physical {}]
            foreach_in_collection node [get_cell_info -out_pins $cell] {
                if {[string match *|combout [get_node_info -name $node]]} {
                    dict lappend capcxl_lookup $alias $node
                }
            }
        }
        while {[gets $capcxl_input line] >= 0} {
            if {$line eq ""} {continue}
            if {[llength [split $line \t]] != 4} {error "invalid predicate row"}
            lassign [split $line \t] alias kind expected period
            if {$kind ni {comb reg}} {error "unknown predicate node kind"}
            if {$kind eq "reg"} {continue}
            incr capcxl_count
            if {![dict exists $capcxl_lookup $alias]} {
                lappend capcxl_failed "missing predicate: $alias"
                continue
            }
            set matched 0
            foreach node [dict get $capcxl_lookup $alias] {
                incr matched
                set fanins [get_fanins -synch $node]
                if {[get_collection_size $fanins] == 0} {
                    lappend capcxl_failed "no resolved predicate fanins: [get_node_info -name $node]"
                }
                foreach_in_collection fanin $fanins {
                    set clocks [get_clocks -nowarn -of_objects $fanin]
                    if {[get_node_info -type $fanin] ne "reg" || [get_collection_size $clocks] != 1} {
                        lappend capcxl_failed "unqualified predicate fanin: [get_node_info -name $fanin]"
                        continue
                    }
                    foreach_in_collection clock $clocks {
                        set domain [get_clock_info -name $clock]
                        set actual_period [get_clock_info -period $clock]
                        puts $capcxl_out [join [list $alias [get_node_info -name $node] [get_node_info -name $fanin] $domain $actual_period] "\t"]
                        if {$domain ne $expected || abs($actual_period - $period) > 0.0001} {
                            lappend capcxl_failed "predicate fanin clock mismatch: [get_node_info -name $fanin]"
                        }
                    }
                }
            }
            if {$matched == 0} {lappend capcxl_failed "no physical combinational node: $alias"}
        }
        if {$capcxl_count != 4} {error "expected four raw predicate checks"}
        if {[llength $capcxl_failed]} {
            foreach failure $capcxl_failed {puts stderr "REJECT: $failure"}
            error "predicate fanin clock qualification failed"
        }
        puts "PASS: four predicate aliases and all matched combinational fanins use the expected CAM clock"
        puts "Connectivity and timing to the actual Signal Tap input require separate gates."
    } finally {
        close $capcxl_input
        close $capcxl_out
        delete_timing_netlist
        project_close
    }
}
if {[llength $quartus(args)] != 4} {error "usage: project revision predicate-nodes.tsv fresh-output.tsv"}
check_cfg_predicate_clocks {*}$quartus(args)
