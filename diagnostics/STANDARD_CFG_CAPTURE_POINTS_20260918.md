# Standard configuration capture-point audit

## Result

The current fitted capture topology has not passed a hardware positive control
for the standard PCIe configuration route. Static auditing identifies concrete
coverage gaps, but does not locate the missing request-matched completion.
Do not interpret the earlier four RX timeouts as proof that the device never
received the configuration request.

This audit uses the existing fitted database on
`giga:/root/CapCXL-type3-mem-push`, revision
`ia780i_type3_cfgtrace_bbrev1`. No FPGA rebuild, load, configuration write,
recovery, rescan, reboot, flash operation, or containment-policy change was
performed during this audit.

## Fitted Coverage

| Scope | Physical registers | Distinct RTL aliases | Existing named data aliases | Trigger aliases |
|---|---:|---:|---:|---:|
| R-Tile `p0_csb2wire_inst` | 2039 | 1916 | 0 | 0 |
| `csb2wire_cdc_bridge_inst` | 2429 | 1975 | 98 | 0 |
| Application `csb2wire_adapter_inst` | 247 | 217 | 0 | 0 |

These counts measure names and fitted existence, not dynamic transaction
coverage. Physical duplicates are retained in the raw inventory. No
`p1_csb2wire_inst` register matched the query; this does not prove that a
second physical route is absent.

The R-Tile CSB scope has 1658 registers in the 4.000 ns
`pld_clkout_slow` domain and 381 in the 2.222 ns `coreclkout_hip` domain.
The CDC bridge spans 4.000 ns, 6.666 ns CAM and 8.000 ns SBR domains.
Every queried register in these scopes has one clock with one clock target.
Independent domains must not be treated as a synchronized completion-latency
measurement.

The old inventory selected registers under application `cxl_io_cfg_inst`,
`u_cfg_detail` and `u_cfg_trace_pf`, excluding the R-Tile `p0_csb2wire_inst`
hierarchy. Its selected stages also omit many CSB-specific nodes within the
application hierarchy.

## Trigger Defect

PF0 detail bits 484, 485 and 486 are respectively read offer, read acceptance
and read response in the local source. They are fitted data inputs but not
trigger inputs. Only bit 482, write offer, is a physical SBR trigger input.
Runtime trigger edits cannot turn these data-only inputs into trigger inputs.
CAM also uses write decode. Thus the existing SBR/CAM topology cannot provide
a read-triggered positive control without reinstrumentation.

The previously successful host `f00.L` read did not trigger the four application
RX collectors. That remains a coverage failure, not a captured CplD and not
proof of read/write path equivalence.

## Actual Connectivity Findings

The synchronous fanin export from the fitted database establishes:

- `avmm_inst|int_mmio_writedone` depends on `pld_mmioresp_bus_r[9]` and
  response synchronization registers.
- `avmm_inst|int_mmio_readdatavalid` depends on `pld_mmioresp_bus_r[8]`
  and response synchronization registers.
- `cii_inst|cii_req_int` depends on `ciireq_trgt_inst|msg_valid`;
  `ciicpl_mstr_valid` depends on the request and `ciicpl_mstr_inst|msg_take`.
- CSB/CII `msg_take` depends on message ready/EOM, arbitration selection and
  asynchronous egress queue state. It is an internal handshake candidate,
  not independently proven PCIe wire completion.
- `user_avmm_adapter_inst|write_reg` has fanins from
  `avmm_interconnect_inst|hip_recfg_slave` and
  `rtile_error_mask_dataflip_hip_reconfig_intf|local_write_state`.
  It must not be labeled a standard host configuration-write offer based
  only on its name.

The initial scalar-handle synchronous fanout queries returned no endpoints.
These empty queries are not proof of disconnection. A named-node cross-check
failed before Tcl execution due to Quartus client-identification startup
assertion (`DDM_T::verify_token`). Full downstream continuity remains open.
The completed inventory and initial fanin audit each exited successfully with
zero errors and 126 vendor/SDC warnings; those warnings are not a new timing
qualification receipt.

Vendor CSB/CII/configuration adapter sources checked during this audit are
encrypted. Naming and combinational dependencies do not establish internal
message encodings, tag layout, or configuration address selection.

## Positive-Control Gate And Loss Localization

Before reproducing the failing write, a new diagnostic image needs:

1. A native SBR read-offer collector (detail 484 as a physical basic trigger),
   retaining read acceptance, response, address, byte enables and data.
2. Native 4 ns CSB/CII request collectors, independently triggered on
   `cii_req_int` and `pld_avmm_req_valid`, retaining their respective message
   payload/tag candidates and native response/queue handshakes.
3. Native CSB ingress/egress state in the 2.222 ns domain, retaining actual
   transaction qualifiers and payload. Its relationship to the host TLP tag
   must be validated, not inferred from the internal `mmio_tag` name.
4. Exact synthesis input connectivity, fitter/timing and unconstrained-path
   checks before temporary loading. Preserve the currently qualified image.

Then arm all collectors and verify live PRE/zero-trigger receipts. Capture one
known-successful read while comparing host return with observed address and
native response events. A successful extension read alone does not validate
the standard AER write path; offset-to-route mapping is a separate gate.

After those gates, a newly authorized single failing write can separate:
request not dispatched; request dispatched without register response; response
generated without CSB acceptance; accepted response not returned to HIP; or
HIP acceptance without host receipt. The last distinction may require an
external PCIe analyzer or an independently documented hard-IP boundary probe.

Do not reissue the previously failing `104.L=0` merely to test incomplete taps.
Do not increase timeout, disable DPC/AER, or decode cached invalid headers as
packets.

## Host Check And Evidence

Live read-only root checks returned:
`104.L=0`, `110.L=0`, `130.L=0`, `276.W=003a`, `278.W=1f00`,
`82.W=3105`. Endpoint ID remains `8086:0ddb`, with no driver symlink.
Boot ID remains `40bc0d8d-8dca-4027-93c6-90bfb2d72fdb`.

Evidence in `logs/`:

- `standard_cfg_postfit_20260918.tsv` and `.log`: full broad fitted inventory.
- `standard_cfg_coverage_20260918.json`: structured topology overlap and
  explicit unproven transaction/wire-completion flags.
- `standard_cfg_edges_20260918.tsv` and `.log`: completed synchronous fanin
  audit, including the original empty fanout results.
- `standard_cfg_edges_named_20260918.log`: failed startup cross-check.

Regression checks passed for vendor-SDC scope mutation, candidate deduplication,
physical suffix provenance, missing-clock handling and preserving the
distinction between named inputs and a captured transaction.
