package require ::quartus::project
package require ::quartus::sta
project_open ceu_read_timing
create_timing_netlist
read_sdc
update_timing_netlist
set out [open timing.tsv w]
puts $out "corner	check	slack_ns	from	to	has_violation"
foreach_in_collection condition [get_available_operating_conditions] {
 set corner [get_operating_conditions_info $condition -name]
 set_operating_conditions $condition
 update_timing_netlist
 foreach kind {setup hold recovery removal} {
  if {[get_operating_conditions_info $condition -is_hold_only] && ($kind eq "setup" || $kind eq "recovery")} {continue}
  set violated [get_collection_size [get_timing_paths -npaths 1 -$kind -less_than_slack 0]]
  foreach_in_collection path [get_timing_paths -npaths 30 -$kind] {
   puts $out [join [list $corner $kind [get_path_info $path -slack] [get_node_info -name [get_path_info $path -from]] [get_node_info -name [get_path_info $path -to]] $violated] "	"]
  }
  report_timing -$kind -npaths 10 -detail full_path -file "${corner}_${kind}.rpt"
 }
}
close $out
report_ucp -file unconstrained.rpt
report_clocks -file clocks.rpt
delete_timing_netlist
project_close
