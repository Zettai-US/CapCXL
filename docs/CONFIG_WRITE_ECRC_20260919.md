# Standard configuration writes: native completion evidence

## Status

Two real PF0 configuration writes completed when Root-Port ECRC generation was
temporarily disabled. This is a diagnostic A/B, NOT an FPGA repair or an approved
deployment workaround. ECRC generation was restored after each test. The user
subsequently required an FPGA-only repair with generation left enabled; do not
repeat the ECRC-off experiment without new authorization.

No host reboot, flash write, priority change, forced BAR address, or DPC/AER
disable was performed. Root ECRC checking stayed enabled.

Latest FPGA-only result: the timed v8 image passes an ECRC-on ID-read positive
control, but the same ECRC-on Command write still fails. It is NOT a functional
repair. The request is now observed through parser0/p with unchanged TD/header
and data. No native TX packet is present in its synchronized 4,096-cycle window.
The original CEU image and healthy link were restored at the end of this test.

## Captured transactions

| Field | Command exact-value write | AER zero-mask write |
| --- | --- | --- |
| Host UTC | 2026-09-19 21:36:15 | 2026-09-19 21:41:45 |
| Target | 0003:01:00.0, offset 0x004 | 0003:01:00.0, offset 0x104 |
| Value / first BE | 0x0000 / 0x3 | 0x00000000 / 0xf |
| Requester / tag | 0x0000 / 0x78 | 0x0000 / 0xb5 |
| RX header | 44000001000078030100000400000000 | 440000010000b50f0100010400000000 |
| TX header | 0a000000010000040000780000000000 | 0a000000010000040000b50000000000 |
| RX HIP cycle | 37760168447 | 186070566215 |
| TX HIP cycle | 37760168575 | 186070566343 |
| Observed interval | 128 HIP cycles | 128 HIP cycles |

Both captures have a unique matched Cpl, status SC, length zero, byte count four,
SOP/EOP/ready asserted, dvalid deasserted, and ready history 0xffffffff.
Both TX windows cover their request. RX payload bits are all known zero.
The host guard reports DPC=1f00 and Link=3105 immediately and after 200 ms.
This combines native-interface packet evidence with host health, not an external
wire-analyzer measurement. No nonzero data-update or general BAR-access claim is
made from these no-side-effect writes.

Root 0003:00:00.0 AER control 0x118 changed 000001e0 -> 000001a0 -> 000001e0:
only generation-enable bit 0x40 was changed, and restoration was verified.
The earlier TD=1 Command request was
440080010000a2030100000400000000 and triggered containment. Its old TX window did
not cover the request, so that capture does not establish an internal TX drop.

## Image and evidence

Temporary native image: ia780i_native_cfg_bbrev1_20260918.rbf.
SHA256: 5cc88300d18ecac8a7d5fa41e19f598b57d30f77d34316f6c3bf6c26b92475dd.

On shu2, raw CSV/VCD and session metadata are under:

- /tmp/capcxl-cfg-completion/capture-ecrc-off-command-20260919T2136Z/
- /tmp/capcxl-cfg-completion/capture-ecrc-off-aer-20260919T2142Z/

Directory names are labels; the host UTC values above come from execution logs.
Unused capture instances timed out. Relevant RX0/TX collectors completed and
exported, but the overall multi-instance acquisition reports incomplete status.
This must not be reported as all collectors triggering successfully.

Preserved on giga under the checkout's logs/ecrc_cfg_write_20260919/:

- ecrc-off-command-native-20260919.tar.gz
- ecrc-off-aer-native-20260919.tar.gz
- ecrc-off-command-correlation.json
- ecrc-off-aer-correlation.json
- capcxl-ecrc-host-evidence-20260919.tar.gz
- regression.log

Host child archives: capcxl-write-probe.E71Am8 and capcxl-write-probe.hNWXnL.
Host restore archives: capcxl-ecrc-control.VbBXdv and capcxl-ecrc-control.gwGYyw.
These are evidence records, not permission to replay hardware actions.

## Remaining FPGA work

The TD/ECRC-sensitive failure is isolated by A/B, but its implementation-level
cause is not proven. Do not clear TD, discard a presumed digest, or alter credit
parameters based on this observation alone. Verify native ingress, parser stages,
internal write decode, and TX handshake on the same TD=1 request.

The v7 parser capture rebuild uses RX-trigger-aligned TX windows. Programming is
gated by exact input connections, multicorner timing, sampling-clock qualification,
physical TX register coverage, source hashes, and separate DRC review. A diagnostic
image passing these gates still is not a functional configuration-write fix.

