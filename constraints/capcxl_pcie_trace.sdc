# Only asynchronous inputs of explicitly named diagnostic synchronizers.
# This does not cut any CXL data path or any synchronizer's second stage.
set trace_sync_targets 0
foreach stage {freeze_sync\[0\] rearm_sync\[0\] debug_sync\[0\] ref_rearm_sync\[0\] hb_sync\[0\] lost_sync\[0\] ptr_sync1* count_sync1* meta_sync1* fall_time_sync1* lost_time_sync1* result_sync1* ref_state_sync1* levels_sync1* debug_addr_sync1* config_stats_sync1* config_ack_sync1*} {
    set targets [get_registers -nowarn "*u_pcie_trace|*u_recorder|$stage"]
    if {[get_collection_size $targets] > 0} {
        set_false_path -to $targets
        incr trace_sync_targets [get_collection_size $targets]
    }
}
set level_targets [get_registers -nowarn {*trace_capture_levels_sync1*}]
if {[get_collection_size $level_targets] == 0} {error "Trace level synchronizer not found"}
set_false_path -to $level_targets
set stats_req_targets [get_registers -nowarn {*u_cfg_trace_pf0|snapshot_req_sync[0] *u_cfg_trace_pf1|snapshot_req_sync[0]}]
if {[get_collection_size $stats_req_targets] != 2} {
    error "Both AVMM snapshot request synchronizers must be present"
}
set_false_path -to $stats_req_targets
# POR assertion is asynchronous; only its reset-release flops are excepted.
# Stage-to-stage and synchronized reset recovery/removal remain timed.
set por_sources [get_registers -nowarn {*trace_por_count*}]
set release_targets [get_registers -nowarn {*u_pcie_trace|*u_recorder|capture_reset_release* *u_pcie_trace|*u_recorder|ref_reset_release* *u_pcie_trace|*u_recorder|scan_reset_release* *trace_capture_reset_release* *u_cfg_trace_pf0|reset_release* *u_cfg_trace_pf1|reset_release*}]
if {[get_collection_size $por_sources] == 0 || [get_collection_size $release_targets] == 0} {
    error "Trace POR release synchronizers not found"
}
set_false_path -from $por_sources -to $release_targets
if {$trace_sync_targets == 0} {
    error "PCIe trace synchronizers not found; refusing an unconstrained diagnostic build"
}
# Gray pointers can change only once per capture clock. Bound physical skew
# by that source clock period, including the path to the first scan flop.
set sources [get_registers -nowarn {*u_pcie_trace|*u_recorder|ptr_gray* *u_pcie_trace|*u_recorder|count_gray*}]
set targets [get_registers -nowarn {*u_pcie_trace|*u_recorder|ptr_sync1* *u_pcie_trace|*u_recorder|count_sync1*}]
if {[get_collection_size $sources] > 0 && [get_collection_size $targets] > 0} {
    set_max_skew -from $sources -to $targets -get_skew_value_from_clock_period src_clock_period
} else {
    error "PCIe trace Gray pointer paths not found"
}
