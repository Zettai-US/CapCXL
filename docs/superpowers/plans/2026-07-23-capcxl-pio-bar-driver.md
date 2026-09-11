# CapCXL PIO BAR And Driver Repair Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Produce a non-programmed IA-780I SOF whose CXL.io BAR reaches the CapCXL CEU/SAT CSRs, and rebuild a fail-closed current-kernel driver that assigns the two live CapCXL PFs to Type2 and Type3 roles.

**Architecture:** Retain the imported `cxl_t3_2slice` hard IP and its working component/device capability registers. Replace the example PIO top's empty RAM backend with an exported 256-bit Avalon-MM interface, adapt single-lane 256-bit BAR requests to the 64-bit CapCXL CSR router, and keep the existing CAFU sideband router separate. The driver recognizes the live two-PF PCI identity only after PF0 BAR0 returns the CapCXL magic and capability bitmap.

**Tech Stack:** SystemVerilog, Python `unittest`, Icarus Verilog or Verilator, Linux CXL driver modules, Quartus Prime Pro 25.1

---

### Task 1: Add failing BAR datapath tests

**Files:**
- Create: `tools/test_capcxl_bar_path.py`
- Create: `rtl/tb/tb_capcxl_avmm_256to64.sv`

- [x] Require the QSF to select a local exported PIO top and corrected BAM AVMM source.
- [x] Require the CXL.io bridge to expose BAR Avalon-MM signals and the design top to connect them through a 256-to-64 adapter.
- [x] Test lane selection, read placement, byte enables, write completion, unsupported bursts, and multi-lane rejection.
- [x] Run the focused tests and confirm they fail because the local PIO top and adapter do not exist.

### Task 2: Export and repair the PIO BAR backend

**Files:**
- Create: `rtl/cxl_pio/capcxl_cxl_pio_ed_top.sv`
- Create: `tools/prepare_capcxl_pio_ip.py`
- Generate: `rtl/cxl_pio/generated/intel_pcie_bam_v2_avmm_intf.sv`
- Modify: `ia780i_golden_top_bbrev1.qsf`

- [x] Instantiate the proven Intel PIO/default-config blocks at 256-bit width and export their Avalon-MM master.
- [x] Generate a local BAM AVMM source from vendor collateral with the BAR out-of-range check corrected to reject address bits above the configured aperture.
- [x] Replace the vendor empty-memory PIO top and BAM assignment in the active QSF.
- [x] Verify the generated source is deterministic and the structural tests reject the old empty-RAM path.

### Task 3: Implement and wire the BAR width adapter

**Files:**
- Create: `rtl/capcxl_avmm_256to64.sv`
- Modify: `rtl/capcxl_cxl_io_bridge.sv`
- Modify: `rtl/capcxl_g5x8x2_top.sv`
- Modify: `ia780i_golden_top_bbrev1.qsf`

- [x] Implement one-outstanding-request Avalon-MM adaptation from 256-bit aligned requests to one selected 64-bit CSR lane.
- [x] Return read data in the requesting lane and propagate OKAY/SLVERR/DECERR responses without dropping backpressure.
- [x] Route the new BAR path in `ip2hdm_clk` to a private CapCXL router that owns CEU/SAT and magic/caps.
- [x] Leave the hard-IP CAFU router on its existing clock for hard-IP sideband/HDM behavior, with its CEU/SAT outputs disconnected from the functional units.
- [x] Run the RTL testbench and structural tests to green.

### Task 4: Repair the driver identity contract

**Files:**
- Modify: `/home/victoryang00/cxl/drivers/cxl/capcxl_identity.h`
- Modify: `/home/victoryang00/cxl/drivers/cxl/cxl_type2_accel.c`
- Modify: `/home/victoryang00/cxl/drivers/cxl/test_capcxl_identity.c`

- [x] Encode the observed PF0/PF1 class `0x120000`, revision `0x02`, and device `8086:0ddb` as candidate identity.
- [x] Keep role assignment fail-closed on PF0 BAR0 magic `0x43415043584c0001` and required capability bits.
- [x] Assign PF0 to the Type2 accelerator and PF1 to the Type3 memory role only after the full identity check.
- [x] Run the identity unit test, build against kernel `6.18.0-rc5`, and verify module vermagic.
- [x] Do not load the module and do not online memory.

### Task 5: Harden verification and run regressions

**Files:**
- Modify: `tools/verify_cxl_x8x8.py`
- Modify: `tools/test_verify_cxl_x8x8.py`
- Verify: `tools/test_capcxl_reset_contract.py`

- [x] Replace the current CXL.io and identity constant checks with end-to-end connectivity checks.
- [x] Require the fixed BAM aperture expression and reject any active empty PIO RAM backend.
- [x] Run all focused Python and RTL tests, `git diff --check`, and Quartus analysis/elaboration.

### Task 6: Generate and audit the SOF

**Files:**
- Generate: `output_files/ia780i_golden_top_bbrev1.sof`
- Inspect: `output_files/ia780i_golden_top_bbrev1.sta.rpt`

- [x] Set `LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat`.
- [x] Run synthesis, fitter, timing analysis, and assembler for revision `ia780i_golden_top_bbrev1`.
- [x] Treat any setup/recovery/removal timing failure as a failed image gate and iterate until timing is signed off or report the exact unresolved blocker.
- [x] Record SOF timestamp, byte size, SHA-256, embedded target, and timing summary.
- [x] Do not program the FPGA.
