#!/usr/bin/env bash
set -euo pipefail
previous=${1:?usage: previous-qualification-dir fresh-output-dir}
run=${2:?usage: previous-qualification-dir fresh-output-dir}
[[ ! -e $run ]] || exit 2
mkdir -p "$run"
sha256sum -c "$previous/source-sha256.txt" > "$run/before-scope-source-check.log"
cp ia780i_standard_cfg_bbrev1.qsf "$run/original.qsf"
cp "$previous/standard_cfg.stp" "$previous/standard_cfg.manifest.json" \
  "$previous/connections.json" "$previous/synthesis-gate.json" \
  "$previous/synthesis.log" "$run/"
printf '%s\n' "$previous" > "$run/reused-synthesis-directory.txt"
awk '$2 != "ia780i_standard_cfg_bbrev1.qsf"' "$previous/source-sha256.txt" \
  > "$run/unchanged-synthesis-sources.sha256"
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
tclsh tools/test_standard_cfg_sdc.tcl > "$run/reset-scope-test.log"
/opt/altera_pro/25.1/quartus/bin/quartus_sh -t tools/setup_standard_cfg_reset_scope.tcl \
  > "$run/reset-scope-setup.log" 2>&1
cp ia780i_standard_cfg_bbrev1.qsf "$run/revised.qsf"
diff -u "$run/original.qsf" "$run/revised.qsf" > "$run/reset-scope.diff" || [[ $? == 1 ]]
sha256sum -c "$run/unchanged-synthesis-sources.sha256" > "$run/reuse-source-check.log"
sha256sum ia780i_standard_cfg.qpf ia780i_standard_cfg_bbrev1.qsf \
  diagnostics/standard_cfg.stp constraints/capcxl_standard_cfg.sdc \
  constraints/capcxl_cfg_completion.sdc constraints/capcxl_pcie_trace.sdc \
  rtl/capcxl_g5x8x2_top_cfgtrace.sv rtl/capcxl_avmm_trace_detail.sv \
  rtl/capcxl_type3_pf1_terminator.sv rtl/capcxl_cafu_avmm_router.sv \
  rtl/capcxl_cxl_io_bridge.sv tools/make_standard_cfg_stp.py > "$run/source-sha256.txt"
/opt/altera_pro/25.1/quartus/bin/quartus_sta -t tools/report_standard_cfg_syn_clocks.tcl \
  ia780i_standard_cfg ia780i_standard_cfg_bbrev1 "$run/synthesis-acquisition-clocks.tsv" \
  cfg_path_0,cfg_path_1,cfg_path_2,cfg_path_3 > "$run/synthesis-acquisition-clocks.log" 2>&1
echo 'Synthesis reused with unchanged RTL/topology. Review clock receipt and QSF delta before fitting.'
