load_package sdc
foreach capcxl_command {get_fanouts get_node_info get_edge_info} {
    puts "API: $capcxl_command"
    puts [$capcxl_command -long_help]
}
