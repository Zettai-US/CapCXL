#!/usr/bin/env bash
set -euo pipefail

mode="${1:---full}"
case "$mode" in
  --ae|--check|--synth|--finish|--full) ;;
  *)
    echo "usage: $0 [--ae|--check|--synth|--finish|--full]" >&2
    exit 2
    ;;
esac

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
quartus_root="${QUARTUS_ROOTDIR:-/opt/altera_pro/25.1/quartus}"
project="ia780i_type3_mem"
revision="ia780i_type3_mem_bbrev1"
output_dir="$repo_root/output_files_type3_mem"
log_dir="$repo_root/logs"

export PATH="$quartus_root/bin:$PATH"
export LM_LICENSE_FILE="${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}"
cd "$repo_root"
mkdir -p "$log_dir"

if [[ "$mode" == "--ae" ]]; then
  "$quartus_root/bin/quartus_syn" --analysis_and_elaboration "$project" -c "$revision" \
    --parallel=8 2>&1 | tee "$log_dir/type3_mem_ae.log"
  exit 0
fi

# Detect native-library startup failures before touching the compiler database.
failed=0
for tool in quartus_ipgenerate quartus_tlg quartus_syn quartus_fit quartus_sta quartus_asm; do
  log="$log_dir/startup_${tool}.log"
  if ! "$quartus_root/bin/$tool" --help > "$log" 2>&1; then
    echo "$tool startup failed; see $log" >&2
    failed=1
  fi
done
log="$log_dir/startup_quartus_cdb_dni.log"
if ! "$quartus_root/bin/quartus_cdb" --help=dni > "$log" 2>&1; then
  echo "quartus_cdb DNI startup failed; see $log" >&2
  failed=1
fi
if [[ "$failed" -ne 0 ]]; then
  echo "Quartus core startup is unhealthy; compilation was not started." >&2
  exit 1
fi
if [[ "$mode" == "--check" ]]; then
  echo "Quartus compiler startup checks passed."
  exit 0
fi

flow_args=()
case "$mode" in
  --synth) flow_args=(-end synthesis) ;;
  --finish) flow_args=(-start fitter) ;;
esac
status=0
"$quartus_root/bin/quartus_sh" --flow compile "$project" -c "$revision" \
  "${flow_args[@]}" 2>&1 | tee "$log_dir/type3_mem_${mode#--}.log" || status=$?
if [[ "$status" -ne 0 ]]; then
  exit "$status"
fi
if [[ "$mode" == "--synth" ]]; then
  exit 0
fi

sof="$output_dir/$revision.sof"
if [[ ! -s "$sof" ]]; then
  echo "compile completed without a non-empty SOF: $sof" >&2
  exit 1
fi
sha256sum "$sof"
