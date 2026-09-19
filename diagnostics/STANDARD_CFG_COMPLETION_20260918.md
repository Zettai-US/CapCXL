# Standard configuration-write completion investigation

## Result

The standard configuration-write path is **not yet repaired**. A prior
single BAR2 no-op write reproduced root-port Completion Timeout and DPC.
The subsequent bounded recovery restored a clean Gen5 x16 link. This scope
does not assign a BAR address, enable memory decode, synthesize a successful
completion, suppress DPC, reboot the host, or change persistent flash.

Current remote checkout: `giga:/root/CapCXL-type3-mem-push`, branch `type3-mem`.
Endpoint: `0003:01:00.0`; root port: `0003:00:00.0` on lanxin2.

## Ownership and instrumentation

The standard configuration responder belongs to the imported Intel Type-3
SIP, under `cxl_memexp_sip_inst|cxl_io_cfg_inst`. The application CAFU router
and optional scratch terminator are not substitutes for that responder.
Its implementation files are encrypted vendor RTL; this investigation does
not alter the protected implementation or infer protocol encodings from
register names.

The new isolated `ia780i_internal_cfg_bbrev1` diagnostic captures:

| Collector | Native candidate period | Data bits | Trigger |
|---|---:|---:|---|
| cfg_path_0 | 6.666 ns | 539 | Internal read decode stage 1 |
| cfg_path_1 | 2.222 ns | 11 | TX header-valid segment 0 |
| cfg_path_2 | 2.222 ns | 11 | TX header-valid segment 2 |
| cfg_path_3 | 8.0 ns | 1110 | Previously qualified external PF0 read offer |

All collectors have depth 4096. Configuration-write decode is captured as
data, not an armed write trigger. TX control bits do not identify a completion
type, requester ID, tag, status, or host receipt. Independent clock domains
are not a synchronized latency axis. A successful read is a positive control
only for the stages demonstrably traversed by that read.

The licensed timing-netlist inventory preserves generation-array indices
and records register clocks plus connectivity evidence. Its original
`get_fanouts -synch` query stopped at asynchronous register-to-Q model edges;
an empty result from that query was not a disconnected hardware path.
Unfiltered fanout traversal resolves downstream dependencies, but cannot
establish the order or occurrence of an actual transaction.

## Qualification evidence

- Synthesis passed. The synthesis gate reports `usable_synthesis=true`.
- Connection review passed for all four collectors: 541, 13, 13 and 1112
  inputs respectively, including each collector's clock and trigger.
- The pre-fit acquisition-clock query failed on `cfg_path_0`'s
  `trigger_out_ff`. This was not waived or artificially constrained. The final
  post-fit query passes for every queried acquisition register; the pre-fit
  failure is not reproduced in the physical netlist.
- Fitter passed with zero errors and 440 warnings (27 minutes 28 seconds).
  Multicorner reported-slack review passes all 691 records, with minimum
  reported slack 0.000 ns and no missing native-clock checks.
- Post-fit native acquisition-register counts are 2872, 229, 229 and 5725;
  each collector also has 29 JTAG-clock registers. All six reported
  unconstrained-path properties have zero current and previous values.
- Recorded pre-fit source hashes match after fitting. This receipt covers
  the listed project, topology, application sources and constraint file,
  not an exhaustive hash of every imported vendor dependency.
- Ignored assignments are identical to the previous read diagnostic: 3734
  entries, zero additions or removals. This is not a clean signoff result.
- Design Assistant signoff reports 19/85 failed rules (previous diagnostic:
  20/85). CDC-50012 violations change from 579 to 667, and CDC-50004 from 6 to
  7. The latter's current rows cover BAR-valid CAM-to-HIP crossings controlled
  by replicated warm-reset signals. Physical replication names differ across
  builds, so row-set changes are not proof of new functional CDCs or the cause
  of the observed timeout. These high-severity crossings remain unqualified.
- No assembly, temporary loading, or hardware capture was performed for this
  new diagnostic. Timing and acquisition-clock gates passing do not waive
  outstanding CDC review or establish a functioning configuration response.
- Remote software regression: 115 tests ran, 114 passed and 1 skipped. The partial local
  mirror cannot run the entire suite because several unrelated RTL/QSF test
  inputs are absent; its six generator tests and Tcl inventory tests pass.
- Read-only root-port check returned AER `104/110/130=0`, DPC control `003a`,
  DPC status `1f00`, and link status `3105`. No endpoint write was repeated.

Evidence files are in `logs/internal_cfg_*_20260918.*`, with the topology
and provenance manifest in `diagnostics/internal_cfg_v2.manifest.json`.

## Independent IP regeneration candidate

The active 1.15.0 IP metadata targets `AGIB027R29A1E1VB`, while the board
project targets `AGIB023R18A1E2VR0`. That difference is verified but is **not
an established cause** of the timeout. The active imported noipmeta QIP and
original vendor tree remain unchanged.

An isolated copy was upgraded and regenerated by the licensed Quartus 25.1
generator, with the actual board part explicitly selected. Generation
completed for IP 1.16.0 (682 files, 10 modules). Its QIP records speed grade 2
and base device FM7. This candidate has not been integrated, synthesized,
timing-qualified, or loaded. Generator warnings are preserved in
`diagnostics/internal_cfg_ip_regen_20260918/upgrade.log` and `synthesis.log`.
Module-parameter comparison found seven differences: base device, device part,
speed grade, die types/revisions, high-speed-tile metadata, and the newly added
`CXL2P0_COMPLIANCE=true` parameter. The original has 77 module parameters and
the regenerated candidate has 78. Thus this is not a part-only comparison;
the new compliance parameter must be considered during candidate integration.

## Required Repair Acceptance

1. Qualify the actual standard request and response capture points with
   known-successful configuration reads, without requiring unrelated routes
   to toggle.
2. Instrument the configuration-write offer/acceptance, destination register
   update, completion construction, TX acceptance and decoded completion
   identity. Correlate the request and response by the real transaction tag.
3. Repair only the proven failing boundary. A successful status without the
   specified register update is a failure, not a workaround.
4. Verify a bounded standard configuration write and readback with clean root
   AER/DPC. Do not repeat the per-boot known-failing BAR probe just to generate
   more timeouts.
5. Verify standard BAR sizing/restoration, then let normal Linux enumeration
   assign resources. An arbitrary physical address or bridge window is not
   an endpoint BAR mapping.
6. Only after normal assignment and decode activation, validate the isolated
   scratch ABI, byte enables, write/readback and posted-write drain. Report
   guarded CPU MMIO throughput separately from DMA or PCIe peak bandwidth.
