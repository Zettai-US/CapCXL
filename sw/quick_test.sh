#!/bin/bash
# Quick CapCXL enumeration and BAR test
set -e

PF0="0000:15:00.0"
PF1="0000:16:00.0"
PF0_SYS="/sys/bus/pci/devices/$PF0"
PF1_SYS="/sys/bus/pci/devices/$PF1"

echo "=== CapCXL Quick Test ==="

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
if [ -f "$PF0_SYS/resource0" ]; then
    # Enable device first
    echo 1 > $PF0_SYS/enable 2>/dev/null || true
    # Try to read first 64 bytes of BAR0
    echo "Reading first 64 bytes of PF0 BAR0:"
    xxd -l 64 $PF0_SYS/resource0 2>/dev/null || echo "(resource0 not readable - need mmap)"
else
    echo "resource0 not found at $PF0_SYS/"
fi

echo ""
echo "--- BAR MMIO Read Test (PF1 SAT) ---"
if [ -f "$PF1_SYS/resource0" ]; then
    echo 1 > $PF1_SYS/enable 2>/dev/null || true
    echo "Reading first 64 bytes of PF1 BAR0:"
    xxd -l 64 $PF1_SYS/resource0 2>/dev/null || echo "(resource0 not readable - need mmap)"
else
    echo "resource0 not found at $PF1_SYS/"
fi

echo ""
echo "--- CXL Driver Check ---"
lsmod | grep -i cxl || echo "No CXL kernel modules loaded"
ls /dev/cxl/ 2>/dev/null && echo "CXL device nodes found" || echo "No /dev/cxl/ (load cxl_mem driver?)"

echo ""
echo "=== Test Complete ==="
