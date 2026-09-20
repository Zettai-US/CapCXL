# ECRC-on configuration write: receive-path follow-up

## Acceptance and safety

A repaired standard configuration write requires a real matching SC Cpl and
healthy immediate/delayed host status with Root ECRC generation still enabled.
Restoring link accessibility, a passing build, or a finite capture without TX is
not that result. No firmware flash, boot-priority update, host reboot, manually
assigned BAR, or DPC/AER/ECRC disable is part of this work.

Initial live root tuple: ID abcd16c3, ECRC 000001e0, DPC control 003a,
DPC status 1f00, link 3105. The endpoint has no bound driver. These checks are
read-only. Previous board evidence is in CONFIG_WRITE_ECRC_20260919.md.

## New connectivity evidence

Read-only TimeQuest queries against the actual v8 fitted database identify:

- pdecode1/p_status0 uses the internal gtihq1 header queues and gticpctl1 controls.
- p_TLP_flop_malformed has paths from queue header bit 135 and the separate HIP
  error-reporting path. A sticky Malformed bit alone cannot distinguish them.
- HIP_malformed_q has a path from error_intf_arbiter_inst/err_info[0], while
  HIP_ecrcerr_q has a path from err_info[13]. These are connectivity observations,
  not an exhaustive Boolean equation or a captured error classification.

Evidence: logs/cfg_error_path_v8_20260919.{log,registers.tsv,edges.tsv}.
The command completed with no errors and 126 inherited timing/SDC warnings.
The source-level query was subsequently wrapped in a procedure to protect its
arguments from vendor SDC scripts; a mocked test covers argument preservation,
unknown clocks, missing seeds, empty edge queries, and overwrite rejection.

## Diagnostic design

The receive v10 profile retains all four native RX collectors and both full TX
snapshots. TX still triggers on the exact RX0 request. It replaces the former
parser-only additions with these registered boundaries:

| Collector | Added observation | Clock domain |
| --- | --- | --- |
| cfg_path_4 | RX FIFO stage-0 header/data, valid/SOP/EOP/empty | HIP |
| cfg_path_0 | CMB RX header/data, byte validity, SOP/EOP plus config decode | CAM |
| cfg_path_1 | Queue headers, prefetch/unload, error header/info plus config decode | CAM |

The two CAM collectors trigger on any CMB RX SOP. Their packet must be identified
from the raw captured header before associating it with the selected native
request. The CAM and HIP clocks do not share a sample-index time axis.

The generated instance widths are 1283, 1244, 1852, 1852, 920, 464, 496, 464,
and 1110 bits for collectors 0 through 8. No collector exceeds 2048 bits.
The original 1056 parser-only taps are not added to this profile.

Vendor vector coverage is explicit:

- Queue headers: bits 0..127 and 134..194 observed; 128..133 are NOT zero-filled.
- Error header: original bit positions 32..159 observed; lower 32 bits unsampled.
- Error info: only bits 0, 1, 8 and 13 observed; no full-vector claim.

The new decoder returns value, known-mask, and sampled-mask. Queue prefetch and
the following two samples are retained without claiming undocumented queue
validity or automatically treating vendor headers as PCIe packets.

Files: tools/extend_cfg_receive_stp.py, tools/decode_cfg_receive.py,
tools/inventory_cfg_error_path.tcl. The post-fit clock gate now inventories the
whole CXL configuration scope once, checking every physical copy of added taps.
It does not synchronize data by relabeling a clock or introducing a false path.

## Build and board results

Project ia780i_receive_cfg_v10 / revision ia780i_receive_cfg_v10_bbrev1.
Build evidence: logs/receive_cfg_v10_fit_20260919/.
Synthesis completed at 2026-09-20 01:57:22 UTC in 20m54s, with zero errors.
The exact-input gate passed for all nine collectors. Fitting and subsequent
timing, physical-clock, and board qualification are still pending.
No functional configuration-write RTL repair has been established yet.

Software regression: 201 tests, no failures, one skip (legacy fitted receipt
not available to the runtime-topology fixture). Hardware qualification
still requires exact input connectivity, multicorner timing, new-fit tap clocks,
source hashes, DRC review, temporary stream, and positive/negative board controls.

The single-write host guard now requires Root AER ECRC generation and checking
capability/enables before preparation, before writing, and at both post-write
health checks. An unreadable or disabled ECRC register fails closed. The script
does not enable/disable ECRC itself. Raw before/after archives now include
118.L. Mocked tests cover disabled/unreadable status, changes after preparation,
and changes after the single write; no real hardware writes were used for these
tests. Deployed host script SHA-256:
7574b9e4ab972d801750f1b4b62c830f265041b39e142b02727b03b782fff970.

The new masked-vector decoder was also checked against the previous real v8 ID
read capture: one CAM read decode, tag 0x3c, requester 0x0000, all ten tag bits
and all sixteen requester bits known. This is a decoder positive control, not
a claim that the new receive-path hardware has been sampled.
