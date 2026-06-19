#!/usr/bin/env bash
# Diagnose whether the CapCXL endpoint is visible below the expected CXL host.
set -u

HOST_BUS="${CAPCXL_HOST_BUS:-0000:14}"
PF0="${CAPCXL_PF0_BDF:-0000:15:00.0}"
PF1="${CAPCXL_PF1_BDF:-${PF0%.*}.1}"
DO_RESCAN=0

if [ "${1:-}" = "--rescan" ]; then
  DO_RESCAN=1
fi

have() {
  command -v "$1" >/dev/null 2>&1
}

device_exists() {
  [ -e "/sys/bus/pci/devices/$1" ]
}

echo "=== CapCXL Host Enumeration Check ==="
echo "Host bus: $HOST_BUS"
echo "Expected PF0: $PF0"
echo "Expected PF1: $PF1"

if [ "$DO_RESCAN" -eq 1 ]; then
  echo ""
  echo "--- PCI Rescan ---"
  echo 1 > /sys/bus/pci/rescan
  sleep 2
fi

echo ""
echo "--- PCI Tree Around Host ---"
if have lspci; then
  lspci -tv | sed -n '1,220p'
else
  echo "lspci not found"
fi

echo ""
echo "--- Devices On Expected Buses ---"
if have lspci; then
  lspci -Dnn | awk -v host="$HOST_BUS" '
    BEGIN {
      split(host, h, ":");
      host_prefix = h[1] ":" h[2] ":";
    }
    $1 ~ "^" host_prefix || $1 ~ /^0000:15:/ || $1 ~ /^0000:16:/ ||
    $0 ~ /Altera|CXL|8086:0b25/ { print }
  '
else
  find /sys/bus/pci/devices -maxdepth 1 -type l -printf '%f\n' | sort
fi

echo ""
echo "--- Expected Functions ---"
for dev in "$PF0" "$PF1"; do
  if device_exists "$dev"; then
    echo "$dev present"
    [ -r "/sys/bus/pci/devices/$dev/vendor" ] && printf "  vendor=%s" "$(cat "/sys/bus/pci/devices/$dev/vendor")"
    [ -r "/sys/bus/pci/devices/$dev/device" ] && printf " device=%s" "$(cat "/sys/bus/pci/devices/$dev/device")"
    [ -r "/sys/bus/pci/devices/$dev/class" ] && printf " class=%s" "$(cat "/sys/bus/pci/devices/$dev/class")"
    echo
    have lspci && lspci -s "$dev" -vv 2>/dev/null | grep -E "LnkCap:|LnkSta:|Region|Capabilities:.*CXL|Designated Vendor-Specific|DVSEC" | sed 's/^/  /'
  else
    echo "$dev missing"
  fi
done

echo ""
echo "--- CXL Core View ---"
if have cxl; then
  cxl list -vv -p all -D -M -E 2>&1 | sed -n '1,260p'
else
  echo "cxl tool not found"
fi

echo ""
echo "--- Recent CXL/PCIe Kernel Messages ---"
dmesg -T 2>/dev/null | grep -Ei 'pci|pcie|cxl|aer|altera|14:0|15:0|16:0|training|not ready|BAR|resource' | tail -120 || true

echo ""
echo "--- Diagnosis ---"
if device_exists "$PF0" && device_exists "$PF1"; then
  echo "PASS: expected two PFs are visible. For the current two-PF hack this should be one endpoint with functions .0 and .1."
  exit 0
fi

if find /sys/bus/pci/devices -maxdepth 1 -type l -printf '%f\n' | grep -Eq "^${HOST_BUS}:(02|04|06|08)\\."; then
  echo "FAIL: downstream root port exists, but expected endpoint/PFs are missing. Focus on FPGA link training, PERST/refclk, and endpoint config."
  exit 2
fi

echo "FAIL: no downstream root port is visible under $HOST_BUS."
echo "This is earlier than driver binding. For non-hotplug CXL slots, program the FPGA before host PCIe enumeration and cold reboot, or use a host/root-port mode that exposes the port at boot."
exit 3