The v7 fit completed but failed the timing gate: HIP setup slack -0.225 ns,
TNS -41.625 ns at Slow vid2 100C, with 531 failing endpoints in the report.
The leading path runs from parser2 rcrb_detected_o to parser1 decision logic.
No v7 RBF was assembled or programmed. A v8 RX0-boundary-only diagnostic removes
internal RCRB/decision taps and RX1-3 parser taps, reducing new parser inputs from
5,526 to 1,056. It retains all native RX collectors and RX0-triggered full TX
snapshots. This is an instrumentation change, not a verified functional repair;
its independent fit, timing and board validation are still required.

The subsequent full RX data-beat audit found exactly one RX0 data beat in both
Command captures, with empty=7 and SOP/EOP asserted. It found no additional RX0
data-only beat within either 4096-sample window. A separate stored PF1 read-control
capture contains five TD=1 configuration reads, all with dvalid=0 and no RX0 data
beats. These observations narrow the difference to the TD-plus-write-data path;
they do not establish whether ECRC was stripped or checked before the observed
interface. Other segment windows are not automatically synchronized by these old
captures. Audit JSON files are retained beside the A/B evidence.

## Tool verification

The decoder now retains payload-only parser cycles and preserves unknown data.
The write correlator requires dvalid=0 for a successful Cpl. The reversible
experiment helper has single-write attestation, exclusive locking, signal cleanup,
generation restoration, and log archiving even when restore readback fails.
It is retained for audit/reproduction, not enabled automatically.

Software regression including STP round-trip checks: 183 tests, zero failures,
one skip (`logs/parser_v8_tools_final_20260919.log`).
The native decoder independently preserves data-only RX beats and explicitly
decodes TD/EP without changing the recorded header. Four mocked experiment
tests cover success, child failure, uncertain generation-disable write, and failed
restore readback. None of those unit tests accesses hardware.

## FPGA-only IP 1.16 candidate

The previously generated actual-device IP 1.16 candidate was also tested with
Root ECRC generation AND checking enabled (0x118=000001e0). Its 682-record timing
summary passed all reported slack checks; signoff had no high-severity violation,
but nine medium/low rule classes remained. There were no new ignored assignments
or waivers relative to the older memory-only baseline. This is not a clean-DRC or
full board-qualification claim.

Image: ia780i_type3_ip116_bbrev1_20260919.rbf

SHA256: d2529c9390b0d81bcd5174eb311043bf472a93e4514f9f0eaa4d0b0dcd66f846

After temporary stream and scoped recovery, the endpoint read 0ddb8086 with
DPC=1f00, Link=3105. At 2026-09-19 23:00:44 UTC, one guarded exact-value Command
write (04.W=0000) immediately produced DPC=1f09, Link=1015. Evidence archive:
capcxl-write-probe.oXuRC4.tar.gz. The host return was not accepted as a completion
success. There was no native packet capture for this candidate.

Therefore upgrading to this IP 1.16/correct-part image alone is NOT a repair.
The original CEU trace image was restored by volatile stream; scoped recovery
at 23:02:05 UTC returned ID=0ddb8086, DPC=1f00, Link=3105, without a reboot or
an ECRC configuration change. Recovery evidence: /tmp/ia780-dpc-reinit.mZzUn8
on lanxin2. The RX0-boundary diagnostic build remains the next localization step.

## V8 diagnostic qualification

The v8 build passed all 691 reported timing records, HIP setup slack +0.005 ns
and TNS zero. Sampling-clock/unconstrained checks, all 1,852 native TX register
bits, and 1,056 parser tap clock checks passed. No timing waiver was introduced.
This diagnostic disables CEU and is not a production CEU image.

Signoff DRC is NOT clean. Nineteen rule classes still fail; no new ignored
assignments or waivers were added relative to the native-capture baseline.
CDC-50004 changes from six to seven vendor BAR-valid crossings. CDC-50012 changes
from 651 to 654; the detailed report lists only 500 rows, so the endpoint comparison
is not exhaustive. Inspected rows concern vendor BAR/reset/sideband paths, not
the native TX observer. A temporary diagnostic trial is not DRC signoff.

Quartus STP parse/close rewrote only serialization and GUI metadata. A structured
XML comparison accepted only empty global_info/position_info and is_expanded
attributes, preserving all functional fields and node order. The original exact
STP was restored; every source hash passed before and after assembly. The parser
now opens a disposable copy so validation does not rewrite its input. Evidence:
`logs/parser_cfg_v8_fit_20260919/stp-roundtrip-audit.json`.

