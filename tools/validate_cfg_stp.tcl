load_package stp
if {[llength $quartus(args)] != 1} {error "usage: input.stp"}
set fd [file tempfile scratch]
close $fd
file delete $scratch
append scratch .stp
try {
    # close_session writes GUI metadata, even for a parse-only invocation.
    file copy [lindex $quartus(args) 0] $scratch
    open_session -name $scratch
    close_session
} finally {
    file delete -force $scratch
}
puts "PASS: STP session parsed; hardware trigger behavior remains unverified"
