# The compact read-control image retains only the PF0 detail monitor.
# Require the inactive PF1 monitor to be fully removed, not silently excepted.
set capcxl_por [get_registers -nowarn {*u_capcxl|trace_por_count*}]
if {[get_collection_size $capcxl_por] == 0} {error "Configuration trace POR source not found"}
set capcxl_inactive [get_registers -nowarn {*u_cfg_detail_pf1|*}]
if {[get_collection_size $capcxl_inactive] != 0} {
    error "Unexpected retained PF1 detail monitor in PF0-only image"
}
set capcxl_targets [get_pins -compatibility_mode -nocase -nowarn \
    {*u_cfg_detail_pf0|reset_release*|clrn}]
set capcxl_stages {}
foreach_in_collection capcxl_pin $capcxl_targets {
    set capcxl_name [get_pin_info -name $capcxl_pin]
    if {![regexp {\|reset_release\[([01])\](~SynDup)?\|clrn$} \
            $capcxl_name capcxl_unused capcxl_stage capcxl_duplicate] ||
            ($capcxl_duplicate ne "" && $capcxl_stage ne "1")} {
        error "Unexpected PF0 reset-release clear pin: $capcxl_name"
    }
    lappend capcxl_stages "${capcxl_stage}${capcxl_duplicate}"
}
if {[lsort $capcxl_stages] ni {{0 1} {0 1 1~SynDup}}} {
    error "Expected PF0 reset stages 0/1 and optional stage-1 copy; found $capcxl_stages"
}
# Only POR-to-asynchronous-clear paths; D, clock and release stages stay timed.
set_false_path -from $capcxl_por -to $capcxl_targets
