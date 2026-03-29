package require -exact qsys 23.0
load_system pcie8x8x.qsys
set_instance_parameter_value pcie8x8x_intel_pcie_rtile_mcdma_0 top_topology_hwtcl {Gen5 2x8, Interface - 512 bit}
save_system
