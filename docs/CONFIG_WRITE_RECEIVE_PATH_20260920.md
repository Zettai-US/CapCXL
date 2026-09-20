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
The exact-input gate passed for all nine collectors. Fitting completed and the
multicorner reported-slack gate passed for 691 records (minimum 0.000 ns).
The native-clock/unconstrained gate passed, all 1852 TX observer bits were
physically present, and all 1777 new receive aliases and their physical copies
matched the required acquisition clocks. Both pre/post-assembly source hash
checks passed.
No functional configuration-write RTL repair has been established yet.

Software regression: 201 tests, no failures, one skip (legacy fitted receipt
not available to the runtime-topology fixture). Hardware qualification
is separate from the software tests. The completed hardware controls are below.

DRC is NOT clean: 19 rule classes still report violations, including inherited
high-severity CDC/reset/SDC classes. No new ignored assignments or waivers were
added. Compared with v8, CDC-50007 decreased 36 to 34; normalized row comparison
found no additions. The two removed rows were trace recorder metadata paths.
LNT-30010 increased 17 to 18 and TMC-20602 increased 76 to 77. Detailed evidence
is drc-review.json and drc-receive-delta.json. This was a temporary diagnostic
load, not a production CDC/signoff claim.

Image SHA-256:

- SOF: b10ff31eb5e5efe8c9dc60b55f4bec93444c52d8004dddcff15f3c2f81595659
- RBF: 6a867487f0c8b74c62616a972d8a8250cc70a3ded0370390751c4adeaff3e4a0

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

## Actual v10 board controls

The v10 RBF was hash-verified locally and in shu2 container 9299d78187a6, then
loaded with USB stream only. No flash, priority, host reboot or protection-control
change occurred. Scoped recovery at 02:44:03 UTC restored ID 0ddb8086,
DPC 1f00, link 3105. Each capture waited for nine actual PRE states before the
selected host transaction. Four unused collectors timed out in each acquisition;
the tool correctly exited 3 and retained all CSV/VCD exports. Transaction claims
below use the triggered collectors, not timeout windows.

### Read positive control, 02:45:07 UTC

Host ID read returned 0ddb8086 with immediate/delayed healthy guards.

- Native RX0: 0400800100003c0f0100000000000000, TD=1, tag=0x3c,
  requester=0, HIP cycle 37165795390.
- HIP FIFO: same header at cycle 37165795397, seven HIP cycles later.
- CAM FIFO at sample 2049: 00000000000000010f3c000001800004.
  Reversing the 16 bytes matches the native header exactly.
- Queue0 prefetch at sample 2052; current header appears at 2053, not at the
  prefetch assertion itself. Read decode at 2056 has tag 0x3c/requester 0.
- TX SC CplD: 4a0000010000000400003c0000000000, ID payload 0ddb8086,
  ready/SOP/EOP/dvalid all 1, cycle 37165795589: 199 HIP cycles after RX.

### Command write failure, 02:50:37 UTC

Only the attested original value 04.W=0000 was written. It still failed.

- Native RX0: 44008001000096030100000400000000, TD=1, tag=0x96,
  requester=0, HIP cycle 185888619073. One zero data beat.
- HIP FIFO: identical header, hvalid/dvalid/SOP/EOP=1, empty=7, all 256 data bits
  known zero, cycle 185888619080 (seven cycles after native RX).
- CAM FIFO at sample 2049: 00000000040000010396000001800044,
  the exact byte-reversed native header; raw data_dw_valid=0x0001, EOP=1,
  all 512 data bits known zero. This is an internal observation, not wire proof
  that the requester omitted or corrupted an ECRC digest.
- Queue1 prefetch at 2052. At 2053 the queue's lower 128 bits match the CAM
  header and observed bit 135 changes 0 to 1. UNLOAD1 is 1 at 2054.
- At 2055, p_TLP_flop_malformed pulses high and block_p_controls_q becomes 1;
  the latter remains high through the captured window. No p_slcfgwr1 assertion
  occurs. Neither err_valid nor HIP/local-HIP malformed/ECRC flags asserts in
  the same triggered CAM window.
- Both aligned full-TX collectors have zero active headers. This is absence
  within the recorded windows, not proof that no later packet could occur.
