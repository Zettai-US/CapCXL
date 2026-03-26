# CapCXL IA-780i Pinout and Constraint Guide

## Overview

Recovered constraint files contain complete pin mappings and device configuration for the BittWare IA-780i board.

### Files

- **`ia780i_device_bbrev1.tcl`** (970 lines)
  - Device and board configuration
  - PCIe pin assignments
  - DDR4 memory interfaces
  - General clocking
  - F-tile (QSFP-DD) interfaces
  - HPS interfaces
  - GPIO and control signals
  - Automatic sourced by QSF: `source ia780i_device_bbrev1.tcl`

- **`constraints/cxltyp2_quartus_constraints_ed_en.tcl`** (63 lines)
  - CXL Type 2 specific timing constraints
  - PLL timing assertions
  - Reset sequencing

## Key Device Configuration

### FPGA Device
```tcl
set_global_assignment -name FAMILY "Agilex 7"
set_global_assignment -name DEVICE AGIB023R18A1E1V
```

### Device Variant
- **VR2**: Refers to variant/revision code AGIB023R18A1E1V (different from earlier AGFB027R29A1E1VB reference)
- This is the actual device on BittWare IA-780i boards

## Key Pin Groups

### PCIe Interface (R-Tile, Bank 14C)
- **PCIe_REFCLK0**, **PCIe_REFCLK1**: Reference clocks
- **PCIE_RX_P/N[0:15]**: 16-lane receive (x8x8 bifurcated)
- **PCIE_TX_P/N[0:15]**: 16-lane transmit
- **PERST_L**: PCIe reset
- **All in Bank 14C** (high-speed I/O for CXL Gen5)

### User Clock Interface (Bank 3A)
```tcl
set_location_assignment PIN_A25 -to USER_CLK        # 100 MHz differential
set_location_assignment PIN_B24 -to U1PPS            # 1PPS clock
set_location_assignment PIN_J23 -to CLKA             # External clock
```

### DDR4 Memory (Port 0 & Port 1)
- Bank-specific pin assignments for address, data, control
- Reference clocks for calibration
- Impedance matching constraints

### F-Tile (QSFP-DD Interfaces)
- Transceiver preservation constraints
- Channel mapping for dual QSFP-DD

### HPS DDR4 (Arm Hard Processor System)
- Separate memory interface for HPS subsystem

## How to Use These Constraints

### Method 1: Automatic (Recommended)
The QSF file includes:
```tcl
source ia780i_device_bbrev1.tcl
```

When Quartus opens the project, it automatically sources this TCL file, which:
1. Sets device to AGIB023R18A1E1V
2. Applies all pin assignments
3. Configures I/O standards and termination
4. Sets board-specific parameters

### Method 2: Manual Application
If constraints aren't being loaded:

1. **In Quartus GUI:**
   - Project > Settings
   - Go to Files tab
   - Add TCL script: `ia780i_device_bbrev1.tcl`

2. **Via Command Line:**
   ```bash
   quartus_map --read_settings_files=on ia780i_golden_top_bbrev1 \
     -c ia780i_golden_top_bbrev1
   ```

## PCIe Pin Mapping Example

From `ia780i_device_bbrev1.tcl` (lines 100+):

```tcl
# PCIe R-Tile Bank 14C
# Lanes 0-15 for CXL Gen5 x16 (bifurcated x8+x8)

# RX lanes (from host CPU)
set_location_assignment PIN_<name> -to PCIE_RX_P[0]
set_location_assignment PIN_<name> -to PCIE_RX_N[0]
...

# TX lanes (to host CPU)
set_location_assignment PIN_<name> -to PCIE_TX_P[0]
set_location_assignment PIN_<name> -to PCIE_TX_N[0]
...

# Reference clocks
set_location_assignment PIN_<name> -to PCIE_REFCLK0
set_location_assignment PIN_<name> -to PCIE_REFCLK1

# Reset
set_location_assignment PIN_<name> -to PERST_L
```

**All PCIe pins use high-speed I/O standards** (not GPIO) for Gen5 transceivers.

## Constraint Source Hierarchy

When Quartus processes the project:

1. **Load QSF** (`ia780i_golden_top_bbrev1.qsf`)
2. **Source device TCL** → `ia780i_device_bbrev1.tcl`
3. **Load RTL files** (CapCXL modules, Intel CXL IP)
4. **Apply CXL constraints** → `constraints/cxltyp2_quartus_constraints_ed_en.tcl`
5. **User edits** (in Assignments editor, highest priority)

## Why Pin Placement Matters

### The Fitter Error
```
Error (175020): Cannot place PCIE_TX_N[8] at PIN_Y40
  Required: HSIO (High-Speed I/O)
  Provided: GPIO (General Purpose I/O)
```

**Root cause**: Pin assignments must match physical chip capabilities:
- **CXL/PCIe Gen5** → Requires **HSIO capable** pins in **Bank 14C** (transceiver bank)
- **GPIO** → General I/O pins, cannot support 16 Gbps+ signaling

**Solution**: The recovered TCL file has correct HSIO pin assignments for the R-tile.

## Recovery Summary

| File | Status | Lines | Notes |
|------|--------|-------|-------|
| `ia780i_device_bbrev1.tcl` | ✓ Recovered | 970 | Complete pinout for AGIB023R18A1E1V |
| `cxltyp2_quartus_constraints_ed_en.tcl` | ✓ Recovered | 63 | CXL timing constraints |
| QSF sourcing | ✓ Verified | - | File already sources device TCL |

## Next Steps

1. **Verify device in QSF matches TCL**:
   ```bash
   grep "^set_global_assignment.*DEVICE" ia780i_device_bbrev1.tcl
   ```
   Should show: `AGIB023R18A1E1V` (VR2 variant)

2. **Re-run Quartus with recovered constraints**:
   ```bash
   quartus_fit --read_settings_files=on ia780i_golden_top_bbrev1
   ```

3. **Expected result**: Fitter should now find valid HSIO locations for PCIe pins (no pin placement errors)

4. **If still failing**:
   - Check for pin conflicts in output
   - Verify bank voltage assignments
   - Confirm transceiver preservation settings

## References

- BittWare IA-780i documentation: https://developer.bittware.com/
- Intel Agilex 7 R-tile CXL guide: Device datasheet section 4 (PCIe Gen5)
- Quartus Pin Assignment best practices: Help > Documentation > Device Pin Assignment

---

**Device Variant**: VR2 = AGIB023R18A1E1V (Agilex 7)
**Board**: BittWare IA-780i (CXL Gen5 x8x8 capable)
