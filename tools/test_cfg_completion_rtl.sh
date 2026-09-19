#!/usr/bin/env bash
set -euo pipefail
run=${1:?usage: bash tools/test_cfg_completion_rtl.sh fresh-result-directory}
[[ ! -e $run ]] || { echo 'Refusing to overwrite test results'; exit 2; }
mkdir -p "$run"
run=$(realpath "$run")
verilator --version > "$run/tool-version.txt"
for module in capcxl_type3_pf1_terminator capcxl_cafu_avmm_router capcxl_avmm_trace_detail \
              capcxl_avmm_trace_stats capcxl_pcie_trace; do
  verilator --binary --timing --assert -Wno-fatal -j 8 \
    --Mdir "$run/$module" --top-module "test_$module" \
    "rtl/$module.sv" "tools/test_$module.sv" > "$run/$module-build.log" 2>&1
  "$run/$module/Vtest_$module" | tee "$run/$module-simulation.log"
  sha256sum "rtl/$module.sv" "tools/test_$module.sv" >> "$run/source-sha256.txt"
done
verilator --binary --timing --assert -Wno-fatal -j 8 \
  --Mdir "$run/cxl_ur_completion" --top-module test_cxl_ur_completion \
  rtl/cxl_pio/generated/intel_cxl_pio_parameters.sv \
  rtl/cxl_pio/generated/intel_cxl_default_config.sv \
  tools/test_cxl_ur_completion.sv > "$run/cxl_ur_completion-build.log" 2>&1
"$run/cxl_ur_completion/Vtest_cxl_ur_completion" | \
  tee "$run/cxl_ur_completion-simulation.log"
sha256sum rtl/cxl_pio/generated/intel_cxl_pio_parameters.sv \
  rtl/cxl_pio/generated/intel_cxl_default_config.sv \
  tools/test_cxl_ur_completion.sv >> "$run/source-sha256.txt"
python3 -m unittest discover -s tools -p 'test_*.py' > "$run/python-tests.log" 2>&1
tclsh tools/test_cfg_capture.tcl "$run/capture-mock" > "$run/capture-mock.log" 2>&1
tclsh tools/test_cfg_reset_sdc.tcl > "$run/reset-sdc-mock.log" 2>&1
echo 'PASS: RTL simulations, Python regressions and mock acquisition orchestration; not board validation.'