- Root AER uncorrectable status changes 0 to 00004000 (completion timeout),
  DPC 1f00 to 1f09, link 3105 to 1015. AERCap 118.L changes 000001e0 to
  000001ee: only its first-error-pointer bits change; the ECRC capability and
  generation/checking enables remain set. No endpoint read followed containment.

These observations locate the failure before configuration-write decode, with
an internal malformed indication and blocked processing controls. They do not
establish whether the initiating defect is a length/digest contract mismatch,
invalid wire TLP, or another receive-preprocessor check.

Post-fit connectivity further traces the observed queue bit through the v10
rxhdr RAM outputs to gti1/pp_qc_hdr[135]. Its fan-in includes CMB header,
data_dw_valid, EOP and tlp_length_cnt_q, among other inputs. This is connectivity,
not a recovered Boolean predicate. The protected vendor implementation and
actual CXL digest-delivery contract still need clarification before a correct
FPGA functional repair can be claimed. Evidence queries c/d/e are retained;
the first attempt lacked the license environment and the second missed an
escaped bus-index pattern. Neither failed query was treated as disconnection.

### Restoration and next repair boundary

The original CEU RBF (SHA-256
7cfc1163132237f8b0254d2628ae07d3acdc6d8a818a6202b9647997cb2b2758)
was restored using stream. Scoped recovery at 02:59:19 UTC, evidence directory
/tmp/ia780-dpc-reinit.C63niR on lanxin2, restored ID 0ddb8086/DPC 1f00/link 3105.
This restored accessibility, NOT successful standard configuration writes.

The next repair must establish the receive preprocessor's expected length and
TD/digest semantics at pp_qc_hdr[135], ideally with a vendor-supported simulation
or corrected IP. Any FPGA-side adapter must validate the delivered digest before
changing its representation and preserve invalid-packet rejection, parity,
segmentation and backpressure. Blind TD clearing, fake success completions,
manual BAR assignment, and disabling host ECRC/DPC remain excluded.

## Evidence inventory

Raw archives are preserved locally under /private/tmp and on giga under
logs/receive_cfg_v10_fit_20260919/:

| Archive | SHA-256 |
| --- | --- |
| capcxl-v10-native-20260920.tar.gz | 7bb622aebdc8abf0928aadb968d00bdea98d71333b370c8cde8609df9c1777ba |
| capcxl-write-probe.PuJoSx.tar.gz | 6dc9250eb7c7b9ef2ea1dda45a6c624a5eefd2c2887bf3b91153a6d5d6c56580 |
| capcxl-read-control.KKeJ9c.tar.gz | dbfd49702319d10ca95ff28ca6cbea9115d438a750ede66f816d850af835ee1a |

Decoded v10-*.json records preserve masks, native correlation, and all observed
queue-control transitions. Host write root-before/after register order is:
104.L, 110.L, 118.L, 130.L, 276.W, 278.W, 27c.L, 82.W.

## Vendor-document cross-check

Altera's [R-Tile malformed/ECRC erratum](https://docs.altera.com/r/docs/683584/current/agilex-7-f-series-and-i-series-known-issue-list/malformed-tlp-incorrectly-flagged-as-ecrc-error)
states that a TD=1 packet without digest data may be classified as ECRC rather
than Malformed. Its affected family list includes AGIx023R18A and TL Bypass.
This cautions against interpreting an error bit in isolation; it does not prove
that the host sent an invalid packet or that this board encountered that erratum.

The [finite-completion-credit issue](https://docs.altera.com/r/docs/683584/current/agilex-7-f-series-and-i-series-known-issue-list/slow-completion-response-from-configuration-requests-targeting-r-tile-endpoint-connected-to-downstream-port-with-finite-completion-header/data-credits)
specifically concerns PCIe IP endpoint mode and lists 24.3.1 as its fix release.
The current imported CXL design uses full_tlp_bypass, so the issue title alone
does not establish applicability to this failure.

The [PCIe TL Bypass ECRC guide](https://docs.altera.com/r/docs/683501/26.1.1/r-tile-avalon-streaming-ip-for-pci-express-user-guide/ecrc)
also distinguishes digest stripping from generation/checking and warns that the
strip-mode error status cannot be associated with a specific TLP by application
logic. This is PCIe documentation, not independent confirmation of the current
CXL native-interface contract. No TD clearing or strip-mode parameter change has
been made based on these documents.
