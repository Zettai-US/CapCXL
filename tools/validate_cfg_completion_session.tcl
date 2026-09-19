load_package stp
if {[llength $quartus(args)] != 1} {
    error "usage: quartus_stp -t validate_cfg_completion_session.tcl input.stp"
}
open_session -name [lindex $quartus(args) 0]
puts "PASS: Quartus opened the session; this does not prove tap connectivity."
close_session
