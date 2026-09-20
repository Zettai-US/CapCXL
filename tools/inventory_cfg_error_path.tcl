# Passive post-fit connectivity, not a decoded transaction or board action.
load_package project
load_package sdc
proc inventory_cfg_error_path {capcxl_project capcxl_revision capcxl_output} {
foreach suffix {.registers.tsv .edges.tsv} {
    if {[file exists ${capcxl_output}${suffix}]} {error "refusing to overwrite evidence"}
}
project_open $capcxl_project -revision $capcxl_revision
create_timing_netlist
read_sdc
update_timing_netlist
set registers [open ${capcxl_output}.registers.tsv w]
set edges [open ${capcxl_output}.edges.tsv w]
puts $registers "physical_register\trtl_alias\tclock_count\tclock_domains\tperiods_ns\tclock_targets\tqualification"
puts $edges "seed\tdirection\tendpoint"
# The RAM output seed below was observed in the v10 fit; its generated name
# is not a portable promise that every fit stores header bit 135 there.
set patterns [list \
    {*|cxl_io_rx_avst_parser_inst0|rx_st_hvalid_p} \
    {*|cxl_io_rx_avst_parser_inst0|rx_st_dvalid_p} \
    {*|cxl_io_rx_avst_parser_inst0|rx_st_passthrough_p} \
    {*|pdecode1|p_status0*} \
    {*|pdecode1|p_opcode0_i*} \
    {*|pdecode1|p_slcfgwr1} \
    {*|pdecode1|p_slcfgrd1} \
    {*|gtihq1|hq_hdrout*_i*} \
    {*|gtihq1|rxhdr_*|*|ram_block2a135*} \
    {*|gti1|pp_qc_hdr*} \
    {*|gticpctl1|block_p_controls_q} \
    {*|gterrlog1|*malformed*} \
    {*|gterrlog1|*ecrcerr*} \
    {*|cmb_pf0_regs_2_rdl|p_TLP_flop_malformed} \
    {*|cmb_pf0_regs_2_rdl|p_TLP_flop_ECRC_err}]
set seen [dict create]
try {
    foreach pattern $patterns {
        set matches [get_registers -nowarn $pattern]
        if {[get_collection_size $matches] == 0} {
            puts $edges "$pattern\tmissing_seed\tNOT_PROOF_OF_DISCONNECTION"
        }
        foreach_in_collection reg $matches {
            set name [get_register_info -name $reg]
            if {$pattern eq {*|gtihq1|hq_hdrout*_i*} &&
                ![regexp {\|hq_hdrout[01]_i\[135\](~.*)?$} $name]} {continue}
            if {$pattern eq {*|gti1|pp_qc_hdr*} &&
                ![regexp {\|pp_qc_hdr\[135\](~.*)?$} $name]} {continue}
            if {[dict exists $seen $name]} {continue}
            dict set seen $name 1
            set clocks [get_clocks -nowarn -of_objects $reg]
            set domains {}; set periods {}; set targets {}
            foreach_in_collection clock $clocks {
                lappend domains [get_clock_info -name $clock]
                lappend periods [get_clock_info -period $clock]
                foreach_in_collection target [get_clock_info -targets $clock] {
                    lappend targets [get_node_info -name $target]
                }
            }
            set count [get_collection_size $clocks]
            set qualification unresolved_clock
            if {$count == 1 && [llength $targets] == 1} {
                set qualification single_clock_candidate_only
            }
            set alias [regsub {~.*$} $name {}]
            puts $registers "$name\t$alias\t$count\t[join $domains {;}]\t[join $periods {;}]\t[join $targets {;}]\t$qualification"
            foreach direction {fanin fanout} {
                if {$direction eq "fanin"} {
                    set nodes [get_fanins -synch $reg]
                } else {
                    set nodes [get_fanouts $reg]
                }
                if {[get_collection_size $nodes] == 0} {
                    puts $edges "$name\t${direction}_empty_query\tNOT_PROOF_OF_DISCONNECTION"
                }
                foreach_in_collection node $nodes {
                    puts $edges "$name\t$direction\t[get_node_info -name $node]"
                }
            }
        }
    }
    if {[dict size $seen] == 0} {error "no matching error-path registers"}
    puts "CFG_ERROR_PATH: [dict size $seen] seeds; connectivity only, no hardware changes"
} finally {
    close $registers
    close $edges
    delete_timing_netlist
    project_close
}
}
if {[llength $quartus(args)] != 3} {
    error "usage: project revision fresh-output-prefix"
}
inventory_cfg_error_path {*}$quartus(args)
