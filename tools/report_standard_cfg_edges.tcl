load_package project
load_package sdc
proc report_standard_cfg_edges {capcxl_project capcxl_revision capcxl_output} {
    project_open $capcxl_project -revision $capcxl_revision
    create_timing_netlist
    read_sdc
    update_timing_netlist
    set capcxl_fd [open $capcxl_output w]
    puts $capcxl_fd "seed\tdirection\tendpoint"
    set capcxl_patterns [list \
        {*p0_csb2wire_inst|avmm_inst|pld_avmm_req_valid} \
        {*p0_csb2wire_inst|avmm_inst|int_mmio_writedone} \
        {*p0_csb2wire_inst|avmm_inst|int_mmio_readdatavalid} \
        {*p0_csb2wire_inst|avmm_inst|mmio_resp_pulse} \
        {*p0_csb2wire_inst|avmm_inst|csb_mstr_inst|msg_take} \
        {*p0_csb2wire_inst|cii_inst|cii_req_int} \
        {*p0_csb2wire_inst|cii_inst|ciicpl_mstr_valid} \
        {*p0_csb2wire_inst|cii_inst|ciicpl_mstr_inst|msg_take} \
        {*p0_csb2wire_inst|pcicfg_inst|pcicfgcpl_mstr_inst|ip_mmsg_pceom} \
        {*p0_csb2wire_inst|user_avmm_adapter_inst|write_reg}]
    foreach capcxl_pattern $capcxl_patterns {
        set capcxl_regs [get_registers -nowarn $capcxl_pattern]
        if {[get_collection_size $capcxl_regs] == 0} {error "missing seed $capcxl_pattern"}
        foreach_in_collection capcxl_reg $capcxl_regs {
            set capcxl_seed [get_register_info -name $capcxl_reg]
            puts $capcxl_fd "$capcxl_seed\tseed\t$capcxl_seed"
            foreach capcxl_direction {fanin fanout} {
                if {$capcxl_direction eq "fanin"} {
                    set capcxl_edges [get_fanins -synch $capcxl_reg]
                } else {
                    set capcxl_edges [get_fanouts -synch [list $capcxl_seed]]
                }
                if {[get_collection_size $capcxl_edges] == 0} {
                    puts $capcxl_fd "$capcxl_seed\t${capcxl_direction}_empty_query\tNOT_PROOF_OF_DISCONNECTION"
                }
                foreach_in_collection capcxl_endpoint $capcxl_edges {
                    puts $capcxl_fd "$capcxl_seed\t$capcxl_direction\t[get_node_info -name $capcxl_endpoint]"
                }
            }
        }
    }
    close $capcxl_fd
    delete_timing_netlist
    project_close
    puts "Configuration combinational connectivity exported; not a transaction or protocol proof."
}
if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
report_standard_cfg_edges {*}$quartus(args)
