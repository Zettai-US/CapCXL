# Configuration-completion diagnostic build qualification

Status: native-clock diagnostic image passed the separate qualification gates
and was temporarily streamed onto the board. No matched configuration-write
completion has been demonstrated. See BOARD_RESULTS.md for runtime results.

## Rejected attempt: flattened IP library bindings

Evidence: `logs/qualified-connected/`.

Full synthesis connected 4624/4624 requested inputs. Fitter completed with zero
errors. Multicorner STA nevertheless reported SBR setup -1.106 ns, recovery
-1.781 ns, eight invalid-clock constraint records and missing HIP clock checks.
The acquisition-clock inventory independently rejected an unclocked HIP
acquisition-core register.

The project generator removed all SYSTEMVERILOG_FILE assignments and re-added
their paths without original library/entity metadata, including QIP-expanded
vendor sources. Vendor SDC_ENTITY_FILE bindings no longer matched. The generator
now uses Quartus's documented `set_global_assignment -remove` on only the
original board-top file, preserving QIP metadata and all other assignments.

## Rejected attempt: kept clock alias and reset exceptions

Evidence: `logs/library-preserved/`.

Full synthesis again connected 4624/4624 inputs. Fitter and multicorner STA
finished, with all required native clock checks present and no invalid-clock
records. However, HIP setup was -1.241 ns (TNS -1207.327 ns), and SBR removal
was -4.332 ns (TNS -17.293 ns).

The worst HIP path launched at mc_top's cxlmem_ready_delay1_ipclk and ended at
a BBS request FIFO RAM. Data delay was 1.148 ns but clock skew was -2.293 ns.
The fitted clock arrival path explicitly included ip2hdm_clk as a combinational
cell at MLABCELL_X125_Y167_N21. The diagnostic top's `keep` attribute had created
a clock buffer not shared by the vendor's other HIP-clocked logic. That
attribute is removed. The separate detail data buses still retain their `keep`
attributes; otherwise-unused monitored data must remain observable.

The worst SBR removal path ran from trace_por_count[7] to
u_cfg_detail_pf1|reset_release[1]. These are explicit two-flop asynchronous
assertion/synchronous release chains. The existing trace SDC covered the older
u_cfg_trace_pf* instances but not the new u_cfg_detail_pf* instances. A separate
diagnostic-only SDC now excepts POR-source-to-clear-pin paths for exactly two
reset-release flops per PF. Flop-to-flop release and all CXL data paths stay
timed. Matching zero or a different number of pins fails the build.

## Current native-clock rebuild

Remote evidence directory:
`giga:/root/CapCXL-type3-mem-push/logs/cfg_completion_qualified_native_clock_20260918`.

Full synthesis passed with all 4624 inputs connected. Fitter and multicorner STA
passed: 691 summary records, no negative slack/TNS or invalid clocks; HIP setup
minimum 0.001 ns, hold minimum 0.000 ns. Required setup/hold/recovery/removal checks
exist for all three native clocks. All unconstrained-summary categories are zero.
Acquisition-core register clock membership was checked separately: HIP 6409,
CAM 9059, SBR 8149 native-clock registers, plus 29 JTAG configuration registers
per instance. Assembly and SOF-to-RBF conversion passed.

The reported-slack gate checks every summary slack, invalid-clock entries and
setup/hold/recovery/removal presence for all three native clocks. It does not
waive unconstrained paths, validate CDC semantics, or replace fitted acquisition
clock verification. Board loading remains gated on those separate reviews.

No host reboot, FPGA programming, flash write, default-image change, DPC disable,
timeout relaxation or PCIe rescan was performed for these rejected builds.