SOF SHA256: fe8324f1b7ea5d38d15975c30d215a56d53517c80067390527d5649c12c43db2

RBF SHA256: 2e26d0ec6e1e22bc220044c898f83b7dd98af6eeb53ce07505761ccc015df74e

The RBF transfer and container copy hashes matched before volatile stream.
Scoped recovery at 2026-09-19 23:37:06 UTC returned ID=0ddb8086,
DPC=1f00, Link=3105, with Root 0x118 still 000001e0. Recovery evidence:
`/tmp/ia780-dpc-reinit.IFY73O` on lanxin2. A guarded ID read at 23:37:36 UTC
returned 0ddb8086 without immediate or delayed DPC; host archive:
`/tmp/capcxl-read-control.h7OnIe.tar.gz`. Native capture analysis is recorded below.

## Read-only endpoint AER observation

Before the v8 stream, on the restored CEU image, endpoint AER status was 00040000
(Malformed TLP), AER control 00000212 and header log was
74008001/00000050/00000000/00000000. Root ECRC control remained 000001e0,
DPC=1f00, Link=3105. The recorded header is TD=1 MsgD, not the selected Command
write; this sticky status must not be attributed to that write. No endpoint
status-clear write was issued. These values do not prove a specific parser bug.

## V8 ECRC-on matched captures

Both tests kept Root 0x118=000001e0. Every collector reported PRE before the
single selected access. Unused collectors timed out: the capture program returned
3 and preserved partial exports. Do not describe either run as a complete
nine-collector acquisition.

| Observation | ID read positive control | Command exact-value write |
| --- | --- | --- |
| Host UTC | 2026-09-19 23:37:36 | 2026-09-19 23:41:27 |
| Request header | 0400800100003c0f0100000000000000 | 44008001000096030100000400000000 |
| TD / tag | 1 / 0x3c | 1 / 0x96 |
| RX HIP cycle | 43396331159 | 147181213750 |
| multi0 cycle | 43396331160 | 147181213751 |
| parser0/d cycle | 43396331161 | 147181213752 |
| parser0/p cycle | 43396331162 | 147181213753 |
| Internal decode collector | p_slcfgrd1 observed once | no p_slcfgwr1 event; timed out |
| Matched TX | SC CplD, data 0ddb8086, ready=1 | none in captured window |
| DPC / link after access | 1f00 / 3105 | 1f09 / 1015 |

Read TX: 4a0000010000000400003c0000000000 at HIP cycle 43396331360,
201 cycles after ingress; dvalid/SOP/EOP/ready=1 and ready history ffffffff.
The two full TX collectors cover the same read request and record the same
packet, not two independent completions.

Write RX, multi0, parser0/d and parser0/p all retain the exact same header.
RX and parser d/p contain known zero data with hvalid/dvalid/SOP/EOP asserted.
RX empty=7; one data beat is present. The reduced multi0 taps do not include its
full data vector, so no zero-data claim is made for that stage. Both TX collectors
contain no active header in cycles 147181211702 through 147181215797, including
2,047 cycles after the request. This is not a proof of absence for all future time.

Neither the successful read nor failed write has a parser0/o valid event. That
alone cannot identify a drop: both are marked passthrough and the successful read
uses a different downstream route. The unsynchronized, untriggered write-decode
buffer is also not a cycle-aligned absence proof. The narrowing supported here is
intact ingress through parser0/p, with no completion in the aligned TX window;
the next boundary to inspect is passthrough-to-configuration decode/error handling.

The involved cxl_io_cfg and cxl_io_rx_avst_parser RTL files are protected vendor
IP. No evidence establishes the digest stripping/checking contract at that
boundary yet. Clearing TD, appending an invented digest, disabling error checks,
or replacing a write with a fabricated successful completion is not a repair.
No such functional modification was made in this run.

Evidence on giga, under `logs/ecrc_cfg_write_20260919/`:

| Archive | SHA256 |
| --- | --- |
| capcxl-v8-read-native-20260919.tar.gz | bde9dce520e7673efd2fba0a2683f3b386db26a7678e6557475ce93e7b499554 |
| capcxl-v8-command-native-20260919.tar.gz | 8815361a4fbf5aa3d158c152154653d2d6da2d91cd51c5cbd608cbd429056589 |
| capcxl-read-control.h7OnIe.tar.gz | cdf7ae00bfd310c22729b4985ae4c11f30a36c0fe02627d54229a6d9dd5fbf76 |
| capcxl-write-probe.zateSK.tar.gz | d23f1aeaad34f34226aa6d90cbcc7a84946445b99117a47f871f3eb50d8db163 |

