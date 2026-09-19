load_package project
load_package sdc

proc inventory_internal_cfg {capcxl_project capcxl_revision capcxl_output} {
    project_open $capcxl_project -revision $capcxl_revision
    create_timing_netlist
    read_sdc
    update_timing_netlist
    set capcxl_scope {*|cxl_io_cfg_inst|*}
    set capcxl_patterns [list \
        {*|cmb_avmm_master_inst|*} \
        {*|cmb_avmm_slave_inst|*} \
        {*|pcfgwrite1|*} \
        {*|pcfgrdrdy1|*} \
        {*|punit|rdl_*} \
        {*|pdecode1|p_slcfg*} \
        {*|pdecode1|p_3gio*} \
        {*|pmirror1|SB_ReqQue_ps*} \
        {*|pmirror1|SB_Req_Timer_q*} \
        {*|pmirror1|psbm_data_valid_f*} \
        {*|pmirror1|mreg_irdy_q*} \
        {*|pmirror1|p_Start_*Lookup_q*} \
        {*|pmirror1|sideband_RdOp_inPrg_q*} \
        {*|ctrl_stat_regs|*BAR2*} \
        {*|cmb2avst_slave|cmb2avst_slave|*} \
        {*|tx_hdr_data_fifos_inst|core_tx_st_hvalid*} \
        {*|tx_hdr_data_fifos_inst|core_tx_st_sop*} \
        {*|tx_hdr_data_fifos_inst|core_tx_st_eop*} \
        {*|tx_hdr_data_fifos_inst|tx_st_ready_o_f*} \
        {*|tx_hdr_data_fifos_inst|pld_crd_check*} \
        {*|tx_hdr_data_fifos_inst|crd_check_done*}]
    set capcxl_fd [open $capcxl_output w]
    puts $capcxl_fd "candidate_group\tphysical_register\trtl_alias\tclock_count\tclock_domains\tperiods_ns\tclock_targets\tqualification"
    set capcxl_seen [dict create]
    foreach capcxl_pattern $capcxl_patterns {
        foreach_in_collection capcxl_reg [get_registers -nowarn $capcxl_pattern] {
            set capcxl_name [get_register_info -name $capcxl_reg]
            if {![string match $capcxl_scope $capcxl_name]} {continue}
            if {[dict exists $capcxl_seen $capcxl_name]} {continue}
            dict set capcxl_seen $capcxl_name 1
            set capcxl_clocks [get_clocks -nowarn -of_objects $capcxl_reg]
            set capcxl_domains {}
            set capcxl_periods {}
            set capcxl_targets {}
            foreach_in_collection capcxl_clock $capcxl_clocks {
                lappend capcxl_domains [get_clock_info -name $capcxl_clock]
                lappend capcxl_periods [get_clock_info -period $capcxl_clock]
                foreach_in_collection capcxl_target [get_clock_info -targets $capcxl_clock] {
                    lappend capcxl_targets [get_node_info -name $capcxl_target]
                }
            }
            set capcxl_count [get_collection_size $capcxl_clocks]
            set capcxl_qualification unresolved_clock
            if {$capcxl_count == 1 && [llength $capcxl_targets] == 1} {
                set capcxl_qualification single_clock_candidate_only
            }
            set capcxl_alias [regsub {~.*$} $capcxl_name ""]
            puts $capcxl_fd "internal_cfg_candidate\t$capcxl_name\t$capcxl_alias\t$capcxl_count\t[join $capcxl_domains {;}]\t[join $capcxl_periods {;}]\t[join $capcxl_targets {;}]\t$capcxl_qualification"
        }
    }
    close $capcxl_fd
    if {[dict size $capcxl_seen] == 0} {error "no internal configuration candidates in compiled netlist"}

    set capcxl_fd [open ${capcxl_output}.edges.tsv w]
    puts $capcxl_fd "seed\tdirection\tendpoint"
    set capcxl_seeds [list \
        {*|pdecode1|p_slcfgrd1} \
        {*|pdecode1|p_slcfgwr1} \
        {*|punit|rdl_rd_req_f.valid} \
        {*|punit|rdl_wr_req_f.valid} \
        {*|pcfgwrite1|BPcrdy_q} \
        {*|pcfgrdrdy1|PQcfgrdy} \
        {*|cmb_avmm_master_inst|psbm_write_done} \
        {*|cmb_avmm_master_inst|psbm_read_done} \
        {*|cmb_avmm_master_inst|state.WRITE} \
        {*|cmb_avmm_master_inst|state.CMPL}]
    foreach capcxl_pattern $capcxl_seeds {
        set capcxl_matches 0
        foreach_in_collection capcxl_reg [get_registers -nowarn $capcxl_pattern] {
            set capcxl_name [get_register_info -name $capcxl_reg]
            if {![string match $capcxl_scope $capcxl_name]} {continue}
            incr capcxl_matches
            puts $capcxl_fd "$capcxl_name\tseed\t$capcxl_name"
            foreach capcxl_edge [get_node_info -fanout_edges $capcxl_reg] {
                set capcxl_dst [get_edge_info -dst $capcxl_edge]
                puts $capcxl_fd "$capcxl_name\tdirect_fanout_[get_edge_info -type $capcxl_edge]\t[get_node_info -name $capcxl_dst]"
            }
            foreach capcxl_direction {fanin fanout} {
                if {$capcxl_direction eq "fanin"} {
                    set capcxl_nodes [get_fanins -synch $capcxl_reg]
                } else {
                    # The timing model's register-to-Q edge is asynchronous;
                    # restricting traversal to synchronous edges stops here.
                    set capcxl_nodes [get_fanouts [get_registers -nowarn $capcxl_pattern]]
                }
                if {[get_collection_size $capcxl_nodes] == 0} {
                    puts $capcxl_fd "$capcxl_name\t${capcxl_direction}_empty_query\tNOT_PROOF_OF_DISCONNECTION"
                }
                foreach_in_collection capcxl_node $capcxl_nodes {
                    puts $capcxl_fd "$capcxl_name\t$capcxl_direction\t[get_node_info -name $capcxl_node]"
                }
            }
        }
        if {$capcxl_matches == 0} {
            puts $capcxl_fd "$capcxl_pattern\tmissing_seed\tNOT_PROOF_OF_DISCONNECTION"
        }
    }
    close $capcxl_fd
    delete_timing_netlist
    project_close
    puts "Internal configuration candidates: [dict size $capcxl_seen]; compiled connectivity only, not a captured transaction."
}

if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
inventory_internal_cfg {*}$quartus(args)
