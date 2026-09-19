#!/usr/bin/env bash
set -euo pipefail
pid=${1:?usage: fitter-pid fresh-output.tsv}
output=${2:?usage: fitter-pid fresh-output.tsv}
[[ $pid =~ ^[0-9]+$ && ! -e $output ]] || exit 2
expected='quartus_fit ia780i_standard_cfg -c ia780i_standard_cfg_bbrev1 --parallel=8 '
[[ $(tr '\0' ' ' < "/proc/$pid/cmdline") == "$expected" ]] || exit 2
resume() { kill -CONT "$pid"; }
trap resume EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
kill -STOP "$pid"
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
/opt/altera_pro/25.1/quartus/bin/quartus_sta -t tools/report_standard_cfg_syn_clocks.tcl \
  ia780i_standard_cfg ia780i_standard_cfg_bbrev1 "$output" \
  cfg_path_0,cfg_path_1,cfg_path_2,cfg_path_3