Decoded files are `v8-{read,command}-{rx0,tx2,tx3,correlation}.json` in the same
directory. The board was restored by volatile stream to CEU RBF SHA256
7cfc1163132237f8b0254d2628ae07d3acdc6d8a818a6202b9647997cb2b2758.
Scoped recovery at 23:46:42 UTC (`/tmp/ia780-dpc-reinit.8VpZQr` on lanxin2)
returned ID=0ddb8086, DPC=1f00, Link=3105 and Root ECRC=000001e0.
No host reboot, flash write, or priority change was performed.

## 2026-09-21 source-stage AER/checker experiment

This follow-up tested whether setting PF0 AER and ECRC-check capability at the
inner `intel_rtile_cxl_ast` instance before Qsys generation changes the actual
Type-3 CXL.io completion path. It does not.

The isolated Qsys generation completed 682 files with the two inner parameters
enabled. The temporary vendor generator and Qsys family-workaround JAR were
restored after generation; their installed SHA256 values are respectively
`554c35318ec8b1ce8dc78d77e057ddab76326d9acfd87b12a341bc48ccfbcf3a`
and `9c17addcd7679c1c5778a6db463167cca1caf876751cba8281b80f8d08b52a30`.
Generated metadata and `rtile_cxl_ip.v` report PF0 AER enabled and the hard
checker capable, but the endpoint still reports AER control `0x00000212` and
`ECRCGenCap- ECRCGenEn- ECRCChkCap- ECRCChkEn-`.

An automated byte-for-byte audit shows that all seven soft-path contract files
are unchanged from the control tree: `cxl_io_cfg.sv`, `cxl_io_straps.sv`,
`cxl_io_gti.sv`, `cxl_io_gtiqc.sv`, `cxl_io_pcfgwrite_rdl.sv`,
`cxl_io_rx_avst_parser.sv`, and `cxl_io_top.sv`. This is therefore an AST-only
diagnostic, not a soft CXL.io repair. This matches the public R-Tile user guide:
hard-IP ECRC generation/checking is supported when the IP is not in TL Bypass
mode, while this design is fixed to `Full TLP Bypass`.

The fully compiled candidate passed the recorded timing gates. Its volatile RBF
was `ia780i_type3_soft_aer_ecrc_seed5_20260921.rbf`, size 8,912,896 bytes,
SHA256 `e963a57ea711105156841492a3d2e527436002b2d3e5abf6c6a9e65163f82a4b`.
After temporary stream and scoped reinitialization, a read-only control passed
with DPC `1f00`, Link `3105`, and endpoint ID `0ddb8086`.

At 2026-09-21 03:19:20 UTC, one guarded exact-value Command write
(`0003:01:00.0`, `04.W=0000`) immediately changed DPC/Link from `1f00/3105`
to `1f09/1015`. Root AER UE status changed from `0x00000000` to `0x00004000`,
Root Error Status from `0x00000000` to `0x00000001`, and DPC status from
`0x00000001` to `0x00000005`. No endpoint read was attempted after containment.
Host evidence is `/tmp/capcxl-write-probe.T5cxrH.tar.gz` on lanxin2.

The known-good trace image was immediately restored by volatile stream, without
reboot or flash write. Scoped recovery evidence is
`/tmp/ia780-dpc-reinit.8InbR4`; the final read-control archive is
`/tmp/capcxl-read-control.ndFl50.tar.gz`. Final state was endpoint `0ddb8086`,
DPC `1f00`, Link `3105`, with the read guard passing.

`tools/enable_generated_pf0_ecrc_checker.py` now refuses mutation by default.
The AST-only diagnostic requires `--acknowledge-ast-only` plus an explicit
baseline tree, verifies the seven soft files above, and selects the active AST
source from the wrapper instead of assuming only one generated source exists.
`tools/setup_type3_ip116_ecrc_check_project.tcl` likewise requires
`CAPCXL_ALLOW_AST_ONLY_DIAGNOSTIC=1` and labels its project/output as a
diagnostic. Five unit tests pass on giga.

The remaining repair boundary is the protected soft CXL.io receive path. The
measured TD=1 write reaches the parser with header and one data DWORD valid in
the same cycle while the length state still reflects the preceding value; the
parser then raises receive-length/data-phase errors and emits no completion.
A valid next candidate must change that soft-path behavior, retain TD and ECRC,
produce a matched successful completion, and keep AER/DPC enabled. Further
AST-only capability edits, hard ECRC strip in Full TLP Bypass, and host ECRC
disable are rejected repair paths.
