create_clock -name core_clk -period 2.222222 [get_ports clk]
derive_clock_uncertainty
# Only the exterior of the registered shell is excluded.
set_false_path -from [remove_from_collection [all_inputs] [get_ports clk]]
set_false_path -to [all_outputs]
