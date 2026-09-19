load_package stp
if {[llength $quartus(args)] != 1} {error "usage: input.stp"}
open_session -name [lindex $quartus(args) 0]
close_session
puts "PASS: STP session parsed; hardware trigger behavior remains unverified"
