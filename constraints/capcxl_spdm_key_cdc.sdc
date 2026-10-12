# The SPDM key is a bundled-data mailbox, not independently synchronized bits.
# Three request stages precede capture; bound the data to one destination
# period and its skew to half the smaller period. These physical constraints
# still apply across the vendor's asynchronous clock groups in Quartus25.1.
set capcxl_key_source [get_registers -nowarn {*u_spdm_key_cdc|key_hold_q[*]}]
set capcxl_key_destination [get_registers -nowarn {*u_spdm_key_cdc|dst_key[*]}]
if {[get_collection_size $capcxl_key_source] && [get_collection_size $capcxl_key_destination]} {
  set_data_delay -from $capcxl_key_source -to $capcxl_key_destination \
    -get_value_from_clock_period dst_clock_period -value_multiplier 1.0
  set_max_skew -from $capcxl_key_source -to $capcxl_key_destination \
    -get_skew_value_from_clock_period min_clock_period -skew_value_multiplier 0.5
}

# Only the external assertion pins of the two mailbox reset synchronizers are
# asynchronous. Their released outputs and functional reset consumers stay timed.
set capcxl_key_reset_sync_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_spdm_key_cdc|u_src_reset_sync|sync_ff*|clrn *u_spdm_key_cdc|u_src_reset_sync|release_q*|clrn *u_spdm_key_cdc|u_dst_reset_sync|sync_ff*|clrn *u_spdm_key_cdc|u_dst_reset_sync|release_q*|clrn}]
if {[get_collection_size $capcxl_key_reset_sync_pins]} {
  set_false_path -to $capcxl_key_reset_sync_pins
}
