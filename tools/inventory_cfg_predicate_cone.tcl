# Read-only TimeQuest connectivity. No LUT equations, ECO, or packet changes.
load_package project
load_package sdc

proc inventory_cfg_predicate_cone {capcxl_project capcxl_revision capcxl_output} {
    foreach suffix {.nodes.tsv .edges.tsv .complete} {
        if {[file exists ${capcxl_output}${suffix}]} {error "refusing to overwrite evidence"}
    }
    project_open $capcxl_project -revision $capcxl_revision
    set capcxl_files {}
    try {
        create_timing_netlist
        read_sdc
        update_timing_netlist
        set capcxl_seeds {}
        foreach_in_collection node [get_nodes -nowarn {*|gti1|pp_qc_hdr*}] {
            if {[regexp {\|gti1\|pp_qc_hdr\[135\]$} [get_node_info -name $node]] &&
                [get_node_info -type $node] eq "reg"} {lappend capcxl_seeds $node}
        }
        if {[llength $capcxl_seeds] != 1} {error "expected exactly one pp_qc_hdr bit 135 register"}
        set capcxl_seed [lindex $capcxl_seeds 0]
        set capcxl_nodes [open ${capcxl_output}.nodes.tsv {WRONLY CREAT EXCL}]
        lappend capcxl_files $capcxl_nodes
        set capcxl_edges [open ${capcxl_output}.edges.tsv {WRONLY CREAT EXCL}]
        lappend capcxl_files $capcxl_edges
        puts $capcxl_nodes "id\ttype\tname\tcell_name\tcell_type\tboundary\tclock_domains\tperiods_ns"
        puts $capcxl_edges "source\tdestination\tedge_type\tdisabled"
        set capcxl_queue $capcxl_seeds
        set capcxl_seen [dict create]
        set capcxl_edge_count 0
        while {[llength $capcxl_queue]} {
            set node [lindex $capcxl_queue 0]
            set capcxl_queue [lrange $capcxl_queue 1 end]
            if {[dict exists $capcxl_seen $node]} {continue}
            dict set capcxl_seen $node 1
            if {[dict size $capcxl_seen] > 5000} {error "cone exceeds 5000-node diagnostic limit"}
            set name [get_node_info -name $node]
            set type [get_node_info -type $node]
            set cell [get_node_info -cell $node]
            set cellname {}; set celltype {}
            if {$cell ne ""} {
                set cellname [get_cell_info -name $cell]
                set celltype [get_cell_info -wysiwyg_type $cell]
            }
            set boundary [expr {$node ne $capcxl_seed && $type in {reg port}}]
            set clocks {}; set periods {}
            if {$type eq "reg"} {
                foreach_in_collection clock [get_clocks -nowarn -of_objects $node] {
                    lappend clocks [get_clock_info -name $clock]
                    lappend periods [get_clock_info -period $clock]
                }
            }
            puts $capcxl_nodes [join [list $node $type $name $cellname $celltype $boundary [join $clocks {;}] [join $periods {;}]] "\t"]
            if {$boundary} {continue}
            # Keep disabled arcs as evidence, but never traverse them. The
            # reported edge type is retained even if it differs from synch.
            foreach edge [get_node_info -synch_edges $node] {
                set src [get_edge_info -src $edge]
                set disabled [get_edge_info -is_disabled $edge]
                puts $capcxl_edges [join [list $src $node [get_edge_info -type $edge] $disabled] "\t"]
                incr capcxl_edge_count
                if {!$disabled} {lappend capcxl_queue $src}
            }
        }
        foreach channel $capcxl_files {close $channel}
        set capcxl_files {}
        set receipt [open ${capcxl_output}.complete {WRONLY CREAT EXCL}]
        puts $receipt "nodes=[dict size $capcxl_seen] edges=$capcxl_edge_count"
        puts $receipt "CONNECTIVITY_ONLY: no Boolean equations, polarity, or hardware error attribution"
        close $receipt
        puts "CFG_PREDICATE_CONE: [dict size $capcxl_seen] nodes, $capcxl_edge_count edges"
    } finally {
        foreach channel $capcxl_files {close $channel}
        delete_timing_netlist
        project_close
    }
}

if {[llength $quartus(args)] != 3} {error "usage: project revision fresh-output-prefix"}
inventory_cfg_predicate_cone {*}$quartus(args)
