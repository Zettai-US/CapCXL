# Configuration POR asserts asynchronously. Each detail monitor releases its
# reset through two native-clock flops; their stage-to-stage path stays timed.
set cfg_por_sources [get_registers -nowarn {*u_capcxl|trace_por_count*}]
if {[get_collection_size $cfg_por_sources] == 0} {
    error "Configuration trace POR source not found"
}
foreach pf {0 1} {
    set targets [get_pins -compatibility_mode -nocase -nowarn \
        "*u_cfg_detail_pf${pf}|reset_release*|clrn"]
    set stages {}
    foreach_in_collection pin $targets {
        set name [get_pin_info -name $pin]
        # The post-synthesis pin query proves one optional tap copy of stage 1.
        # Only asynchronous clear pins are excepted, never the copy's D/clock.
        if {![regexp {\|reset_release\[([01])\](~SynDup)?\|clrn$} $name unused stage duplicate] ||
                ($duplicate ne "" && $stage ne "1")} {
            error "Unexpected detail reset-release clear pin: $name"
        }
        lappend stages "${stage}${duplicate}"
    }
    if {[lsort $stages] ni {{0 1} {0 1 1~SynDup}}} {
        error "Expected detail PF${pf} stages 0/1 and optional stage-1 observation copy; found $stages"
    }
    set_false_path -from $cfg_por_sources -to $targets
}
