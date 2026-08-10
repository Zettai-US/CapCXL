package require ::quartus::project
package require ::quartus::sta

set project_name ia780i_golden_top
set revision_name ia780i_golden_top_bbrev1

project_open -revision $revision_name $project_name
create_timing_netlist
read_sdc
update_timing_netlist

proc print_paths {kind} {
  set paths [get_timing_paths -npaths 20 -$kind]
  puts "CAPCXL_PATHS_BEGIN $kind [get_collection_size $paths]"
  foreach_in_collection path $paths {
    set from_node [get_node_info -name [get_path_info $path -from]]
    set to_node [get_node_info -name [get_path_info $path -to]]
    set slack [get_path_info $path -slack]
    puts "CAPCXL_PATH $kind $slack {$from_node} {$to_node}"
  }
  puts "CAPCXL_PATHS_END $kind"
}

set release_regs [get_registers -nocase -nowarn \
  {*u_capcxl_reset_sync*sync_ff[2]*}]
puts "CAPCXL_RELEASE_REGS [get_collection_size $release_regs]"
foreach_in_collection reg $release_regs {
  puts "CAPCXL_RELEASE_REG {[get_node_info -name $reg]}"
}

print_paths setup
print_paths recovery

delete_timing_netlist
project_close
