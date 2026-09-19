#!/usr/bin/env bash
set -euo pipefail
project=ia780i_type3_cfgtrace
revision=ia780i_type3_cfgtrace_bbrev1
quartus=/opt/altera_pro/25.1/quartus/bin
run=${1:?usage: bash tools/qualify_cfg_completion.sh fresh-evidence-directory [validated-synthesis-directory]}
baseline=${2:-}
[[ -f $project.qpf && -f $revision.qsf && -f diagnostics/cfg_completion.manifest.json ]] || exit 2
[[ ! -e $run ]] || { echo 'Refusing to overwrite qualification evidence'; exit 2; }
mkdir -p "$run"
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
cp diagnostics/cfg_completion.stp diagnostics/cfg_completion.manifest.json "$run/"
sha256sum "$revision.qsf" diagnostics/cfg_completion.stp \
  rtl/capcxl_g5x8x2_top_cfgtrace.sv rtl/capcxl_avmm_trace_detail.sv \
  rtl/capcxl_type3_pf1_terminator.sv rtl/capcxl_cafu_avmm_router.sv \
  tools/make_cfg_completion_stp.py tools/make_cfg_rx_runtime.py > "$run/source-sha256.txt"
sha256sum constraints/capcxl_cfg_completion.sdc >> "$run/source-sha256.txt"
date -u > "$run/start-utc.txt"
if [[ -n $baseline ]]; then
  [[ $(tail -n 1 "$baseline/source-sha256.txt") == *'  constraints/capcxl_cfg_completion.sdc' ]] || exit 2
  head -n -1 "$baseline/source-sha256.txt" | sha256sum -c - > "$run/reused-source-check.log"
  cmp diagnostics/cfg_completion.manifest.json "$baseline/cfg_completion.manifest.json"
  cp "$baseline/synthesis.log" "$run/synthesis.log"
  printf '%s\n' "$baseline" > "$run/reused-synthesis-directory.txt"
  echo 'Reusing exact source-matched synthesis; only diagnostic SDC may differ'
else
  echo 'Starting full synthesis (maximum eight workers)'
  "$quartus/quartus_syn" "$project" -c "$revision" --parallel=8 > "$run/synthesis.log" 2>&1
fi
python3 tools/check_cfg_completion_build.py --manifest "$run/cfg_completion.manifest.json" \
  --log "$run/synthesis.log" --output "$run/synthesis-gate.json"
python3 tools/review_cfg_connections.py --manifest "$run/cfg_completion.manifest.json" \
  --report "output_files_type3_cfgtrace/$revision.syn.rpt" --output "$run/connections.json"
cp "output_files_type3_cfgtrace/$revision.syn.rpt" "$run/"
echo 'All requested inputs connected; starting full fitter'
"$quartus/quartus_fit" "$project" -c "$revision" --parallel=8 > "$run/fitter.log" 2>&1
cp "output_files_type3_cfgtrace/$revision.fit.rpt" "$run/"
echo 'Fitter complete; running multicorner timing analysis'
"$quartus/quartus_sta" "$project" -c "$revision" --parallel=8 --multicorner --do_report_timing \
  > "$run/timing.log" 2>&1
cp "output_files_type3_cfgtrace/$revision.sta.summary" "$run/"
python3 tools/review_cfg_timing.py --summary "$run/$revision.sta.summary" \
  --manifest "$run/cfg_completion.manifest.json" --output "$run/slack-gate.json"
date -u > "$run/end-utc.txt"
echo 'Timing reports ready for review. No image assembly, FPGA load, reset, or flash change performed.'
