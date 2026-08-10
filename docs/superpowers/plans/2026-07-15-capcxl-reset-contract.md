# CapCXL Reset Contract Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restore the proven IA-780I CXL reset contract while retaining CapCXL's existing `cxl_t3_2slice` two-PF design.

**Architecture:** The board top feeds the CXL IP from Altera's Reset Release IP. The CapCXL wrapper registers the IP's CXL reset request into the acknowledgement signal on `ip2hdm_clk`, clearing the acknowledgement while `ip2hdm_reset_n` is low.

**Tech Stack:** SystemVerilog, Python `unittest`, Quartus Prime Pro 25.1

---

### Task 1: Encode the reset contract

**Files:**
- Modify: `tools/test_capcxl_reset_contract.py`

- [ ] Replace the constant-low `nInit_done` expectation with a Reset Release connection check.
- [ ] Add checks for registered request/ack wiring and rejection of the old tie-offs.
- [ ] Run `python3 -m unittest -v tools/test_capcxl_reset_contract.py` and confirm failures identify the two missing contracts.

### Task 2: Restore board-level reset release

**Files:**
- Modify: `ia780i_golden_top.v`

- [ ] Connect `.nInit_done(capcxl_ninit_done)` on `u_capcxl`.
- [ ] Leave the existing `intel_reset_release` instance and all board pin mappings unchanged.

### Task 3: Implement CXL reset acknowledgement

**Files:**
- Modify: `rtl/capcxl_g5x8x2_top.sv`

- [ ] Declare `ip2usr_cxlreset_req` and `usr2ip_cxlreset_ack` signals.
- [ ] Register the acknowledgement on `ip2hdm_clk`, clear it under `!ip2hdm_reset_n`, and otherwise copy the request.
- [ ] Connect the CXL IP request and acknowledgement ports; keep user-initiated reset disabled.

### Task 4: Verify and build

**Files:**
- Verify: `tools/test_capcxl_reset_contract.py`
- Verify: `tools/test_verify_cxl_x8x8.py`
- Generate: `output_files/ia780i_golden_top_bbrev1.sof`

- [ ] Run the focused and structural Python regressions and confirm they pass.
- [ ] Run `git diff --check` and the available RTL simulations.
- [ ] Run Quartus synthesis, fitter, timing analysis, and assembler with the host-bound license.
- [ ] Record the SOF timestamp, size, SHA-256, embedded target, and timing status without programming the board.
