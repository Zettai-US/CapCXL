#!/usr/bin/env bash
set -euo pipefail
project=ia780i_standard_cfg
revision=ia780i_standard_cfg_bbrev1
quartus=/opt/altera_pro/25.1/quartus/bin
run=${1:?usage: bash tools/qualify_standard_cfg.sh fresh-evidence-directory}
[[ -f "$project.qpf" && -f "$revision.qsf" && -f diagnostics/standard_cfg.manifest.json ]] || exit 2
[[ ! -e "$run" ]] || { echo 'Refusing to overwrite evidence'; exit 2; }
mkdir -p "$run"
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
cp diagnostics/standard_cfg.stp diagnostics/standard_cfg.manifest.json "$run/"
sha256sum "$project.qpf" "$revision.qsf" diagnostics/standard_cfg.stp \
  constraints/capcxl_cfg_completion.sdc constraints/capcxl_standard_cfg.sdc \
  constraints/capcxl_pcie_trace.sdc \
  rtl/capcxl_g5x8x2_top_cfgtrace.sv rtl/capcxl_avmm_trace_detail.sv \
  rtl/capcxl_type3_pf1_terminator.sv rtl/capcxl_cafu_avmm_router.sv \
  rtl/capcxl_cxl_io_bridge.sv tools/make_standard_cfg_stp.py > "$run/source-sha256.txt"
date -u > "$run/start-utc.txt"
"$quartus/quartus_sh" -v > "$run/tool-version.txt" 2>&1
echo 'Starting read-positive-control synthesis (maximum eight workers)'
"$quartus/quartus_syn" "$project" -c "$revision" --parallel=8 > "$run/synthesis.log" 2>&1
python3 tools/check_cfg_completion_build.py --manifest "$run/standard_cfg.manifest.json" \
  --log "$run/synthesis.log" --output "$run/synthesis-gate.json"
python3 tools/review_cfg_connections.py --manifest "$run/standard_cfg.manifest.json" \
  --report "output_files_standard_cfg/$revision.syn.rpt" --output "$run/connections.json"
cp "output_files_standard_cfg/$revision.syn.rpt" "$run/"
echo 'All requested inputs connected; starting fitter'
"$quartus/quartus_fit" "$project" -c "$revision" --parallel=8 > "$run/fitter.log" 2>&1
cp "output_files_standard_cfg/$revision.fit.rpt" "$run/"
echo 'Fitter complete; running multicorner timing analysis'
"$quartus/quartus_sta" "$project" -c "$revision" --parallel=8 --multicorner --do_report_timing \
  > "$run/timing.log" 2>&1
cp "output_files_standard_cfg/$revision.sta.summary" "$run/"
cp "output_files_standard_cfg/$revision.sta.rpt" "$run/"
python3 tools/review_cfg_timing.py --summary "$run/$revision.sta.summary" \
  --manifest "$run/standard_cfg.manifest.json" --output "$run/slack-gate.json"
"$quartus/quartus_sta" -t tools/report_cfg_sampling_clocks.tcl "$project" "$revision" \
  "$run/acquisition-clocks.tsv" cfg_path_0,cfg_path_1,cfg_path_2,cfg_path_3 \
  > "$run/acquisition-clocks.log" 2>&1
python3 tools/review_standard_cfg_qualification.py --manifest "$run/standard_cfg.manifest.json" \
  --clocks "$run/acquisition-clocks.tsv" --sta "$run/$revision.sta.rpt" \
  --output "$run/native-clock-unconstrained-gate.json"
sha256sum -c "$run/source-sha256.txt" > "$run/end-source-check.log"
date -u > "$run/end-utc.txt"
echo 'Reports ready. No assembly, loading, reset, flash or configuration write performed.'
