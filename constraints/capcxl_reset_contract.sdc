# mc_top's request FIFO is a generated dual-clock FIFO whose reset input is
# explicitly asynchronous. Its internal reset release is synchronized by the
# generated DCFIFO implementation, so recovery/removal checks on the internal
# asynchronous-clear pins are not synchronous timing paths.
set capcxl_reset_sync_aclr_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_capcxl_reset_sync*sync_ff*|clrn *u_capcxl_reset_sync*release_q*|clrn}]

if {[llength $capcxl_reset_sync_aclr_pins]} {
  set_false_path -to $capcxl_reset_sync_aclr_pins
}

# Keep recovery/removal checks from final release registers to consumers timed.
# Synchronizing release removes metastability at the source; it does not make
# downstream reset distribution delay exempt from the destination clock.

set capcxl_reqfifo_aclr_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_mc_top*inst_cdc_reqfifo*reqfifo_inst*dcfifo_component*|clrn}]

if {[llength $capcxl_reqfifo_aclr_pins]} {
  set_false_path -to $capcxl_reqfifo_aclr_pins
}

# Both generated response FIFOs enable write_aclr_synch. Their raw ACLR
# arrives from ipclk, while the wraclr release synchronizer runs on emifclk.
# Exclude only the asynchronous-clear inputs of that synchronizer. Its
# synchronous output and all functional FIFO reset consumers remain timed.
set capcxl_rspfifo_reset_sync_aclr_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_mc_top*inst_rspfifo_bchan*dcfifo_component*|wraclr|*|clrn *u_mc_top*inst_rspfifo_rchan*dcfifo_component*|wraclr|*|clrn}]

if {[llength $capcxl_rspfifo_reset_sync_aclr_pins]} {
  set_false_path -to $capcxl_rspfifo_reset_sync_aclr_pins
}
