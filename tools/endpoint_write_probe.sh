#!/usr/bin/env bash
# Two phases keep endpoint identity reads outside the RX-triggered capture.
set -euo pipefail
port=0003:00:00.0
endpoint=0003:01:00.0
[[ $EUID == 0 ]] || { echo 'Run as root'; exit 2; }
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
case ${1:-} in
  --prepare)
    probe=${2:-aer}
    [[ $probe == aer || $probe == command ]] || { echo 'Probe must be aer or command'; exit 2; }
    healthy || exit 3
    [[ ! -e /sys/bus/pci/devices/$endpoint/driver ]] || { echo 'STOP: endpoint driver bound'; exit 3; }
    id=$(setpci -s "$endpoint" 0.L)
    healthy || exit 3
    [[ $id == 0ddb8086 ]] || exit 3
    file=$(mktemp /tmp/capcxl-write-attest.XXXXXX)
    cat /proc/sys/kernel/random/boot_id > "$file"
    printf '%s\n' "$id" "$(date +%s)" "$probe" >> "$file"
    if [[ $probe == command ]]; then
        command=$(setpci -s "$endpoint" 04.W)
        healthy || exit 3
        [[ $command =~ ^[0-9a-fA-F]{4}$ ]] || exit 3
        printf '%s\n' "$command" >> "$file"
    fi
    echo "Attestation: $file (valid for 150 seconds; probe=$probe)"
    ;;
  --write)
    file=${2:?missing root-owned attestation}
    [[ -f $file && ! -L $file && $(stat -c %u "$file") == 0 && $(stat -c %a "$file") == 600 ]] || exit 2
    mapfile -t proof < "$file"
    [[ ${#proof[@]} -ge 4 && ${proof[0]} == "$(cat /proc/sys/kernel/random/boot_id)" && ${proof[1]} == 0ddb8086 && ${proof[2]} =~ ^[0-9]+$ ]] || exit 2
    probe=${proof[3]}
    [[ $probe == aer || $probe == command ]] || exit 2
    [[ $probe == aer && ${#proof[@]} == 4 || $probe == command && ${#proof[@]} == 5 && ${proof[4]} =~ ^[0-9a-fA-F]{4}$ ]] || exit 2
    age=$(( $(date +%s) - proof[2] ))
    (( age >= 0 && age <= 150 )) || { echo 'STOP: stale attestation'; exit 3; }
    [[ ! -e /sys/bus/pci/devices/$endpoint/driver ]] || exit 3
    healthy || exit 3
    out=$(mktemp -d /tmp/capcxl-write-probe.XXXXXX)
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
    # Consume atomically: even concurrent invocations cannot reuse this proof.
    mv -- "$file" "$out/attestation.txt"
    setpci -s "$port" 104.L 110.L 118.L 130.L 276.W 278.W 27c.L 82.W > "$out/root-before.txt"
    if [[ $probe == command ]]; then
        echo "BEGIN single endpoint 04.W=${proof[4]}; exact-value command-register control; no endpoint read in this phase"
        setpci -s "$endpoint" "04.W=${proof[4]}"
    else
        echo 'BEGIN single endpoint 104.L=00000000; no endpoint identity read in this phase'
        setpci -s "$endpoint" 104.L=00000000
    fi
    echo 'END non-posted configuration write; host return is not completion proof'
    healthy || { echo 'STOP: containment; no endpoint read'; exit 3; }
    sleep 0.2
    healthy || { echo 'STOP: delayed containment; no endpoint read'; exit 3; }
    echo 'PASS: no DPC through guard interval; device-side matched completion still required'
    ;;
  *) echo 'usage: endpoint_write_probe.sh --prepare [aer|command] | --write attestation'; exit 2 ;;
esac
