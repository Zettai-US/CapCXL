$TBDIR/../interface/src/shell_if_clk.sv

$TBDIR/../interface/src/shell_if_avmm.sv
$TBDIR/../interface/src/shell_if_burst_avmm.sv

$TBDIR/../ntc_wrapper/src/common/ntc_package.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_aximm_config_pkg.sv
#$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_config_pkg.sv

+incdir+$UVM_HOME/src
+incdir+$UVM_HOME/src/vcs
+incdir+$UVM_HOME/verdi
$UVM_HOME/src/uvm_pkg.sv

# common

+incdir+$TBDIR/../common/src/tech/

$TBDIR/../common/src/tech_agilex/alt_tech_defs_p.sv
$TBDIR/../common/src/tech_agilex/alt_tech_cfg_p.sv
/mnt/CapCXL/sim/generated/alt_sync_regs_vcs.sv
$TBDIR/../common/src/tech/alt_uniram_p.sv
$TBDIR/../common/src/tech/alt_syncram_p.sv
$TBDIR/../common/src/tech/alt_uniram.sv
$TBDIR/../common/src/tech/alt_uniram_sim.sv
$TBDIR/../common/src/tech/alt_uniram_synth.sv

$TBDIR/../common/src/alt_scram.sv

#src/alt_avmm2reg.sv
$TBDIR/../common/src/alt_avmm_s2s_xfer.sv

$TBDIR/../common/src/csr_mux.sv
$TBDIR/../common/src/resolvex.v

$TBDIR/../common/src/shell_dcfifo.sv
$TBDIR/../common/src/shell_scfifo.sv
$TBDIR/../common/src/shell_scsdpram.sv

#ntc_adapter
$TBDIR/../ntc_adapter/src/ntc_adapter_4chai_top_pkg.sv
#../ntc_adapter/src/arst_sync_proc.sv
$TBDIR/../ntc_adapter/src/nadpt_cfg_dcfifo.sv
$TBDIR/../ntc_adapter/src/ntc_adapter_4chai.sv
$TBDIR/../ntc_adapter/src/sdpram16x1024.sv
$TBDIR/../ntc_adapter/src/ntc_adapter_4chai_top.sv

#####
#ntc_wrapper

#+define+ALT_SIM

#../ntc_wrapper/src/common/ntc_package.sv
$TBDIR/../ntc_wrapper/src/common/ntc_wrapper_pkg.sv
$TBDIR/../ntc_wrapper/src/common/rr_arbiter.sv
$TBDIR/../ntc_wrapper/src/common/ntc_scfifo.sv
$TBDIR/../ntc_wrapper/src/common/ntc_reset_gen.sv
$TBDIR/../ntc_wrapper/src/common/ntc_sdpram16x1024.sv

$TBDIR/../ntc_wrapper/src/ntc_bam_adapter.sv
$TBDIR/../ntc_wrapper/src/ntc_bas_adapter.sv
$TBDIR/../ntc_wrapper/src/ntc_wrapper_cfg.sv
$TBDIR/../ntc_wrapper/src/ntc_avmm_s2s_xfer.sv
$TBDIR/../ntc_wrapper/src/ntc_core.sv
$TBDIR/../ntc_wrapper/src/ntc_cpl_req.sv
$TBDIR/../ntc_wrapper/src/ntc_cpl_req_excl.sv
$TBDIR/../ntc_wrapper/src/ntc_cq_db.sv
$TBDIR/../ntc_wrapper/src/ntc_data_req.sv
$TBDIR/../ntc_wrapper/src/ntc_data_resp.sv
$TBDIR/../ntc_wrapper/src/ntc_io_request.sv
$TBDIR/../ntc_wrapper/src/ntc_prp_unit.sv
$TBDIR/../ntc_wrapper/src/ntc_qstate.sv
$TBDIR/../ntc_wrapper/src/ntc_req_mux.sv
$TBDIR/../ntc_wrapper/src/ntc_rsp_demux.sv
$TBDIR/../ntc_wrapper/src/ntc_sq_buf.sv
$TBDIR/../ntc_wrapper/src/ntc_sq_db.sv
$TBDIR/../ntc_wrapper/src/ntc_wrapper_top.sv

####

#####
-F $TBDIR/../chai_cl2b_aximm/src/ram_fifo_inst/filelist.f


$TBDIR/../chai_cl2b_aximm/src/cfg_dcfifo.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_avmm_slow2fast.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_aximm2avmm_cvt.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_blk_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buf_dir.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buffer_ben_ram_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buffer_clr.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buffer_ram_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buffer_ram_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_buffer_vld_ram_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_cache_top.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_cmp_id_puller.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_cmpfifo_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_dat_req_fifo_wrap.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mc_intf_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mc_req_pipe.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mc_rsp_proc.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mem_init.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mem_req_fifo_wrap.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_mreq_queue_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_nvme_cmp_proc.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_nvme_subq_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_nvmecid_fifo_wrapper.sv
#$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_nvmeip_top_inetrconn_added.sv
#$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_nvmeip_top.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_pcie_avmm_req_proc.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_pcie_avmm_rsp_proc.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_pcie_if_proc.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_pciereq_fifo_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_pciersp_fifo_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_perform_count.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_rd_modify_wr.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_regs_amap.v
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_regs_avmm2cpuif.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_regs_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_req_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_req_pull.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_rsp_ctrl_pipe.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_rsp_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_blk_wrap.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_ctrl.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_rvld_wrap.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_rwcnt_wrapper.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_wrsts_wrap.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_aximm_top.sv
$TBDIR/../chai_cl2b_aximm/src/chai_cl2b_sts_drdw_wrap.sv

+incdir+$TBDIR/chai_cl2b_aximm/src

$TBDIR/../ntc_adapter/src/arst_sync_proc.sv

####
+incdir+$TBDIR/../../config/agi27dk/dual/2slices_gen5x4x4/
//$TBDIR../chai_cl2b_aximm/chai_nvm.sv

//$TBDIR/tb.sv
