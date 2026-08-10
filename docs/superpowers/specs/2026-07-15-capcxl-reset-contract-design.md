# CapCXL Reset Contract Design

## Goal

Restore the reset behavior used by the enumerating IA-780I Type 2 reference
without changing CapCXL's existing `cxl_t3_2slice` two-PF topology.

## Scope

- Drive the CXL IP `nInit_done` input from `intel_reset_release`.
- Return a registered `usr2ip_cxlreset_ack` for each asserted
  `ip2usr_cxlreset_req`, using `ip2hdm_clk` and `ip2hdm_reset_n`.
- Preserve the E2VR0 device target, CXLx16 lane topology, PF identities,
  CXL.io bridge, Type 2 SRAM/CEU path, and Type 3 DDR/SAT path.
- Generate a new SOF, but do not program hardware automatically.

## Verification

Static contract tests must reject constant `nInit_done`, an unconnected reset
request, and a constant-low reset acknowledgement. Existing CapCXL structural
tests must continue to pass. Quartus synthesis, fitter, timing analysis, and
assembler reports remain separate gates; a generated SOF is not timing closure
or live enumeration proof.
