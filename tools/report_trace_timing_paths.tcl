load_package project
load_package sdc
project_open ia780i_type3_trace -revision ia780i_type3_trace_bbrev1
create_timing_netlist
read_sdc
update_timing_netlist
report_timing -setup -npaths 3 -detail full_path -file logs/trace_worst_setup.rpt
report_timing -recovery -npaths 3 -detail full_path -file logs/trace_worst_recovery.rpt
delete_timing_netlist
project_close
