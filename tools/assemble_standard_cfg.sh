#!/usr/bin/env bash
set -euo pipefail
run=${1:?usage: completed-qualification-directory}
quartus=/opt/altera_pro/25.1/quartus/bin
revision=ia780i_standard_cfg_bbrev1
[[ ! -e $run/assembly.log ]] || exit 2
python3 -c 'import json,sys
for name,key in (("connections.json","all_inputs_connected"),("slack-gate.json","reported_slack_gate_passed"),("native-clock-unconstrained-gate.json","passed")):
    with open(sys.argv[1]+"/"+name) as stream: assert json.load(stream)[key] is True
with open(sys.argv[1]+"/assignment-drc-review.json") as stream:
    assert json.load(stream)["ignored_assignments"]["added"] == []' "$run"
sha256sum -c "$run/source-sha256.txt" > "$run/pre-assembly-source-check.log"
export LM_LICENSE_FILE=${LM_LICENSE_FILE:-/opt/altera_pro/25.1/lic_qsim_24_any.dat}
"$quartus/quartus_asm" ia780i_standard_cfg -c "$revision" > "$run/assembly.log" 2>&1
"$quartus/quartus_pfg" -c "output_files_standard_cfg/$revision.sof" \
  "output_files_standard_cfg/${revision}_20260918.rbf" > "$run/pfg.log" 2>&1
sha256sum -c "$run/source-sha256.txt" > "$run/post-assembly-source-check.log"
sha256sum "output_files_standard_cfg/$revision.sof" \
  "output_files_standard_cfg/${revision}_20260918.rbf" > "$run/image-sha256.txt"
echo 'SOF and RBF generated. No hardware operation performed.'
