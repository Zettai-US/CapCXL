# CapCXL configuration-write to completion investigation

## Status and scope

Implementation checkout: `giga:/root/CapCXL-type3-mem-push`, branch `type3-mem`.
Independent project: `ia780i_type3_cfgtrace`, revision
`ia780i_type3_cfgtrace_bbrev1`. This does not replace the previous trace project.

The passive AVMM detail monitor passed a Verilator behavioral test. The
generator, CSV reviewer and negative build gate passed 21 Python unit tests.
These tests are not PCIe hardware validation. Analysis and elaboration completed
with zero errors, but emitted Warning 262004 (ignored SignalTap instances) and
generated default 128-sample analyzers instead of the requested 4096. That result
is rejected for board use. Full synthesis also completed with zero errors and
12074 warnings, retaining the ignored instances and default 128-sample,
single-bit analyzers. Explicit DNI settings generation did not resolve it.
Adding setup-view node indices did not resolve it in a second elaboration pass.
The ignored-instance issue was isolated with a minimal counter project:
Quartus 25.1 requires node metadata in `unified_setup_data_view` and `data_view`;
the earlier `setup_view` metadata was not sufficient. The corrected minimal
project synthesized an eight-bit, 4096-sample analyzer without the ignored
instance warning. An advanced-trigger variant of the full project subsequently
failed trigger HDL generation and is also rejected. The replacement uses one
basic high condition at the CAM write decode and don't-care local conditions
on cross-trigger receivers. The first full basic-trigger synthesis completed
with zero errors and 12148 warnings but left 1029 inputs unconnected: three
clocks, both 512-bit detail buses, and the detail trigger bit. It is rejected.
The unused-alias loss was reproduced in a minimal project; adding `keep` made
all requested inputs connect. The diagnostic top now keeps both detail buses.
Clock aliases are verified by native clock membership in the previous fitted
design: PLL wrapper `outclk_0` is SBR (8.000 ns), `outclk_1` is CAM (6.666 ns),
and the existing recorder's `ip2hdm_clk` is HIP (2.222 ns). The diagnostic top
uses that exposed HIP clock alias without a clock `keep` attribute. Corrected analysis/elaboration completed
at 2026-09-18 02:22:08 UTC without ignored-instance/partial-connection warnings.
Full synthesis completed at 02:32:28 UTC with zero errors and 12149 warnings.
The fail-closed width/depth/ignored-instance gate passed. The exact connection
tables contain all 1248/1779/1597 requested inputs for the three instances,
including acquisition clocks and both cross-trigger receivers, with zero
unconnected/missing inputs. Receipts are in `logs/qualified-connected/`.
The final native-clock rebuild passed fitting, multicorner STA and acquisition
clock checks and was temporarily loaded. These early receipts are historical;
see BUILD_QUALIFICATION.md and BOARD_RESULTS.md for final build and board status.

## Path and observation points

```text
HIP receive / segmented header
  -> cxl_io_rx_avst_parser_multiseg_top (header, valid, SOP/EOP)
  -> punit/pdecode1 (opcode, address, requester/tag, selected config write)
  -> punit/pcfgwrite1 (latched address, target function, readiness)
  -> internal register request / queue (RDL, mirror and response state)
  -> punit/pcfgrdrdy1 (completion-valid and status)
  -> phub/qsunit (completion queue and transaction fields)
  -> phub/aunit/a_arbiter1 (requester ID, tag, status, arbitration)
  -> gtunit/gto1/gtopf1 (completion header construction and SOP)
  -> cmb2avst/tx_side (header FIFO, full/empty, completion credits)
  -> cxl_io_avst_merger (header valid / ready)
  -> HIP transmit boundary
  -> physical link / host reception [not established by these taps]
```

This is an instrumentation map from the existing fitted netlist, not a proven
single-transaction trace. Synthesis proves these taps connect, not that their
field meanings or a hardware transaction have been validated. Intel
configuration logic is encrypted; it remains unchanged. SignalTap must resolve
every required observation point through the supported compiler flow.

PF0/PF1 user AVMM is a separate branch. Many internal configuration writes never
reach that branch. Both PFs now have raw request/response taps and a native-clock
detail monitor. A zero user-write count cannot prove the internal write was lost.

## Clock and trigger contract

The inventory uses timing constraints and register clock membership. It does not
use a register's clock pin as if that pin were a common clock net.

| Domain | Constraint period | Intended analyzer |
| --- | --- | --- |
| HIP | 2.222 ns | RX and TX boundaries, FIFO and credit state |
| CAM | 6.666 ns | Internal configuration and completion construction |
| SBR | 8.000 ns | PF0/PF1 user AVMM and lifetime counters |

These periods are constraints, not measured board frequencies. The CAM selected
configuration-write decode `p_slcfgwr1` is the master trigger. Other analyzers
receive that trigger; compiler validation of the fan-out remains mandatory.
All three must be started together. Installed Quartus 25.1 and the board host's
23.1 support `run_multiple_start`, queued `run` calls, and `run_multiple_end`.
`capture_cfg_completion.tcl` uses this interface rather than independent
sequential blocking acquisitions. Its queued marker is not an armed-state
receipt; only an actual capture matched to the host request proves acquisition.

Requested depth is 4096 with a centered trigger. Retained full windows are about
9.10/27.30/32.77 microseconds under these constraints, with roughly half after
the trigger. An absent late completion outside the window is unknown, not a
measured timeout. Cross-trigger synchronization and pipeline delays must be
accounted for before claiming cross-clock latency.

