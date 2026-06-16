package require -exact qsys 25.1

set inst intel_rtile_cxl_top_0
puts "before CXL_LANE_WIDTH=[get_instance_parameter_value $inst CXL_LANE_WIDTH]"
puts "before NUM_OF_SLICES=[get_instance_parameter_value $inst NUM_OF_SLICES]"
set_instance_parameter_value $inst NUM_OF_SLICES 2
puts "after NUM_OF_SLICES=[get_instance_parameter_value $inst NUM_OF_SLICES]"
save_system
