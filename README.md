# CapCXL

CapCXL is scoped to one CXL Gen5 2x8 design on the BittWare IA-780i:

- Port 0, lanes 0-7: CXL Type 2 device with a 512-bit HDM AXI path, CEU token verification, CHERI-style shadow registers, C-bit enforcement, and an on-chip SRAM backend. It does not use DDR.
- Port 1, lanes 8-15: CXL Type 3 DDR memory-expander path with a 512-bit HDM AXI path, SAT access control, and IA-780i DDR4 SODIMM wiring.
- Shared control: SPDM/DOE key provisioning for the CEU and CAFU AVMM MMIO for CEU/SAT control.

Old PCIe Platform Designer, BAM, mem2nvme, generated object, and stale status artifacts were removed from the active tree. The project file now builds the CapCXL CXL path, not the legacy PCIe wrapper.

## Current Hardware Status

The active source topology is:

```text
Host
  |
  | CXL Gen5 x16, split as x8 + x8
  v
Intel R-tile CXL IP
  |
  +-- HDM0, 512-bit AXI -> CEU -> SRAM
  |      Type 2 target: shadow registers, bounds/perms, C-bit, faults
  |
  +-- HDM1, 512-bit AXI -> SAT -> mc_top channel 1 -> DDR4 P1
         Type 3 target: DDR memory expander with host/region permissions
```

Important limitation: the recovered `intel_rtile_cxl_top_cxltyp2_ed` wrapper now exposes both `ip2hdm_aximm0` and `ip2hdm_aximm1`, and the CapCXL RTL connects HDM1 into the Type 3/SAT path. The generated Intel IP metadata is still one `CXLx16` Type 2 instance, not two independent x8 endpoints. Enumeration as two BDFs still requires regenerating the Intel R-tile CXL IP topology as two endpoint instances, with port 0 as Type 2 SRAM/no-DDR and port 1 as Type 3 memory.

The IA-780i DDR pins are now connected at the board top. The build still uses `rtl/mc_emif_avmm_shim.sv` because the real IA-780i EMIF wrapper references generated `dram0_ddr2666_32gb` and `dram1_ddr2666_32gb` modules that are not present in this checkout.

## Source Map

Core RTL:

- `rtl/capcxl_pkg.sv`: shared parameters, MMIO offsets, CEU/SAT types.
- `rtl/capability_extension_unit.sv`: token decode, shadow-register checks, C-bit setting, revocation, MMIO.
- `rtl/capcxl_hdm_interceptor.sv`: Type 2 HDM AXI interception for CEU checks.
- `rtl/capcxl_sat_interceptor.sv`: Type 3 HDM AXI interception for SAT checks.
- `rtl/capcxl_axi_sram.sv`: Type 2 SRAM backend after CEU verification.
- `rtl/capcxl_access_control.sv`: SAT table and permission lookup.
- `rtl/capcxl_spdm_engine.sv`: DOE/SPDM key provisioning model.
- `rtl/capcxl_g5x8x2_top.sv`: CXL IP, Type 2, Type 3, SPDM, and DDR controller integration.
- `rtl/mc_top/`: Intel CXL memory-controller collateral.
- `rtl/mc_emif_avmm_shim.sv`: compile-time EMIF stand-in until IA-780i DDR IP is regenerated.

Project/top-level files:

- `ia780i_golden_top.v`: IA-780i board top with PCIe/CXL and P0/P1 DDR4 ports.
- `ia780i_golden_top_bbrev1.qsf`: Quartus project settings for the CapCXL CXL target.
- `intel_rtile_cxl_top_cxltyp2_ed.ip` and `intel_rtile_cxl_top_cxltyp2_ed/`: recovered Intel R-tile CXL IP.
- `constraints/cxltyp2_quartus_constraints_ed_en.tcl`: timing/fitter settings from the CXL example design.

Software/compiler support:

- `compiler/CapCXLPass/`: LLVM pass for CapCXL allocation instrumentation.
- `sw/runtime/`: host runtime and MMIO helper code.
- `docs/CAPCXL_WORKLOADS_COMPILER.md`: workload/runtime notes.

## Build

Quartus Prime Pro 25.1 is the expected toolchain.

```bash
quartus_sh --flow compile ia780i_golden_top_bbrev1
```

For staged bring-up:

```bash
quartus_syn --read_settings_files=on ia780i_golden_top_bbrev1
quartus_fit --read_settings_files=on ia780i_golden_top_bbrev1
quartus_sta ia780i_golden_top_bbrev1
quartus_asm ia780i_golden_top_bbrev1
```

## Next Required Hardware Work

1. Regenerate the R-tile CXL IP for the actual two-endpoint 2x8 target with Port 0 as Type 2 SRAM/no-DDR and Port 1 as Type 3 memory.
2. Regenerate or restore the IA-780i DDR4 EMIF module for the Type 3 64-bit SODIMM port, then replace `rtl/mc_emif_avmm_shim.sv` with `rtl/mc_top/mc_emif_avmm.sv`.
3. Re-run synthesis/fitter/timing after the real CXL and DDR IP are present.
4. Add top-level simulation around CEU, SAT, SPDM, and the two HDM channels.
