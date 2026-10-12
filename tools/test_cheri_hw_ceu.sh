#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
build=${BUILD_DIR:-$(mktemp -d /tmp/capcxl-cheri-hw.XXXXXX)}
mkdir -p "$build"
echo "Evidence directory: $build"
verilator --binary --timing --assert -Wall -j 8 \
  --top-module tb_capcxl_cheri_check --Mdir "$build/check" \
  "$repo/rtl/capcxl_cheri_check.sv" "$repo/rtl/tb/tb_capcxl_cheri_check.sv" \
  > "$build/check.build.log" 2>&1
"$build/check/Vtb_capcxl_cheri_check" | tee "$build/check.run.log"
for mode in 0 1; do
  verilator --binary --timing --assert -Wall -j 8 -GUSE_CEU="$mode" \
    --top-module tb_capcxl_fam_page_walker --Mdir "$build/walker-$mode" \
    "$repo/rtl/capcxl_cheri_check.sv" "$repo/rtl/capcxl_fam_page_walker.sv" \
    "$repo/rtl/capcxl_cheri_ceu.sv" "$repo/rtl/tb/tb_capcxl_fam_page_walker.sv" \
    > "$build/walker-$mode.build.log" 2>&1
  "$build/walker-$mode/Vtb_capcxl_fam_page_walker" | tee "$build/walker-$mode.run.log"
done
