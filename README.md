# CapCXL

CapCXL is currently scoped to a CXL Gen5 two-function bring-up on the BittWare
IA-780i:

- PF0/function 0: CXL Type2-like path with a 512-bit HDM AXI path, CEU token verification, CHERI-style shadow registers, C-bit enforcement, and an on-chip SRAM backend. It does not use DDR.
- PF1/function 1: CXL Type3 memory-expander path with a 512-bit HDM AXI path, SAT access control, and IA-780i DDR4 SODIMM wiring.
- Shared control: SPDM/DOE key provisioning for the CEU and CAFU AVMM MMIO for CEU/SAT control.

Old PCIe Platform Designer, BAM, mem2nvme, generated object, and stale status artifacts were removed from the active tree. The project file now builds the CapCXL CXL path, not the legacy PCIe wrapper.

## Current Hardware Status

The active source topology is:

```text
Host
  |
  | CXL Gen5 x16
  v
imported cxl_t3_2slice Intel R-tile CXL IP
  |
  +-- PF0/function 0, HDM0, 512-bit AXI -> CEU -> SRAM
  |      Type2-like target: shadow registers, bounds/perms, C-bit, faults
  |
  +-- PF1/function 1, HDM1, 512-bit AXI -> SAT -> mc_top channel 1 -> DDR4 P1
         Type 3 target: DDR memory expander with host/region permissions
```

Important limitation: this is not two independent physical x8 endpoints. The
imported `cxl_t3_2slice` IP is still one `CXLx16` / `cxl_x16_up` hard-IP
topology. The active hack patches PF0's class code to Type2-like while leaving
PF1 as Type3, so the expected Linux shape is two functions on one endpoint, for
example `15:00.0` and `15:00.1`.

With the Quartus 25.1 install in this workspace, the top-level CXL generator advertises only `CXLx16`; the lower-level split option is `PIPE Directx8 + CXLx8`, which is not two CXL x8 endpoints.

## Experimental Dual-Endpoint IP Hack

`tools/hack_cxl_dual_endpoint.py` records the unsupported generator experiments used to probe whether Quartus 25.1 can be forced into the target topology:

```bash
# Hidden Intel split option: generates, but it is one PIPE-direct x8 plus one CXL x8.
./tools/hack_cxl_dual_endpoint.py --mode pipe-direct

# Stronger fake option: injects "CXLx8 + CXLx8" and maps it to lower pcie_x8x8.
./tools/hack_cxl_dual_endpoint.py --mode forged-dual --out-dir ip_hack/cxl_dual_endpoint_forged

# Restore installed Quartus generator Tcl files from the script-created backups.
./tools/hack_cxl_dual_endpoint.py --restore
```

Current result: the pipe-direct mode produces Type2 and Type3 candidates, but verifier output shows `PIPE Directx8 + CXLx8`, not two CXL endpoints. The forged-dual mode reaches lower `pcie_x8x8` topology, but `qsys-generate` rejects the CXL AST/full-TLP-bypass configuration with RNR rules such as `virtual_functional_mode_rule`, `virtual_num_of_pf_rule`, and `CVP BAR` validation. In other words, the public Quartus 25.1 CXL top wrapper cannot be turned into Type2+Type3 dual CXL x8 endpoints by parameter and wrapper hacks alone.

The IA-780i DDR pins are now connected at the board top. The build still uses `rtl/mc_emif_avmm_shim.sv` because the real IA-780i EMIF wrapper references generated `dram0_ddr2666_32gb` and `dram1_ddr2666_32gb` modules that are not present in this checkout.

## Source Map

Architecture diagrams: [CapCXL 系统框图](docs/CAPCXL_BLOCK_DIAGRAMS.md)
(current board datapath, control/key paths, and standalone CHERI/FAM core).

Core RTL:

- `rtl/capcxl_pkg.sv`: shared parameters, MMIO offsets, CEU/SAT types.
- `rtl/capability_extension_unit.sv`: token decode, shadow-register checks, C-bit setting, revocation, MMIO.
- `rtl/capcxl_hdm_interceptor.sv`: Type 2 HDM AXI interception for CEU checks.
- `rtl/capcxl_sat_interceptor.sv`: Type 3 HDM AXI interception for SAT checks.
- `rtl/capcxl_axi_sram.sv`: Type 2 SRAM backend after CEU verification.
- `rtl/capcxl_access_control.sv`: SAT table and permission lookup.
- `rtl/capcxl_spdm_engine.sv`: DOE/SPDM key provisioning model.
- `rtl/capcxl_g5x8x2_top.sv`: imported CXL IP, PF0 Type2-like path, PF1 Type3 path, SPDM, and DDR controller integration.
- `rtl/mc_top/`: Intel CXL memory-controller collateral.
- `rtl/mc_emif_avmm_shim.sv`: compile-time EMIF stand-in until IA-780i DDR IP is regenerated.

Project/top-level files:

- `ia780i_golden_top.v`: IA-780i board top with PCIe/CXL and P0/P1 DDR4 ports.
- `ia780i_golden_top_bbrev1.qsf`: Quartus project settings for the CapCXL CXL target.
- `/root/cxl_type3_ssd/.../cxl_t3_2slice/cxl_t3_2slice_noipmeta.qip`: imported decrypted Type3 2-slice CXL IP source bundle, filtered to remove stale IP-upgrade metadata for Quartus 25.1.
- `/root/cxl_type3_ssd/.../cxl_t3_2slice/synth/cxl_t3_2slice.v`: PF0/PF1 class-code patch point.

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

1. If physical x8+x8 is required later, regenerate the R-tile CXL IP for the actual two-endpoint 2x8 target with Port 0 as Type 2 SRAM/no-DDR and Port 1 as Type 3 memory.
2. Regenerate or restore the IA-780i DDR4 EMIF module for the Type 3 64-bit SODIMM port, then replace `rtl/mc_emif_avmm_shim.sv` with `rtl/mc_top/mc_emif_avmm.sv`.
3. Re-run synthesis/fitter/timing after the real CXL and DDR IP are present.
4. Add top-level simulation around CEU, SAT, SPDM, and the two HDM channels.
