# CapCXL internal configuration completion trace

New repair status (2026-09-18 UTC): bounded PF1 read/write servicing and removed
CEU/SAT routing are fixed in source; three assertion-enabled RTL simulations
pass, and project regression has 82 cases: 81 passed and one skipped. All four RX
segments have independent collectors (six collectors total). The new image
was temporarily loaded after approval; synthesis and all 9448 input connections pass, as do full
fitting, multicorner reported timing, unconstrained-path checks and actual
six-collector clock enumeration. SOF/RBF generation passes with zero errors
and warnings; the new RBF is `images/ia780i_type3_cfgtrace_resetcopy_20260918.rbf`.
The single approved configuration write still caused Completion Timeout/DPC.
A successful f00 read also failed to trigger RX probes: coverage is unvalidated.
See `docs/REAL_COMPLETION_CAPTURE_20260918.md` for the latest board result and
`docs/REPAIR_RESULTS_20260918.md`. The results below refer to the prior image.

The diagnostic image passed synthesis, fitting, multicorner STA and acquisition
clock checks, and was temporarily streamed onto the board. Configuration-write
completion is NOT yet demonstrated. See `docs/BOARD_RESULTS.md` for current results.

Remote checkout: `giga:/root/CapCXL-type3-mem-push`, branch `type3-mem`.
New isolated project: `ia780i_type3_cfgtrace_bbrev1`.

Implemented:

- Passive PF0/PF1 AVMM write/accept/stall/payload/reset-history monitors.
- Native-clock inventory of internal RX/decode/register/completion/queue/FIFO/
  credit/HIP-boundary stages and a cross-trigger capture definition.
- Simultaneous three-instance capture, saved-data export, exact scalar CSV
  review, and fail-closed build checks including actual depth and width.
- Verilator behavioral test PASS and 31 Python unit tests PASS.
- Correct SignalTap node metadata and basic trigger configuration verified by
  a real Quartus 25.1 minimal counter synthesis (4096 samples, eight data bits).
- Unused alias preservation fixed and verified in the minimal synthesis;
  native logical clock aliases verified against the previous fitted design.
- Exact per-input connection report checks, including clocks/cross-triggers.
- Board JTAG cable/device discovery verified after the temporary stream load.

Unresolved:

- Earlier ignored-instance builds are rejected. Correcting
  `unified_setup_data_view`/`data_view` metadata removed the default 128x1
  fallback in the minimal test.
- The initial full basic build completed synthesis but left three clocks and
  1024 detail bits (plus their trigger bit) unconnected. It is rejected. A
  corrected build uses verified logical clock aliases and kept detail buses.
- Corrected full analysis/elaboration and synthesis passed. Exact connection
  tables account for all 4624 requested inputs with zero missing inputs.
- Two completed fitter/STA attempts are rejected, not board-qualified:
  `logs/qualified-connected/` lost vendor library bindings and HIP constraints;
  `logs/library-preserved/` restored those constraints but exposed a kept-clock
  LUT and unexcepted asynchronous reset-release pins. See
  `docs/BUILD_QUALIFICATION.md` for measured slacks and fixes.
- The native-clock rebuild removes the clock `keep` attribute and adds only
  the new detail monitors' asynchronous POR-clear exceptions. Full synthesis
  again connects all 4624 inputs. Fitter/STA and native acquisition-clock checks
  passed; minimum HIP setup slack is 0.001 ns.
- Runtime event expressions were missing even though presentation attributes
  displayed the intended conditions. The repair now makes RX wait until timeout
  in an idle negative control. A matched write-to-completion capture is pending.
- The image was temporarily streamed; no reboot, flash or priority change.

Read `docs/CONFIG_WRITE_COMPLETION_TRACE.md` for the complete proposed path,
ABI, reproduction steps, safety gates and interpretation limitations.
The `logs` directory contains actual build and test receipts; the inventory is
a netlist observation-point list, not a measured packet trace.

Read-only board preflight: `logs/board-preflight-PC0Kkc/`, IA-780I serial
`9100125`, BMC `1.3.1-6`, current `<stream image>`. The saved flash table still
lists `ia780i_type3_mem_bbrev1.rbf` at priority 0. No loading or flash mutation
was performed by this preflight.
