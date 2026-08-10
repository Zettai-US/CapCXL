# mc_top's request FIFO is a generated dual-clock FIFO whose reset input is
# explicitly asynchronous. Its internal reset release is synchronized by the
# generated DCFIFO implementation, so recovery/removal checks on the internal
# asynchronous-clear pins are not synchronous timing paths.
set capcxl_reset_sync_aclr_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_capcxl_reset_sync*sync_ff*|clrn}]

if {[llength $capcxl_reset_sync_aclr_pins]} {
  set_false_path -to $capcxl_reset_sync_aclr_pins
}

# sync_ff[2] is the single synchronous reset-release source. Its only fanout is
# downstream asynchronous-clear pins, which deliberately remain asserted until
# a clocked, metastability-filtered release has crossed the synchronizer.
set capcxl_sync_release_reg [get_registers -nocase -nowarn \
  {*u_capcxl_reset_sync*sync_ff[2]*}]

if {[llength $capcxl_sync_release_reg]} {
  set_false_path -from $capcxl_sync_release_reg
}

set capcxl_reqfifo_aclr_pins [get_pins -compatibility_mode -nocase -nowarn \
  {*u_mc_top*inst_cdc_reqfifo*reqfifo_inst*dcfifo_component*|clrn}]

if {[llength $capcxl_reqfifo_aclr_pins]} {
  set_false_path -to $capcxl_reqfifo_aclr_pins
}
