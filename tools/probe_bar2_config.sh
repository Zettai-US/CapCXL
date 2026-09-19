#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 && $# == 1 ]] || {
    echo 'usage: probe_bar2_config.sh --check-root | --allow-config-write (may drop PCIe link)'; exit 2;
}
case $1 in --check-root|--allow-config-write) ;; *) exit 2 ;; esac
umask 077
port=0003:00:00.0
endpoint=0003:01:00.0
healthy() {
    local dpc link
    [[ $(setpci -s "$port" 0.L) == abcd16c3 ]] || return 1
    [[ $(setpci -s "$port" 270.L) == *001d ]] || return 1
    dpc=$(setpci -s "$port" 278.W)
    link=$(setpci -s "$port" 82.W)
    [[ $dpc =~ ^[[:xdigit:]]{4}$ && $link =~ ^[[:xdigit:]]{4}$ ]] || return 1
    [[ $dpc != ffff && $link != ffff ]] || return 1
    (( (16#$dpc & 1) == 0 && (16#$link & 0x23ff) == 0x2105 )) || return 1
    [[ $(setpci -s "$port" 104.L) == 00000000 ]] || return 1
    [[ $(setpci -s "$port" 110.L) == 00000000 ]] || return 1
    [[ $(setpci -s "$port" 130.L) == 00000000 ]] || return 1
}
guard() {
    healthy || { echo 'STOP: root health; no further endpoint access'; exit 3; }
    sleep 0.2
    healthy || { echo 'STOP: delayed root error; no further endpoint access'; exit 3; }
}
if [[ $1 == --check-root ]]; then
    healthy
    exit $?
fi
[[ ! -e /sys/bus/pci/devices/$endpoint/driver ]] || exit 3
healthy || exit 3
out=$(mktemp -d /tmp/capcxl-bar2-config.XXXXXX)
exec 3>&1 4>&2
exec > >(tee "$out/probe.log") 2>&1
tee_pid=$!
save() {
    local code=$?
    trap - EXIT
    setpci -s "$port" 104.L 110.L 130.L 276.W 278.W 27c.L 82.W > "$out/root-after.txt"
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
cat /proc/sys/kernel/random/boot_id > "$out/boot-id.txt"
cat /sys/bus/pci/devices/$endpoint/resource > "$out/resource-before.txt"
setpci -s "$port" 104.L 110.L 130.L 276.W 278.W 27c.L 82.W > "$out/root-before.txt"
id=$(setpci -s "$endpoint" 0.L); guard
[[ $id == 0ddb8086 ]] || exit 3
command=$(setpci -s "$endpoint" 04.W); guard
low=$(setpci -s "$endpoint" 18.L); guard
high=$(setpci -s "$endpoint" 1c.L); guard
printf 'COMMAND=%s BAR2=%s BAR3=%s\n' "$command" "$low" "$high"
[[ $command == 0000 && $low == 0000000c && $high == 00000000 ]] || exit 3
mkdir "/tmp/capcxl-bar2-write-once-$(cat /proc/sys/kernel/random/boot_id)" || {
    echo 'STOP: a BAR2 write attempt already occurred in this boot'; exit 3;
}
echo 'BEGIN one BAR2 no-op config write, decode disabled'
setpci -s "$endpoint" 18.L=0000000c
guard
readback=$(setpci -s "$endpoint" 18.L); guard
[[ $readback == "$low" ]] || exit 3
echo 'PASS: no-op BAR2 write/readback; no matched wire completion claim'
echo 'BEGIN lower BAR2 sizing write; no CPU MMIO access'
setpci -s "$endpoint" 18.L=ffffffff
guard
mask=$(setpci -s "$endpoint" 18.L); guard
printf 'BAR2_MASK=%s\n' "$mask"
setpci -s "$endpoint" "18.L=$low"
guard
restored=$(setpci -s "$endpoint" 18.L); guard
[[ $restored == "$low" ]] || { echo 'STOP: BAR2 restore mismatch'; exit 3; }
[[ $mask =~ ^[[:xdigit:]]{8}$ && $mask != ffffffff ]] || exit 3
printf '%s\n' "$mask" > "$out/bar2-mask.txt"
echo 'PASS: lower sizing mask collected and original BAR2 restored; no resource assigned'
