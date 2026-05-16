# CapCXL: Capability-Based Memory Protection for CXL

CapCXL implements hardware-enforced memory safety on CXL devices using x86 Linear Address Masking (LAM) and XOR-based capability tokens. It provides CHERI-style spatial and temporal memory safety without requiring CPU modifications, running on a BittWare IA-780i board with Intel Agilex 7 FPGA and CXL Gen5 R-tile.

## Target Platform

- **Board**: BittWare IA-780i
- **FPGA**: Intel Agilex 7 (AGIB027R29A1E1VB)
- **CXL IP**: Intel R-tile CXL Type 2 (`intel_rtile_cxl_top_cxltyp2_ed`)
- **Link**: CXL Gen5 x16, bifurcated as x8+x8
- **Memory**: 2x DDR4 SODIMM channels via Intel EMIF
- **Toolchain**: Quartus Prime Pro 25.1

## Architecture

```
  Host CPU (LAM-enabled)
       │ CXL Gen5 x16 (bifurcated x8+x8)
       │
┌──────▼──────────────────────────────────────────────────────────┐
│                    Intel CXL R-tile IP                          │
│               (intel_rtile_cxl_top_cxltyp2_ed)                 │
│                                                                 │
│  Port 0 (x8)                          Port 1 (x8)              │
│  CXL.cache + CXL.mem                  CXL.mem only             │
│  Type 2 Accelerator                   Type 3 Memory Expander   │
└──┬───────────┬──────────┬──────────────┬───────────┬────────────┘
   │AXI-MM     │CSR AVMM  │CAFU AVMM    │AXI-MM     │
   │           │          │             │           │
   ▼           ▼          ▼             ▼           │
┌──────┐  ┌────────┐ ┌─────────┐  ┌──────────┐     │
│ HDM  │  │ SPDM   │ │  CEU    │  │   SAT    │     │
│Inter-│  │Engine  │ │ MMIO   │  │ Inter-   │     │
│ceptor│  │(DOE    │ │Doorbell│  │ ceptor   │     │
│      │  │mailbox)│ │        │  │          │     │
│ CEU  │  └───┬────┘ └────────┘  │ Access   │     │
│verify│      │ derived key      │ Control  │     │
└──┬───┘      └──────────────┐   └────┬─────┘     │
   │                         │        │            │
   │    ┌────────────────────▼──┐     │            │
   │    │         CEU           │     │            │
   │    │  XOR token verify     │     │            │
   │    │  Shadow registers     │     │            │
   │    │  C-bit enforcement    │     │            │
   │    └───────────────────────┘     │            │
   │                                  │            │
   ▼                                  ▼            │
┌─────────────────────────────────────────┐        │
│              mc_top                      │        │
│     Intel CXL Memory Controller          │        │
│     (AXI-MM → EMIF AVMM bridge)         │        │
│     Channel 0          Channel 1         │        │
└──────┬──────────────────────┬────────────┘        │
       ▼                      ▼                     │
   ┌────────┐            ┌────────┐                 │
   │DDR4 Ch0│            │DDR4 Ch1│                 │
   │(Accel) │            │(Pool)  │                 │
   └────────┘            └────────┘                 │
```

## Security Mechanism

### Token Verification (CEU)

The Capability Extension Unit (CEU) enforces memory safety inline on the HDM AXI-MM path:

1. **Compiler encodes token**: Sets LAM bits [62:57] = `token XOR secret_key`
2. **CEU verifies**: Extracts LAM bits, XORs with its secret key
   - Result == 0 → valid: sets C-bit (bit 57), zeros LAM bits, forwards to DDR
   - Result != 0 → fault: raises interrupt, blocks access
3. **OS cannot forge**: The secret key is provisioned via SPDM, not accessible to OS

### Shadow Registers

16 CHERI-style shadow register entries, each containing:
- Base address and bound (spatial safety)
- RWX permissions
- Capability token
- Valid/C-bit flags

### Access Control (SAT)

