#!/usr/bin/env bash
set -euo pipefail
run=${1:?usage: existing-continuation-evidence-directory}
project=ia780i_standard_cfg
revision=ia780i_standard_cfg_bbrev1
quartus=/opt/altera_pro/25.1/quartus/bin
[[ -f $run/reuse-source-check.log && ! -e $run/fitter.log ]] || exit 2
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
sha256sum -c "$run/source-sha256.txt" > "$run/start-source-check.log"
"$quartus/quartus_sh" -v > "$run/tool-version.txt" 2>&1
date -u > "$run/start-utc.txt"
echo 'Continuing fitter with PF0-only diagnostic reset scope; maximum eight workers'
"$quartus/quartus_fit" "$project" -c "$revision" --parallel=8 > "$run/fitter.log" 2>&1
cp "output_files_standard_cfg/$revision.fit.rpt" "$run/"
echo 'Fitter complete; checking multicorner timing'
"$quartus/quartus_sta" "$project" -c "$revision" --parallel=8 --multicorner --do_report_timing \
  > "$run/timing.log" 2>&1
cp "output_files_standard_cfg/$revision.sta.summary" "output_files_standard_cfg/$revision.sta.rpt" "$run/"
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
echo 'Qualification reports ready. No assembly or hardware operation performed.'
