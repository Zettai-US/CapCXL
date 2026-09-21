# Configuration-write ECRC boundary: v13 read-control result

## Status

The standard CfgWr0 completion with Root Port ECRC generation enabled is
**not repaired**. This run did not issue a configuration write. It built and
temporarily loaded a read-only diagnostic image to identify the receive
boundary, captured a matching known-good CfgRd0/CplD pair, rejected the
proposed pending-register observation point, and restored the known-good
image. ECRC generation/checking, AER, and DPC stayed enabled; no reboot,
flash operation, priority change, TD clearing, or manual BAR assignment
occurred.

## Image qualification

The isolated `ia780i_prestrip_cfg_v13_bbrev1` revision was derived from the
v11 native collector and adds 568 bits to `cfg_path_4`: all 512
`u_rnr_full_aib2ehp|pend_sopeop_ff.st_data` bits and 56 sideband bits.
Its RX0 collector has 1488 sampled bits. Against v12, its QSF differs only
in generated date, Signal Tap file, and output directory. Quartus 25.1
synthesis, fitter, multicorner STA, assembly, and RBF generation passed.
All 9 collectors' synthesis connection tables match requested ports, and
all 568 new aliases (including physical copies) are on the expected
2.222 ns HIP clock. Reported timing has no negative slack; the complete
unconstrained-path summary is zero. These gates qualify a diagnostic
image, not protocol correctness.

RBF SHA-256:
`9c4d791886f3c0f7fc68cb2683f90fd74b68846be0719b8be12b8479077c5c8a`.
The RBF differs from v12 and is not a functional ECRC fix.

## Matched hardware control

On `shu2` the v13 RBF was loaded with the container's *stream* command.
`lanxin2` underwent only scoped DPC W1C/uncontainment and downstream
rescan. The Root Port returned DPC `1f00`, Link `3105`; the endpoint ID
read returned `0ddb8086` without containment. An initial 25-second
capture timed out without a stimulus. A 120-second capture also timed out
without a stimulus. In the third capture, several guarded ID reads were
issued while the acquisition ran; five collectors reached DONE while
others timed out. The relevant RX0 and TX2/TX3 CSVs were exported and
decoded. A partial acquisition is not a nine-collector success.

The matched event in that one capture is:

| Signal | HIP cycle | Header/details |
| --- | ---: | --- |
| RX0 | 154414801969 | `0400800100005a0f0100000000000000`, CfgRd0, TD=1, BDF 01:00.0, offset 0, requester 0, tag `5a` |
| TX2/TX3 | 154414802167 | `4a0000010000000400005a0000000000`, successful CplD, same requester/tag, data `0ddb8086`, ready=1 |

The two TX collectors observe the same offered packet, not two separate
completions. The host returned `0ddb8086`; the matched native pair is
198 HIP cycles apart. Ready is not independently a wire-level receipt,
but the host return confirms the read path worked in this control.

For the 4096 valid samples in RX0, `pend_sopeop_ff.st_sop`, `.st_eop`,
and its 512-bit data are all zero, including the exact RX event. All
512 bits were sampled with a complete known-bit mask. Thus this
particular pending register is not a live tap for the observed CXL.io
request. It is **not evidence** that ECRC was absent at the physical
link or at a different EHP path. The v12 EHP output represents the
same type of read as 4 DW and the one-DW write as 5 DW with TD=1;
that output is already downstream of possible digest processing.

Read-only post-fit ECO connectivity tracing shows
`o_rx_st_data[0/1/31/128/159/160/511]` receive its D input from
`u_rnr_full_aib2ehp|fr0_sopeop_out.st_data[...]` LUTs. Those LUTs
have direct register fanins under
`u_rnr_cxl_soft_rx_wrapper|rx_aib_deskew_0_23|dpchannels[*]`.
This identifies an active upstream data path; it does not expose the
encrypted LUT equations, establish raw lane ordering, or validate ECRC.
The inspected `pend1_sopeop_ff` inventory alone is not enough to
claim that the alternative pending register is live.

## Recovery and next gate

After the read-only run, the known-good RBF
`7cfc1163132237f8b0254d2628ae07d3acdc6d8a818a6202b9647997cb2b2758`
was streamed back. Scoped recovery evidence is
`/tmp/ia780-dpc-reinit.qJEG3v`; final guarded ID read evidence is
`/tmp/capcxl-read-control.3lipgT.tar.gz` on `lanxin2`, with DPC
`1f00`, Link `3105`, and endpoint ID `0ddb8086`.

Before changing protocol logic, capture the actual deskew-to-`fr0`
data and sidebands with a proven bit/lane mapping, correlate a single
TD=1 write to RX/TX and host DPC, and check its digest against the
exact request. The present pending-register tap must not be used to
justify TD clearing, malformed suppression, or fabricated completion.
No v13 write was issued because the proposed upstream tap was inactive.

Raw evidence on `giga`:

- `logs/prestrip_cfg_v13_fit_20260921/capcxl-v13-read-20260921c.tar.gz`
  (SHA-256 `19ef5c3509247f46934688e7ec67e350bcd157895976d14d07922630d09d797f`)
- `logs/prestrip_cfg_v13_fit_20260921/ehp-output-eco-fit.log`
- `logs/prestrip_cfg_v13_fit_20260921/fr0-lut-eco.log`
- `logs/prestrip_cfg_v13_fit_20260921/synthesis-connections.json`
- `logs/prestrip_cfg_v13_fit_20260921/slack-gate.json`
- `logs/prestrip_cfg_v13_fit_20260921/native-clock-unconstrained-gate.json`
- `logs/prestrip_cfg_v13_fit_20260921/prestrip-clocks.tsv`

The attempted connection review against the fitter report yielded
zero rows because this connection table is in the synthesis report;
`synthesis-connections.json` is the corrected pass receipt.