The Source Address Table provides inter-host isolation for Type 3 shared memory:
- Per-host permission entries for DCD regions
- Global user group enforcement
- 256-entry table with host_id, group_id, region base/size, RWX permissions

### SPDM Key Provisioning

DMTF SPDM protocol (DSP0274) establishes the CEU's secret key:
- Mutual authentication between host and CXL device
- KEY_EXCHANGE derives a session key
- Derived key is auto-provisioned to CEU (cannot be set via MMIO once SPDM completes)
- Transport via CXL DOE (Data Object Exchange) mailbox

## RTL Modules

| Module | Description |
|--------|-------------|
| `capcxl_pkg.sv` | Common types, parameters, MMIO register map |
| `capability_extension_unit.sv` | Core CEU: XOR verify, shadow regs, MMIO doorbell |
| `capcxl_hdm_interceptor.sv` | AXI-MM interceptor for Port 0 (CEU path) |
| `capcxl_sat_interceptor.sv` | AXI-MM interceptor for Port 1 (SAT path) |
| `capcxl_access_control.sv` | SAT-based inter-host access control |
| `capcxl_spdm_engine.sv` | SPDM responder for secure key establishment |
| `cxl_type2_accelerator.sv` | Type 2 device wrapper (CEU + cache coherency) |
| `cxl_type3_device.sv` | Type 3 device wrapper (SAT + DCD management) |
| `capcxl_g5x8x2_top.sv` | Top-level integration with CXL IP and mc_top |
| `mc_emif_avmm_shim.sv` | EMIF AVMM shim (pending board-specific DDR4 config) |

### Intel IP (from CXL example design)

| Component | Description |
|-----------|-------------|
| `intel_rtile_cxl_top_cxltyp2_ed.ip` | CXL R-tile Type 2 IP (real Intel IP) |
| `rtl/mc_top/mc_top.sv` | CXL memory controller (AXI-MM to EMIF AVMM) |
| `rtl/mc_top/mc_emif_avmm.sv` | Real EMIF wrapper (requires board DDR4 config) |
| `rtl/mc_top/emif_ip/` | DDR4 EMIF IP cores |
| `rtl/mc_top/altecc_enc_dec_ip/` | ECC encoder/decoder IP |
| `rtl/mc_top/sip_quartus_ips/` | Request/response FIFO IPs |

## Building

```bash
# Set Quartus license
export LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat

# Full compile flow (synthesis + fitter + timing + assembler)
quartus_sh --flow compile ia780i_golden_top_bbrev1

# Or run stages individually:
quartus_syn --read_settings_files=on ia780i_golden_top_bbrev1
quartus_fit --read_settings_files=on ia780i_golden_top_bbrev1
quartus_sta ia780i_golden_top_bbrev1
quartus_asm ia780i_golden_top_bbrev1
```

## Workload and Compiler Bring-Up

The host-side LLVM pass/runtime path for Redis, Memcached, MongoDB, GAPBS, and
AMX LLM inference is documented in
[`docs/CAPCXL_WORKLOADS_COMPILER.md`](docs/CAPCXL_WORKLOADS_COMPILER.md).

## Project Structure

