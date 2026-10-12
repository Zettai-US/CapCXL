# Bound PF1 BAR0-3-valid inputs in all four CXL parser instances to one
# destination period. Reset gating changes native CDC classification between
# fits, so constrain the full explicit family rather than baseline endpoints.
# Preserve both register stages and existing exceptions. These bounds repair
# missing data-delay constraints, not the vendor reset/mixed-clock logic.
# Never reduce chain length to suppress the CDC-50102 advisory.
set capcxl_bar_root {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst}
set capcxl_bar_reg_root {cxl_io_wrapper_inst|cxl_io_top_inst|cmb_cores[0].cmb_core_inst|ppgtran|punit|ctrl_stat_regs|cmb_pf1_regs_2_rdl}
set capcxl_bar_cdc_pairs {}
set capcxl_bar_cdc_ids {}
foreach parser {0 1 2 3} {
    set parser_root "${capcxl_bar_root}|cxl_io_rx_avst_parser_multiseg_top|cxl_io_rx_avst_parser_inst${parser}"
    foreach bar {0 1 2 3} {
        set src [get_registers -nowarn "${capcxl_bar_root}|${capcxl_bar_reg_root}|cmb_pf1_bar${bar}_valid"]
        set dst [get_registers -nowarn "${parser_root}|pf1_bar${bar}_valid_sync1"]
        set next_stage [get_registers -nowarn "${parser_root}|pf1_bar${bar}_valid_sync2"]
        if {[get_collection_size $src] != 1 || [get_collection_size $dst] != 1 || [get_collection_size $next_stage] != 1} {
            error "CapCXL parser $parser BAR $bar CDC topology changed; re-audit both synchronization stages."
        }
        set_data_delay -from $src -to $dst -get_value_from_clock_period dst_clock_period -value_multiplier 1.0
        lappend capcxl_bar_cdc_pairs [list $src $dst $next_stage]
        lappend capcxl_bar_cdc_ids "${parser}:${bar}"
    }
}
