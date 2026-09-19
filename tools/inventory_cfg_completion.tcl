load_package project
load_package sdc
if {$argc != 3} {error "usage: project revision output.tsv"}
project_open [lindex $argv 0] -revision [lindex $argv 1]
create_timing_netlist
read_sdc
update_timing_netlist
set fd [open [lindex $argv 2] w]
puts $fd "stage\tnode\tclock_input\tclock_domain\tperiod_ns\tnetlist_alias"
set counts [dict create]
foreach_in_collection reg [get_registers -nowarn {*cxl_io_cfg_inst|* *u_cfg_detail* *u_cfg_trace_pf*} ] {
    set name [get_register_info -name $reg]
    set stage ""
    if {[regexp {\|rx_st_(hdr|hvalid|data|dvalid|sop|eop)_o} $name]} {set stage rx_parser}
    if {[regexp {\|pdecode1\|(p_(tag|addr|3gioaddr|opcode|data|status|rdy|crdy|cmdld|slcfg|befunc|cfg_retry|ep|last|done)|PQ(tag|cmdld|wr_rd)|RDYCNTRL_ps|PGrdy)} $name]} {set stage request_decode}
    if {[regexp {\|punit\|(rdl_wr_req_f|mreg_|SB_ReqQue_)} $name]} {set stage cfg_register_access}
    if {[string match {*|pcfgwrite1|*} $name]} {set stage cfg_write}
    if {[string match {*|pcfgrdrdy1|*} $name]} {set stage cfg_response}
    if {[regexp {\|gto1\|gtopf1\|(m_tag_pkt|p_tag_int|pf_hq_hdr|pf_gto_tx_|.*[Cc]pl.*|.*[Cc]fg.*|.*[Rr]dy.*|.*[Vv]ld.*)} $name]} {set stage completion_build}
    if {[regexp {\|a_arbiter1\|(ATL|cfg_wr_data_rdy|AP_abort_tcomplete|AGaddrld|qx_take_tgt_q)} $name]} {set stage completion_arbiter}
    if {[regexp {\|qsunit\|.*(QAt|PQcfg_pMir_CplSt|TARGETEMPTY_ps|TGPREADY_ps|TGPDATAQCTRL_ps)} $name]} {set stage completion_queue}
    if {[regexp {\|tx_side_inst\|tx_hdr_data_fifos_inst\|.*\|(out_tx_st_hdr_s[02]_i|.*(empty|full|rdreq|wrreq|valid|hvalid|sop|eop).*)} $name]} {set stage tx_fifo}
    if {[regexp {\|tx_crd_lmt_inst\|(pld_cpl_[hd]_crd|.*(ready|valid).*)} $name]} {set stage tx_credit}
    if {[regexp {\|cxl_io_avst_merger_ch[0-3]\|(tx_st_hdr\[|tx_st_hvalid|tx_st_sop|tx_st_eop|.*ready|mrrIP_tx_st_hvalid|mrrIP_tx_st_sop)} $name]} {set stage tx_hip_boundary}
    if {[regexp {\|(ip2usr_serr_out_d|brdg_aermsg_(header|uncorrectable_valid|correctable_valid))} $name]} {set stage error}
    if {[string match {*u_cfg_detail*} $name]} {set stage user_avmm_detail}
    if {[string match {*u_cfg_trace_pf*} $name]} {set stage user_avmm_stats}
    if {$stage eq ""} {continue}
    set clocks [get_clocks -nowarn -of_objects $reg]
    if {[get_collection_size $clocks] != 1} {error "Ambiguous/no clock domain for $name"}
    foreach_in_collection clock $clocks {
        set domain [get_clock_info -name $clock]
        set period [get_clock_info -period $clock]
        set sources {}
        foreach_in_collection target [get_clock_info -targets $clock] {
            lappend sources [get_node_info -name $target]
        }
    }
    if {[llength $sources] != 1} {error "Ambiguous/no capture clock target for $name: $sources"}
    # Physical optimization suffixes are not RTL net names. Keep provenance so
    # Quartus must resolve each classic tap in the new instrumented compilation.
    set signal [regsub {~.*$} $name ""]
    puts $fd "$stage\t$signal\t[lindex $sources 0]\t$domain\t$period\t$name"
    dict incr counts $stage
}
close $fd
puts "Selected stage counts: $counts"
delete_timing_netlist
project_close