```
pcie_g4x8x2/
├── ia780i_golden_top.v              # Board top-level (IA-780i pin wrapper)
├── ia780i_golden_top_bbrev1.qsf     # Quartus settings (pin assignments, IP refs)
├── ia780i_golden_top_bbrev1.qpf     # Quartus project file
├── ia780i_device_bbrev1.tcl         # Board pin/device constraints
├── intel_rtile_cxl_top_cxltyp2_ed.ip  # CXL R-tile IP
├── intel_rtile_cxl_top_cxltyp2_ed/    # CXL IP generated files
├── constraints/                      # Synthesis/fitter constraints
├── rtl/
│   ├── capcxl_pkg.sv                # CapCXL package
│   ├── capability_extension_unit.sv # CEU core
│   ├── capcxl_hdm_interceptor.sv    # HDM AXI-MM interceptor (Port 0)
│   ├── capcxl_sat_interceptor.sv    # SAT AXI-MM interceptor (Port 1)
│   ├── capcxl_access_control.sv     # SAT access control
│   ├── capcxl_spdm_engine.sv       # SPDM key provisioning
│   ├── cxl_type2_accelerator.sv    # Type 2 device wrapper
│   ├── cxl_type3_device.sv         # Type 3 device wrapper
│   ├── capcxl_g5x8x2_top.sv       # Top-level integration
│   ├── mc_emif_avmm_shim.sv       # EMIF shim (DDR4 tie-off)
│   └── mc_top/                     # Intel CXL memory controller
│       ├── mc_top.sv               # Memory controller top
│       ├── mc_emif_avmm.sv         # Real EMIF wrapper
│       ├── ddr_mc_top_common_pkg.sv
│       ├── hdm_axi_if_pkg.sv
│       ├── mc_ecc_pkg.sv
│       ├── mc_single_chan_*.sv     # Per-channel submodules
│       ├── emif_ip/               # DDR4 EMIF IP
│       ├── altecc_enc_dec_ip/     # ECC IP
│       └── sip_quartus_ips/       # FIFO IPs
└── ip/pcie_g4x8x2/               # Platform Designer subsystem
```

## Current Status

- **Synthesis**: Passes (0 errors)
- **Fitter**: Passes (0 errors, ~33 min, ~20GB RAM)
- **Timing Analyzer**: Passes (0 errors)
- **Assembler**: Passes (0 errors)

### What's real vs. shim

| Component | Status |
|-----------|--------|
| CXL R-tile IP | Real Intel IP |
| mc_top (memory controller) | Real Intel RTL |
| mc_top submodules (ECC, FIFOs, CDC) | Real Intel IP/RTL |
| mc_emif_avmm | **Shim** (real EMIF requires board DDR4 config) |
| CapCXL security modules | Custom RTL |

### Remaining integration work

1. **DDR4 EMIF**: Configure EMIF IP for IA-780i SODIMM specs (64-bit DQ, 8 DQS, non-ECC) and replace the `mc_emif_avmm_shim` with the real `mc_emif_avmm`
2. **DDR4 pin mapping**: Connect packed DDR4 arrays to board P0/P1_DDR4 pins
3. **Timing closure**: Optimize critical paths in the CapCXL security logic
4. **Functional verification**: Testbench for CEU token flow, SAT access control, SPDM handshake

## Security Model

1. **Intra-host (CEU)**: LAM-based XOR tokens enforce per-object capability semantics within a single host
2. **Inter-host (SAT)**: Source Address Table enforces per-host access control for shared CXL memory
3. **Key establishment (SPDM)**: Mutual authentication and secure key derivation prevent key theft
4. **Unforgeable tokens**: Only the compiler (with SPDM-derived key) can create valid tokens; OS cannot forge
5. **Spatial safety**: Shadow register bounds checking on every access
6. **Temporal safety**: Token revocation via MMIO doorbell command

## Requirements

- **CPU**: Intel with LAM support (Sapphire Rapids+) and CXL 2.0+
- **Board**: BittWare IA-780i (Intel Agilex 7 R-tile)
- **Toolchain**: Intel Quartus Prime Pro 25.1
- **CXL IP**: Intel R-tile CXL Type 2 example design

## References

- [CXL 3.0 Specification](https://www.computeexpresslink.org/)
- [Intel LAM Documentation](https://www.intel.com/content/www/us/en/developer/articles/technical/linear-address-masking-enabling.html)
- [DMTF SPDM Specification (DSP0274)](https://www.dmtf.org/standards/spdm)
- [CHERI ISA](https://www.cl.cam.ac.uk/research/security/ctsrd/cheri/)

## License

- Kernel module: GPL-2.0
- Userspace library: MIT
- RTL: Apache-2.0

## Authors

Victor Yang

---

*CapCXL: Bringing CHERI-style memory safety to commodity x86 systems via CXL*
