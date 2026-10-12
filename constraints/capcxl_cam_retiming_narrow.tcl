# Fitted CAM registers reside in these subtrees, not the sibling core-clock
# CXL.io parser. Iteration 3's broad cxl_io_cfg_inst guard removed the CAM
# extension but prevented retiming of the parser's five-level critical path.
# Narrow the same physical restriction; no clock/SDC exception is changed.
set capcxl_camguard_sip {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top}
set_instance_assignment -name ALLOW_REGISTER_RETIMING OFF -to ${capcxl_camguard_sip}|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|
set_instance_assignment -name ALLOW_REGISTER_RETIMING OFF -to ${capcxl_camguard_sip}|cxl_memexp_sip_inst|cxl_io_cfg_inst|avmm_interconnect_inst|
set_instance_assignment -name ALLOW_REGISTER_RETIMING OFF -to ${capcxl_camguard_sip}|cxl_memexp_sip_inst|cxl_reset_ctrl|
set_instance_assignment -name ALLOW_REGISTER_RETIMING OFF -to ${capcxl_camguard_sip}|gen_clkrst|
unset capcxl_camguard_sip

# The routed main candidate has a -0.037 ns path from this asynchronous-reset
# register to a distant interceptor state register. Physical duplication
# preserves exact pause timing while allowing local copies near each consumer.
set_instance_assignment -name DUPLICATE_REGISTER 8 -to {u_capcxl|u_csr_fabric|u_router|memory_pause}
