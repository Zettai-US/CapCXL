load_package stp
if {[llength $quartus(args)] != 2} {
    error "usage: quartus_stp -t normalize_cfg_completion.tcl input.stp output.stp"
}
lassign $quartus(args) input output
if {[file exists $output]} {error "refusing to overwrite $output"}
open_session -name $input
save_session -name $output
close_session
