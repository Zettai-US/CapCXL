# Inspect the committed synthesis snapshot, not the fitter's working snapshot.
load_package project
load_package sdc
rename create_timing_netlist capcxl_create_timing_netlist
proc create_timing_netlist {} {capcxl_create_timing_netlist -post_syn}
source [file join [file dirname [info script]] report_cfg_sampling_clocks.tcl]
