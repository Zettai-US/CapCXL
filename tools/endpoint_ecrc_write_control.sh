#!/usr/bin/env bash
# One reversible Root-Port ECRC-generation A/B. DPC/AER checks stay enabled.
set -euo pipefail
[[ $EUID == 0 ]] || { echo 'Run as root'; exit 2; }
proof=''
if (( $# )); then
    [[ $# == 2 && $1 == --write ]] || { echo 'usage: endpoint_ecrc_write_control.sh [--write attestation]'; exit 2; }
    proof=$2
    [[ $proof == /tmp/capcxl-write-attest.* && -f $proof && ! -L $proof && $(stat -c %u "$proof") == 0 && $(stat -c %a "$proof") == 600 ]] || exit 2
fi
port=0003:00:00.0
exec 9>/run/capcxl-ecrc-control.lock
flock -n 9 || { echo 'STOP: another ECRC experiment is active'; exit 3; }
probe=$(dirname "$(readlink -f "$0")")/endpoint_write_probe.sh
[[ -f $probe ]] || exit 2
pci() { setpci -r -A linux-sysfs -s "$port" "$@"; }
[[ $(pci 0.L) == abcd16c3 && $(pci 100.L) == *0001 && $(pci 270.L) == *001d ]] || exit 3
status=$(pci 278.W)
link=$(pci 82.W)
[[ $status != ffff && $link != ffff ]] || exit 3
(( (16#$status & 1) == 0 && (16#$link & 0x2000) != 0 )) || exit 3
original=$(pci 118.L)
[[ $original =~ ^[[:xdigit:]]{8}$ && $original != ffffffff ]] || exit 3
(( (16#$original & 0x60) == 0x60 )) || { echo 'STOP: ECRC generation not enabled/capable'; exit 3; }
out=$(mktemp -d /tmp/capcxl-ecrc-control.XXXXXX)
exec 3>&1 4>&2
exec > >(tee "$out/control.log") 2>&1
tee_pid=$!
restore_needed=0
finish() {
    local code=$? value
    trap - EXIT
    if (( restore_needed )); then
        if [[ $(pci 0.L) == abcd16c3 ]] && pci 118.L=00000040:00000040; then
            value=$(pci 118.L) || value=unreadable
            echo "RESTORE root ECRC capability=$value (original=$original)"
            if [[ ! $value =~ ^[[:xdigit:]]{8}$ || $value == ffffffff ]] ||
                    (( (16#$value & 0x1e0) != (16#$original & 0x1e0) )); then
                echo 'RESTORE FAILED: inspect Root-Port ECRC configuration'
                code=4
            fi
        else
            echo 'RESTORE FAILED: root config inaccessible or write failed'
            code=4
        fi
    fi
    echo "CONTROL_EXIT=$code"
    exec 1>&3 2>&4
    wait "$tee_pid" || code=4
    tar -czf "$out.tar.gz" -C "$out" . || code=4
    echo "Archive: $out.tar.gz"
    exit "$code"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
date -u
printf '%s\n' "$original" > "$out/root-ecrc-before.txt"
pci 104.L 118.L 276.W 278.W 27c.L 82.W > "$out/root-before.txt"
# Obtain identity/original Command before changing the independent variable.
if [[ -z $proof ]]; then
    bash "$probe" --prepare command | tee "$out/prepare.log"
    proof=$(sed -n 's/^Attestation: \([^ ]*\) .*/\1/p' "$out/prepare.log")
fi
[[ $proof == /tmp/capcxl-write-attest.* && -f $proof && ! -L $proof ]] || exit 3
restore_needed=1
pci 118.L=00000000:00000040
disabled=$(pci 118.L)
echo "TEMP root ECRC generation off: $original -> $disabled"
[[ $disabled =~ ^[[:xdigit:]]{8}$ && $disabled != ffffffff ]] || exit 3
(( (16#$disabled & 0x1e0) == ((16#$original & 0x1e0) & ~0x40) )) || exit 3
echo 'BEGIN one attested configuration write with generation off; checking/protection unchanged'
bash "$probe" --write "$proof"
echo 'Host guard passed; native request/completion correlation is still required'
