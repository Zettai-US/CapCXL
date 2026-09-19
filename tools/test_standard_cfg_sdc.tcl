proc get_registers {args} {
    if {[string match {*pf1*} [lindex $args end]]} {
        if {$::mode eq "pf1"} {return {unexpected-pf1}}
        return {}
    }
    if {$::mode eq "por"} {return {}}
    return {por-register}
}
proc get_collection_size {collection} {llength $collection}
proc get_pin_info {option pin} {return $pin}
proc foreach_in_collection {var collection body} {
    uplevel 1 [list foreach $var $collection $body]
}
proc get_pins {args} {
    set pins {{u_cfg_detail_pf0|reset_release[0]|clrn} {u_cfg_detail_pf0|reset_release[1]|clrn}}
    if {$::mode eq "duplicate"} {lappend pins {u_cfg_detail_pf0|reset_release[1]~SynDup|clrn}}
    if {$::mode eq "missing"} {set pins [lrange $pins 0 0]}
    if {$::mode eq "data"} {lappend pins {u_cfg_detail_pf0|reset_release[1]|d}}
    if {$::mode eq "unexpected"} {lappend pins {u_cfg_detail_pf0|reset_release[0]~SynDup|clrn}}
    return $pins
}
proc set_false_path {args} {lappend ::exceptions $args}
set sdc [file join [file dirname [info script]] .. constraints capcxl_standard_cfg.sdc]
foreach mode {normal duplicate} {
    set exceptions {}
    source $sdc
    if {[llength $exceptions] != 1} {error "Expected only one PF0 exception"}
    foreach pin [lindex [lindex $exceptions 0] 3] {
        if {![string match {*pf0*|clrn} $pin]} {error "Non-PF0 clear excepted"}
    }
}
foreach mode {pf1 por missing data unexpected} {
    if {![catch {source $sdc}]} {error "Invalid $mode topology accepted"}
}
puts "PASS: PF0-only clear whitelist; inactive PF1, POR and release topology enforced"
