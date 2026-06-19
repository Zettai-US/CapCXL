#!/bin/bash
# Quick CapCXL enumeration and BAR test
set -e

PF0="${CAPCXL_PF0_BDF:-0000:15:00.0}"
PF1="${CAPCXL_PF1_BDF:-${PF0%.*}.1}"
PF0_RESOURCE="${CAPCXL_PF0_RESOURCE:-0}"
PF1_RESOURCE="${CAPCXL_PF1_RESOURCE:-0}"
PF0_SYS="/sys/bus/pci/devices/$PF0"
PF1_SYS="/sys/bus/pci/devices/$PF1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== CapCXL Quick Test ==="

if [ ! -e "$PF0_SYS" ] || [ ! -e "$PF1_SYS" ]; then
    echo ""
    echo "Expected PFs are not both enumerated:"
    [ -e "$PF0_SYS" ] && echo "  $PF0 present" || echo "  $PF0 missing"
    [ -e "$PF1_SYS" ] && echo "  $PF1 present" || echo "  $PF1 missing"
    echo ""
    if [ -x "$ROOT_DIR/tools/check_host_cxl_enumeration.sh" ]; then
        set +e
        "$ROOT_DIR/tools/check_host_cxl_enumeration.sh"
        diag_rc=$?
        set -e
        exit "$diag_rc"
    else
        echo "Run tools/check_host_cxl_enumeration.sh for root-port/link diagnosis."
        exit 2
    fi
fi

echo ""
echo "--- PF0 (Type 2 Accelerator / CEU) ---"
echo "Vendor: $(cat $PF0_SYS/vendor) Device: $(cat $PF0_SYS/device)"
echo "Class:  $(cat $PF0_SYS/class)"
echo "Link:   $(lspci -vvs $PF0 | grep LnkSta: | head -1 | xargs)"
echo "BAR0:   $(cat $PF0_SYS/resource | head -1)"
echo "Enable: $(cat $PF0_SYS/enable)"

echo ""
echo "--- PF1 (Type 3 Memory Expander / SAT) ---"
echo "Vendor: $(cat $PF1_SYS/vendor) Device: $(cat $PF1_SYS/device)"
echo "Class:  $(cat $PF1_SYS/class)"
echo "Link:   $(lspci -vvs $PF1 | grep LnkSta: | head -1 | xargs)"
echo "BAR0:   $(cat $PF1_SYS/resource | head -1)"
echo "Enable: $(cat $PF1_SYS/enable)"

echo ""
echo "--- CXL Capability Check ---"
# Check for CXL DVSEC (Designated Vendor-Specific Extended Capability)
for dev in $PF0 $PF1; do
    echo -n "$dev: "
    cxl_cap=$(lspci -vvs $dev 2>/dev/null | grep -i "cxl\|Designated Vendor-Specific\|DVSEC" | head -3)
    if [ -n "$cxl_cap" ]; then
        echo "$cxl_cap"
    else
        echo "(checking extended caps...)"
        lspci -vvs $dev 2>/dev/null | grep -i "Capabilities:.*\[" | tail -5
    fi
done

echo ""
echo "--- BAR MMIO Read Test (PF0 CEU) ---"
if [ -f "$PF0_SYS/resource$PF0_RESOURCE" ]; then
    # Enable device first
    echo 1 > $PF0_SYS/enable 2>/dev/null || true
    # Try to read first 64 bytes of BAR
    echo "Reading first 64 bytes of PF0 resource$PF0_RESOURCE:"
    xxd -l 64 "$PF0_SYS/resource$PF0_RESOURCE" 2>/dev/null || echo "(resource$PF0_RESOURCE not readable - need mmap)"
else
    echo "resource$PF0_RESOURCE not found at $PF0_SYS/"
fi

echo ""
echo "--- BAR MMIO Read Test (PF1 SAT) ---"
if [ -f "$PF1_SYS/resource$PF1_RESOURCE" ]; then
    echo 1 > $PF1_SYS/enable 2>/dev/null || true
    echo "Reading first 64 bytes of PF1 resource$PF1_RESOURCE:"
    xxd -l 64 "$PF1_SYS/resource$PF1_RESOURCE" 2>/dev/null || echo "(resource$PF1_RESOURCE not readable - need mmap)"
else
    echo "resource$PF1_RESOURCE not found at $PF1_SYS/"
fi

echo ""
echo "--- CXL Driver Check ---"
lsmod | grep -i cxl || echo "No CXL kernel modules loaded"
ls /dev/cxl/ 2>/dev/null && echo "CXL device nodes found" || echo "No /dev/cxl/ (load cxl_mem driver?)"

echo ""
echo "=== Test Complete ==="
