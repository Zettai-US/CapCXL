# Validate the exception whitelist without a timing netlist or board access.
set sdc [file join [file dirname [info script]] .. constraints capcxl_cfg_completion.sdc]
set mode original
set exceptions {}
proc get_registers {args} {return {por-register}}
proc get_collection_size {objects} {return [llength $objects]}
proc get_pin_info {option pin} {return $pin}
proc foreach_in_collection {variable collection body} {
    upvar 1 $variable object
    foreach object $collection {uplevel 1 $body}
}
proc get_pins {args} {
    regexp {u_cfg_detail_pf([01])} [lindex $args end] unused pf
    set pins [list [format {u_capcxl|u_cfg_detail_pf%s|reset_release[0]|clrn} $pf]]
    if {$::mode ne "missing"} {
        lappend pins [format {u_capcxl|u_cfg_detail_pf%s|reset_release[1]|clrn} $pf]
    }
    if {$::mode eq "duplicate"} {
        lappend pins [format {u_capcxl|u_cfg_detail_pf%s|reset_release[1]~SynDup|clrn} $pf]
    } elseif {$::mode eq "unexpected"} {
        lappend pins [format {u_capcxl|u_cfg_detail_pf%s|reset_release[0]~SynDup|clrn} $pf]
    } elseif {$::mode eq "data"} {
        lappend pins [format {u_capcxl|u_cfg_detail_pf%s|reset_release[1]|d} $pf]
    }
    return $pins
}
proc set_false_path {args} {lappend ::exceptions $args}
foreach mode {original duplicate} {
    set exceptions {}
    source $sdc
    if {[llength $exceptions] != 2} {error "missing per-PF exceptions"}
    foreach exception $exceptions {
        if {[lindex $exception 1] ne "por-register"} {error "wrong reset source"}
        set expected [expr {$mode eq "duplicate" ? 3 : 2}]
        if {[llength [lindex $exception 3]] != $expected} {error "wrong clear-pin count"}
        foreach pin [lindex $exception 3] {
            if {![string match {*|clrn} $pin]} {error "non-clear pin excepted"}
        }
    }
}
foreach mode {missing unexpected data} {
    if {![catch {source $sdc}]} {error "invalid $mode topology was accepted"}
}
puts "PASS: original and verified stage-1 copy accepted; missing/unexpected/data pins rejected"