## PF detail ABI

Each PF exposes a 512-bit bus, with words numbered from least significant:

| Word | Content |
| --- | --- |
| 0 | Offered write episodes |
| 1 | Accepted write beats |
| 2 | Total write stall cycles, modulo 2^32 |
| 3 | Maximum write stall duration, saturating |
| 4 | Last offered address[21:0], byte enable[29:22], reserved[30], seen[31] |
| 5-6 | Last offered write payload |
| 7 | Last accepted address, byte enable and seen flag, same layout |
| 8-9 | Last accepted write payload |
| 10-11 | First offered-write cycle |
| 12-13 | Last accepted-write cycle |
| 14 | Current write stall duration, saturating |
| 15 | Interface reset, event flags and reset-fall count |

Word 15 bits: 0 interface-reset released, 1 first-offer-seen, 2 offered write
event, 3 accepted write event, 4 read-offer level, 5 accepted read event,
6 read response event, 7 reserved, 8-23 reset-fall count, 24-31 reserved.
Thus the offered-write event is bus bit 482, not bit 2.

Configuration POR clears history. Interface reset suppresses sampling and aborts
the current stall but preserves prior data/counters. A held stalled request
counts once as an offer; consecutive accepted writes count as separate beats.
No monitor drives or changes request, response, reset or PCIe control signals.

## Reproduction and qualification

Run from the remote checkout with the installed 25.1 toolchain, license
`/opt/altera_pro/25.1/lic_qsim_24_any.dat`, and at most eight compile workers.

1. Run `inventory_cfg_completion.tcl` against the previously fitted trace
   project. Preserve the TSV and tool log.
2. Run `inventory_cfg_clock_aliases.tcl` with the same licensed STA environment
   to verify logical aliases. Run `make_cfg_completion_stp.py` with the inventory,
   `--clock-aliases` TSV, and the installed Intel `Default.stp` template.
   Preserve the generated manifest and SHA-256 values. Physical clock target
   names from the fitted design cannot substitute for pre-synthesis tap names.
3. Run `setup_cfg_completion_project.tcl` to copy assignments into the independent
   diagnostic project, retaining all SystemVerilog packages in source order.
4. Use `quartus_stp` to validate settings, then perform analysis and synthesis.
5. Run `check_cfg_completion_build.py`. Any ignored instance, actual depth/width
   mismatch or failed/incomplete synthesis rejects the candidate. Passing this
   negative check alone does not prove tap connectivity.
   `review_cfg_connections.py` separately checks every expected data bit,
   acquisition clock, trigger input and cross-trigger against the actual
   compiler connection tables. Unconnected/missing/duplicate/unexpected inputs
   reject the result. A correct sample width alone is not a connection proof.
6. Require resolved-node/connectivity reports, correct cross-trigger wiring,
   all required taps, fitter completion, and setup/hold timing review before
   producing a hardware-qualified image. Do not silence missing taps.
7. Only after qualification, temporarily load the diagnostic image using the
   approved stream path. No reboot, flash write or startup-priority change.
8. Arm all analyzers; perform only one explicitly bounded configuration access.
   Preserve host root-port AER/DPC/link snapshots alongside the device capture.
   Do not disable DPC or increase timeout to conceal failure.

`qualify_cfg_completion.sh` provides synthesis, both fail-closed checks, full
fitting and multicorner STA with a fresh evidence directory and at most eight
workers. It deliberately stops before image assembly/loading so timing and
native-domain membership can be reviewed. It never programs or resets hardware.

Read-only board preflight at 02:24 UTC confirms IA-780I serial `9100125`, USB
card 0, BMC `1.3.1-6` and a currently configured transient `<stream image>`.
The flash table retains `ia780i_type3_mem_bbrev1.rbf` at priority 0. Raw JSON,
container ID and stream command help are in `logs/board-preflight-PC0Kkc/`.
This preflight does not establish diagnostic-image loading or device capture.

## Saved capture export and review

`capture_cfg_completion.tcl` takes a source STP, a fresh output directory,
verified JTAG cable/device names, and a bounded timeout (1-120 seconds). It queues
all three instances before starting acquisition and exports every CSV/VCD.
Partial acquisition/export is rejected. It performs no board programming,
PCIe configuration writes, reset, or rescan. Root JTAG access is needed on the
current board host because the USB device is owned by root.

`export_cfg_completion.tcl` copies a saved session to a new evidence directory
and exports CSV/VCD for all three analyzers. It does not arm acquisition or issue
host accesses. An empty definition STP is not a saved capture.
The negative test against the definition STP was rejected by Quartus with
"Instance, signal set, or trigger does not exist", including when all three
names were explicit. Actual board sessions have now exported CSV/VCD successfully;
early-trigger and timeout exports do not establish a matched completion.

`review_cfg_completion_csv.py` requires exact scalar tap columns and an explicitly
specified native sample-axis column. It rejects missing/duplicate columns and
unsupported encodings, preserving X/Z/unknown values as unknown. Validate and
adapt against actual exported CSV before interpreting grouped vectors.

To establish a transaction, match requester ID, tag, function/address and
completion status using vendor-confirmed header ordering. Determine the last
observed valid/accepted stage; distinguish FIFO blocking, arbitration waiting
and exhausted completion credit. HIP valid without ready is not acceptance;
HIP acceptance is not proof the host received a packet. Host timeout by itself
does not prove the device initiated DPC.
