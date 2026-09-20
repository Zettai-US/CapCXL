# HIP-to-SIP digest boundary investigation

## Status

Standard configuration writes with host ECRC generation enabled are **not
repaired**. This work adds a read-only inventory of the fitted receive path;
it does not change RTL, program the FPGA, issue configuration accesses, or
disable host protection. No reboot, flash operation, or BAR assignment occurred.

The preceding board evidence is in
[the v11 capture report](CONFIG_WRITE_PREDICATE_CAPTURE_20260920.md). A TD=1
read produced a matching successful CplD. The TD=1 one-DWORD Command write
asserted both receive-length and data-phase errors at SOP/EOP, followed by
`pp_qc_hdr[135]`, with no matched completion in the aligned capture window.
This is not proof of the digest's presence or absence on the physical link.

## Parameter and source audit

- The active v11 QSF uses the generated `intel_rtile_cxl_top_1150` SIP sources
  and a diagnostic `intel_rtile_cxl_ast_2331` wrapper. The installed Quartus
  25.1 generator is IP 1.16.0; inspecting its defaults does not change the
  previously generated sources used by v11.
- The active generated `rtile_cxl_ip.v` explicitly sets its CXL functional
  mode to `full_tlp_bypass`. The installed CXL generator likewise selects
  `Full TLP Bypass` in `add_Qhip_instance`.
- PCIe `core16_virtual_ecrc_strip_user_hwtcl` and the CXL function-mode
  parameters are in separate generator namespaces. No supported CXL
  digest-forwarding/stripping control was found in the examined CXL Tcl
  parameter files. A PCIe strip attribute alone does not establish the
  active CXL receive contract.
- The reference-package user guide/release notes do not document that
  contract. The EHP unpack, internal RX adapters, and GTI source files
  inspected are protected IP. No decryption or protected-equation extraction
  was attempted.
- The earlier actual-device IP 1.16 board test also failed the guarded
  Command write with ECRC enabled. See the IP 1.16 section of
  [the ECRC report](CONFIG_WRITE_ECRC_20260919.md). A version upgrade alone
  must not be described as a fix.

## New fitted connectivity evidence

`tools/inventory_cfg_digest_boundary.tcl` runs against the existing v11 fit.
It records physical register names, RTL aliases, clocks, and immediate
registered fanins of the four native RX segments' `empty`, `eop`, `dvalid`,
and `hvalid`. Physical copies are retained; unresolved fanins are recorded
rather than silently accepted. Existing output is never overwritten.

The RX0 `empty[2:0]` fanins include 43 distinct physical registers, all on
`rtile_cxl_ip.coreclkout_hip` with a reported 2.222 ns period. They include:

- `o_rx_st_eop_DWposition` at the pre-unpack boundary;
- `u_rnr_cxl_ehp_unpack_wrapper|dw_pos_r`;
- `u_rnr_cxl_ehp_unpack_data_segment_mux|p_dw_pos`;
- upstream AIB-to-EHP end-position registers and segment-valid controls.

This locates the next observation boundary before Avalon segment `empty`
generation. It does **not** prove which DWORD represents a digest or that
the observed packet had a valid ECRC on the wire. Register connectivity
does not reveal the protected combinational transformation.

The inventory contains 28,442 physical EHP register entries, including TX
and retimed copies, not 28,442 independent receive signals. Of the nominal
1024-bit `o_rx_st_data` bus, 1023 distinct bit aliases have fitted register
entries; bit 96 has none. Its value is unknown from this inventory and must
not be filled with zero in a reconstructed packet. Any new acquisition must
resolve that bit through a supported connection or carry an unknown mask.

## Verification and retained evidence

The final query completed on giga at 2026-09-20 07:08:14 with Quartus exit 0,
zero errors and 126 warnings. This was a timing-netlist query, not a new
timing-signoff run. It selected 58 native RX physical seed entries, producing
944 resolved register-fanin rows and seven unresolved `.comb` entries.
Those seven entries remain explicit limitations, not qualified capture taps.

The remote `test_*cfg*.py` suite ran 134 tests: 133 passed, one skipped,
zero failures. The three new inventory tests cover physical-copy preservation,
each mandatory RX0 seed being absent, and evidence-overwrite rejection. These
are mocked tool-API tests, separate from the successful real Quartus query.
The local macOS Tcl is older than 8.6 and skips this harness; the remote tests
ran with the supported Tcl version.

Raw files remain under `/root/CapCXL-type3-mem-push/logs/` on giga:

- `digest_boundary_v11_20260920b.registers.tsv`
- `digest_boundary_v11_20260920b.edges.tsv`
- `digest_boundary_v11_20260920b.log`
- `digest_boundary_v11_20260920b.complete`
- `digest_boundary_tools_tests_20260920b.log`
- `digest_boundary_v11_20260920b.sha256`, covering the above outputs and tools.

Reproduce without touching hardware, using a fresh output prefix:

```sh
cd /root/CapCXL-type3-mem-push
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  /opt/altera_pro/25.1/quartus/bin/quartus_sta \
  -t tools/inventory_cfg_digest_boundary.tcl \
  ia780i_predicate_cfg_v11 ia780i_predicate_cfg_v11_bbrev1 \
  logs/digest_boundary_NEW
```

## Next acquisition and functional acceptance

An upstream acquisition must retain the full pre-unpack data with a known-bit
mask, validity, both SOP/EOP indications, SOP/EOP positions, DWORD positions,
and corresponding post-unpack RX segments. It must correlate the actual
request header/tag through both boundaries and the TX completion. Shared
clock names alone do not prove trigger alignment or correct tap connections.

Before a functional adapter or IP replacement is justified, obtain the
supported CXL contract or a vendor-supported reproducer answering:

1. Does TD=1 deliver a digest DWORD at the AIB/EHP and Avalon/SIP boundaries?
2. Which block checks/discards it, and what per-packet status is retained?
3. Do EOP/DWORD-position/empty count the digest or payload only?
4. What must the SIP length checker accept for a legal one-DWORD CfgWr0?
5. What rejects a missing, bad, or extra digest without generating success?

Keep host ECRC generation/checking, AER and DPC enabled. Do not clear TD,
append a fabricated digest, mask malformed detection, force BARs, or generate
a synthetic completion. Rebuilding the unchanged design cannot settle these
questions.

## Public-document scope

The vendor's
[CPL Always Grant erratum](https://docs.altera.com/r/docs/683584/current/agilex-7-f-series-and-i-series-known-issue-list/cpl-always-grant-parameter-in-pci-express-r-tile-avalon-streaming-ip?contentId=M5T1GrVuoLrgnoEuofjLhQ)
describes completion-credit behavior for configuration completions generated
by the PCIe Hard IP. It does not explain away the measured SIP receive
length/data-phase rejection, and is not used here as a proposed fix.

No confidential vendor manuals or protected vendor source are included in
this change.
