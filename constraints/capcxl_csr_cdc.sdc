# Bundled request/response data remains stable through a three-stage toggle
# handshake. Constrain physical bus delay/skew even across async clock groups.
foreach {capcxl_csr_src capcxl_csr_dst} {
  request_hold_q request_capture_q
  response_hold_q response_capture_q
} {
  set capcxl_csr_from [get_registers -nowarn "*u_cafu_cdc|${capcxl_csr_src}\[*\]"]
  set capcxl_csr_to [get_registers -nowarn "*u_cafu_cdc|${capcxl_csr_dst}\[*\]"]
  if {[get_collection_size $capcxl_csr_from] && [get_collection_size $capcxl_csr_to]} {
    set_data_delay -from $capcxl_csr_from -to $capcxl_csr_to \
      -get_value_from_clock_period dst_clock_period -value_multiplier 1.0
    set_max_skew -from $capcxl_csr_from -to $capcxl_csr_to \
      -get_skew_value_from_clock_period min_clock_period -skew_value_multiplier 0.5
  }
}

# Exception only on the external assertion pins of reset synchronizers;
# released resets and all functional paths remain timed.
set capcxl_csr_reset_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_cafu_cdc|u_src_reset_sync|sync_ff*|clrn *u_cafu_cdc|u_src_reset_sync|release_q*|clrn *u_cafu_cdc|u_dst_reset_sync|sync_ff*|clrn *u_cafu_cdc|u_dst_reset_sync|release_q*|clrn *u_csr_fabric|u_cfg_reset_sync|sync_ff*|clrn *u_csr_fabric|u_cfg_reset_sync|release_q*|clrn *u_cafu_guard|u_reset_sync|sync_ff*|clrn *u_cafu_guard|u_reset_sync|release_q*|clrn}]
if {[get_collection_size $capcxl_csr_reset_pins]} {
  set_false_path -to $capcxl_csr_reset_pins
}
