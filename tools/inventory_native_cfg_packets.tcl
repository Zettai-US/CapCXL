# Passive post-fit inventory. Names and clock membership are not packet proof.
load_package project
load_package sdc
if {[llength $quartus(args)] != 3} {
    error "usage: project revision new-output.tsv"
}
lassign $quartus(args) project revision output
if {[file exists $output]} {error "refusing to overwrite inventory evidence"}
project_open $project -revision $revision
create_timing_netlist
read_sdc
update_timing_netlist
set fd [open $output w]
puts $fd "candidate_group\tphysical_register\trtl_alias\tclock_count\tclock_domains\tperiods_ns\tclock_targets\tqualification"
set seen [dict create]
set patterns [list \
    native_tx_snapshot {*|u_native_tx_observer|*} \
    native_rx_candidate {*|u_rnr_cxl_ehp_wrapper|rx_st*} \
    native_tx_candidate {*|tx_hdr_data_fifos_inst|*hdr*} \
    native_tx_candidate {*|tx_hdr_data_fifos_inst|*header*} \
    native_tx_candidate {*|tx_hdr_data_fifos_inst|core_tx_st*} \
    native_tx_candidate {*|tx_hdr_data_fifos_inst|*ready*} \
    cfg_decode_candidate {*|pdecode1|*} \
    cfg_response_candidate {*|pcfgwrite1|*} \
    cfg_response_candidate {*|cmb2avst_slave|*} \
    receive_fifo_candidate {*|rx_hdr_data_fifos_inst|pld_if_i_ff.rx_st_*_s0_o*} \
    receive_fifo_candidate {*|rx_core_fifos_logic*.rx_core_fifos|cmb_rx*} \
    receive_queue_candidate {*|gtihq1|hq_hdrout*} \
    receive_queue_candidate {*|gtihq1|load_prefetch*} \
    receive_queue_candidate {*|gticpctl1|UNLOAD*} \
    receive_queue_candidate {*|gticpctl1|sq_lookup_ready*} \
    receive_queue_candidate {*|gticpctl1|block_p_controls_q} \
    receive_error_candidate {*|error_intf_arbiter_inst|err_*} \
    receive_error_candidate {*|gt_hiperrlog1|*malformed*} \
    receive_error_candidate {*|gt_hiperrlog1|*ecrcerr*} \
    receive_error_candidate {*|cmb_pf0_regs_2_rdl|p_TLP_flop_malformed} \
    receive_error_candidate {*|cmb_pf0_regs_2_rdl|p_TLP_flop_ECRC_err} \
    internal_cfg_token_candidate {*|pci_cfg*} \
    internal_cfg_token_candidate {*|p0_pci_cfg*}]
try {
    foreach {group pattern} $patterns {
        foreach_in_collection reg [get_registers -nowarn $pattern] {
            set name [get_register_info -name $reg]
            if {[dict exists $seen $name]} {continue}
            dict set seen $name 1
            set clocks [get_clocks -nowarn -of_objects $reg]
            set domains {}
            set periods {}
            set targets {}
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
            set alias [regsub {~.*$} $name ""]
            puts $fd "$group\t$name\t$alias\t$count\t[join $domains {;}]\t[join $periods {;}]\t[join $targets {;}]\t$qualification"
        }
    }
    puts "NATIVE_CFG_INVENTORY: [dict size $seen] physical registers; not a fitted capture or a decoded transaction"
    if {[dict size $seen] == 0} {error "no native configuration packet candidates"}
} finally {
    close $fd
    delete_timing_netlist
    project_close
}
