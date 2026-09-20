#!/usr/bin/env bash
set -euo pipefail
run=${1:?usage: fresh-evidence-directory}
[[ ! -e $run ]] || { echo 'Refusing to overwrite evidence'; exit 2; }
mkdir -p "$run"
run=$(realpath "$run")
quartus=/opt/altera_pro/25.1/quartus/bin
project=${2:-ia780i_native_cfg}
revision=${3:-ia780i_native_cfg_bbrev1}
stp=${4:-diagnostics/native_cfg_packets_v2.stp}
output=${5:-output_files_native_cfg}
manifest=${stp%.stp}.manifest.json
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
cp "$stp" "$run/native_cfg_packets.stp"
cp "$manifest" "$run/native_cfg_packets.manifest.json"
sha256sum "$project.qpf" "$revision.qsf" "$stp" \
  "$manifest" diagnostics/rtile_cxl_ast_native_trace.sv \
  rtl/capcxl_native_tx_observer.sv rtl/capcxl_g5x8x2_top_cfgtrace.sv \
  rtl/capcxl_cafu_avmm_router.sv rtl/capcxl_cxl_io_bridge.sv \
  constraints/capcxl_cfg_completion.sdc constraints/capcxl_standard_cfg.sdc \
  constraints/capcxl_pcie_trace.sdc > "$run/source-sha256.txt"
sha256sum rtl/capcxl_avmm_trace_stats.sv rtl/capcxl_pcie_trace.sv \
  rtl/capcxl_pcie_trace_jtag.sv >> "$run/source-sha256.txt"
if [[ -e ${stp%.stp}.parser-clocks.tsv ]]; then
  sha256sum "${stp%.stp}.parser-clocks.tsv" >> "$run/source-sha256.txt"
fi
if [[ -e ${stp%.stp}.digest-clocks.tsv ]]; then
  sha256sum "${stp%.stp}.digest-clocks.tsv" >> "$run/source-sha256.txt"
fi
date -u > "$run/start-utc.txt"
"$quartus/quartus_stp" -t tools/validate_cfg_stp.tcl "$stp" > "$run/stp-parse.log" 2>&1
if grep -Eiq 'Warning.*267010|Condition expression.*syntax error' "$run/stp-parse.log"; then
  echo 'Refusing to compile an invalid trigger expression'
  exit 1
fi
echo 'RTL snapshot simulation (maximum eight workers)'
verilator --binary --timing --assert -Wno-fatal -j 8 --Mdir "$run/observer-test" \
  --top-module test_capcxl_native_tx_observer rtl/capcxl_native_tx_observer.sv \
  tools/test_capcxl_native_tx_observer.sv > "$run/observer-build.log" 2>&1
"$run/observer-test/Vtest_capcxl_native_tx_observer" > "$run/observer-simulation.log" 2>&1
echo 'Native packet synthesis (maximum eight workers)'
"$quartus/quartus_syn" "$project" -c "$revision" --parallel=8 > "$run/synthesis.log" 2>&1
python3 tools/check_cfg_completion_build.py --manifest "$run/native_cfg_packets.manifest.json" \
  --log "$run/synthesis.log" --output "$run/synthesis-gate.json"
python3 tools/review_cfg_connections.py --manifest "$run/native_cfg_packets.manifest.json" \
  --report "$output/$revision.syn.rpt" --output "$run/connections.json"
cp "$output/$revision.syn.rpt" "$run/"
echo 'Exact connections passed; starting fitter (maximum eight workers)'
"$quartus/quartus_fit" "$project" -c "$revision" --parallel=8 > "$run/fitter.log" 2>&1
cp "$output/$revision.fit.rpt" "$run/"
echo 'Fitter complete; running multicorner STA'
"$quartus/quartus_sta" "$project" -c "$revision" --parallel=8 --multicorner --do_report_timing \
  > "$run/timing.log" 2>&1
cp "$output/$revision.sta.rpt" "$output/$revision.sta.summary" "$run/"
python3 tools/review_cfg_timing.py --summary "$run/$revision.sta.summary" \
  --manifest "$run/native_cfg_packets.manifest.json" --output "$run/slack-gate.json"
"$quartus/quartus_sta" -t tools/report_cfg_sampling_clocks.tcl "$project" "$revision" \
  "$run/acquisition-clocks.tsv" cfg_path_0,cfg_path_1,cfg_path_2,cfg_path_3,cfg_path_4,cfg_path_5,cfg_path_6,cfg_path_7,cfg_path_8 \
  > "$run/acquisition-clocks.log" 2>&1
python3 tools/review_standard_cfg_qualification.py --manifest "$run/native_cfg_packets.manifest.json" \
  --clocks "$run/acquisition-clocks.tsv" --sta "$run/$revision.sta.rpt" \
  --output "$run/native-clock-unconstrained-gate.json"
"$quartus/quartus_sta" -t tools/inventory_native_cfg_packets.tcl "$project" "$revision" \
  "$run/physical-packets.tsv" > "$run/physical-packets.log" 2>&1
python3 tools/review_native_tx_snapshot.py --manifest "$run/native_cfg_packets.manifest.json" \
  --inventory "$run/physical-packets.tsv" --output "$run/full-tx-register-gate.json"
if [[ -e ${stp%.stp}.parser-clocks.tsv ]]; then
  "$quartus/quartus_sta" -t tools/check_cfg_parser_clocks.tcl "$project" "$revision" \
    "${stp%.stp}.parser-clocks.tsv" "$run/parser-clocks.tsv" > "$run/parser-clocks.log" 2>&1
fi
if [[ -e ${stp%.stp}.digest-clocks.tsv ]]; then
  "$quartus/quartus_sta" -t tools/check_cfg_digest_boundary_clocks.tcl "$project" "$revision" \
    "${stp%.stp}.digest-clocks.tsv" "$run/digest-clocks.tsv" > "$run/digest-clocks.log" 2>&1
fi
sha256sum -c "$run/source-sha256.txt" > "$run/pre-assembly-source-check.log"
echo 'Timing and physical TX bits passed; assembling diagnostic image'
"$quartus/quartus_asm" "$project" -c "$revision" > "$run/assembly.log" 2>&1
"$quartus/quartus_pfg" -c "$output/$revision.sof" \
  "$run/$revision.rbf" > "$run/pfg.log" 2>&1
sha256sum -c "$run/source-sha256.txt" > "$run/post-assembly-source-check.log"
sha256sum "$output/$revision.sof" "$run/$revision.rbf" > "$run/image-sha256.txt"
date -u > "$run/end-utc.txt"
echo 'SOF/RBF generated; DRC review and board qualification are separate. No programming or configuration writes.'
