# Physical optimization assignments from the CXL example design, resolved to
# the CapCXL wrapper hierarchy. The imported ED_DISABLE hierarchy is absent.
# These affect implementation only; all clock periods and timing checks stay
# in the vendor SDC and capcxl_reset_contract.sdc.
#
# Register targets verified in iteration-07-synthesis-audit/physical_assignments.tsv.
# The HSSI clock node is the source listed by the fitted clock-promotion report.
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|gen_clkrst|sbr_rstn_fanout}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|gen_clkrst|cam_warm_rstn_fanout}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|gen_clkrst|cam_cold_rstn_fanout}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|gen_clkrst|side_rstn_hip_fanout}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|notfor_tbf_logic.bbs_rst_Q1}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|notfor_tbf_logic.bbs_rst_Q2}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|notfor_tbf_logic.bbs_rst_Q3}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|bbs|notfor_real_logic.bbs_rst_slice_q4[0]}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|bbs|notfor_real_logic.bbs_rst_slice_q4[1]}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_ip|rtile_cxl_ip|u_rtile_mdx1|u_rnr_cxl_soft_wrapper|u_rnr_cxl_soft_rx_tx_wrapper|u_rnr_cxl_ehp_wrapper|rst_n_d2*}
set_instance_assignment -name GLOBAL_SIGNAL OFF -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|gen_clkrst|sbr_rstn_fanout}
set_instance_assignment -name DUPLICATE_REGISTER 2 -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|bbs|notfor_real_logic.bbs_rst_slice_q4[1]}
set_instance_assignment -name DUPLICATE_REGISTER 2 -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|bbs|bbs|notfor_real_logic.bbs_rst_slice_q4[0]}
set_instance_assignment -name HSSI_CLOCK_TOPOLOGY OFF -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_ip|rtile_cxl_ip|u_rtile_mdx1|u_z1578a_MD|inst_quartus|m3_121_1__hssi_dcm__pld_pcs_tx_clk_out_dcm[0]}

# CXL.io resides below cxl_io_cfg_inst in this generated IP version.
# All eight targets are present in iteration-14-presyn/physical_remap_v2.tsv.
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|sip_warm_rstnQ}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|sip_warm_rstnQQ}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|sip_cmb_rstn}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|cxl_io_top_inst|cmb_cores[0].cmb_core_inst|ckunit|devreset1|LUreset_b_i}
set_instance_assignment -name IGNORE_MAX_FANOUT_ASSIGNMENTS ON -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|cxl_io_top_inst|cmb_cores[0].cmb_core_inst|ckunit|devreset1|LUplrm_rst_b_i}
set_instance_assignment -name GLOBAL_SIGNAL OFF -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|sip_cmb_rstn*}
set_instance_assignment -name GLOBAL_SIGNAL OFF -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|cxl_io_top_inst|i_prim_pll_init_rst_cold_n_ff}
set_instance_assignment -name DUPLICATE_REGISTER 10 -to {u_capcxl|u_cxl_ip|intel_rtile_cxl_top_0|inst_cxl_type3_top|cxl_memexp_sip_top|cxl_memexp_sip_inst|cxl_io_cfg_inst|cxl_io_wrapper_inst|cxl_io_top_inst|cmb2avst_top_inst|pld_rst_n_cp1}
