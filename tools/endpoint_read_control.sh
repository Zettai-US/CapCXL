#!/usr/bin/env bash
# One known enumeration-path read, with no endpoint access after containment.
set -euo pipefail
[[ $EUID == 0 ]] || exit 2
[[ $# -le 1 ]] || exit 2
offset=${1:-f00.L}
case "$offset" in
    0.L|f00.L) ;;
    *) echo 'Only known ID or extension reads are permitted'; exit 2 ;;
esac
port=0003:00:00.0
endpoint=0003:01:00.0
healthy() {
    local status link ecrc
    [[ $(setpci -s "$port" 0.L) == abcd16c3 ]] || return 1
    [[ $(setpci -s "$port" 270.L) == *001d ]] || return 1
    ecrc=$(setpci -s "$port" 118.L) || return 1
    [[ $ecrc =~ ^[0-9a-fA-F]{8}$ ]] || return 1
    (( 16#$ecrc != 0xffffffff )) || return 1
    if (( (16#$ecrc & 0x1e0) != 0x1e0 )); then
        echo "STOP: ECRC generation/checking must remain enabled: $ecrc"
        return 1
    fi
    status=$(setpci -s "$port" 278.W)
    link=$(setpci -s "$port" 82.W)
    echo "Root: ECRC=$ecrc DPC=$status Link=$link"
    [[ $status != ffff && $link != ffff ]] || return 1
    (( (16#$status & 1) == 0 && (16#$link & 0x2000) != 0 ))
}
[[ ! -e /sys/bus/pci/devices/$endpoint/driver ]] || exit 3
healthy || exit 3
out=$(mktemp -d /tmp/capcxl-read-control.XXXXXX)
exec 3>&1 4>&2
exec > >(tee "$out/probe.log") 2>&1
tee_pid=$!
save() {
    local code=$?
    trap - EXIT
    setpci -s "$port" 104.L 110.L 118.L 130.L 276.W 278.W 27c.L 82.W > "$out/root-after.txt"
    dmesg > "$out/dmesg-after.txt"
    echo "PROBE_EXIT=$code"
    exec 1>&3 2>&4
    wait "$tee_pid"
    tar -czf "$out.tar.gz" -C "$out" .
    echo "Archive: $out.tar.gz"
    exit "$code"
}
trap save EXIT
date -u
setpci -s "$port" 104.L 110.L 118.L 130.L 276.W 278.W 27c.L 82.W > "$out/root-before.txt"
echo "BEGIN single endpoint $offset read; no configuration write"
value=$(setpci -s "$endpoint" "$offset")
echo "$value"
printf '%s\n' "$offset" > "$out/offset.txt"
printf '%s\n' "$value" > "$out/read-value.txt"
echo 'END read; returned value alone is not a matched wire capture'
healthy || { echo 'STOP: containment; no endpoint read'; exit 3; }
sleep 0.2
healthy || { echo 'STOP: delayed containment; no endpoint read'; exit 3; }
[[ $value =~ ^[[:xdigit:]]{8}$ && ${value,,} != ffffffff ]] || { echo 'STOP: invalid read value'; exit 3; }
if [[ $offset == 0.L && ${value,,} != 0ddb8086 ]]; then
    echo 'STOP: unexpected endpoint identity'; exit 3
fi
echo 'PASS: no DPC through guard interval'
