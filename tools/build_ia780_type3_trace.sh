#!/usr/bin/env bash
set -euo pipefail
mode="${1:---full}"
case "$mode" in
  --ae|--synth|--finish|--full) ;;
  *) echo "usage: $0 [--ae|--synth|--finish|--full]" >&2; exit 2 ;;
esac
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
quartus="${QUARTUS_ROOTDIR:-/opt/altera_pro/25.1/quartus}"
export LM_LICENSE_FILE="${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}"
cd "$root"
mkdir -p logs
project=ia780i_type3_trace
revision=ia780i_type3_trace_bbrev1
if [[ "$mode" == --ae ]]; then
  "$quartus/bin/quartus_syn" --analysis_and_elaboration "$project" -c "$revision" --parallel=8 \
    2>&1 | tee logs/type3_trace_ae.log
  exit 0
fi
args=()
case "$mode" in
  --synth) args=(-end synthesis) ;;
  --finish) args=(-start fitter) ;;
esac
"$quartus/bin/quartus_sh" --flow compile "$project" -c "$revision" "${args[@]}" \
  2>&1 | tee "logs/type3_trace_${mode#--}.log"
if [[ "$mode" != --synth ]]; then
  summary="output_files_type3_trace/$revision.sta.summary"
  test -s "$summary"
  if ! awk '/^Slack[[:space:]]*:/ {seen++; if ($3 < 0) bad=1} END {exit (!seen || bad)}' "$summary"; then
    echo "Timing failed: SOF is quarantined; do not program this image." >&2
    exit 3
  fi
  sof="output_files_type3_trace/$revision.sof"
  test -s "$sof"
  sha256sum "$sof"
fi
