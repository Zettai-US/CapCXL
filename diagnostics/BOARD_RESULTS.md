# Board results: configuration write to completion

## Answer

The instrumentation image is built and loaded; the configuration-write fault
is not fixed. A zero-value endpoint AER status write still triggered root-port
DPC in an earlier controlled test. No matched completion is proven.

## Image qualification and loading

- Checkout: giga:/root/CapCXL-type3-mem-push, branch type3-mem.
- Image: ia780i_type3_cfgtrace_bbrev1.rbf, 4624/4624 debug inputs connected.
- Fitter/STA and native acquisition-clock qualification passed; HIP setup
  margin 0.001 ns. Preliminary vendor timing-model warnings remain.
- RBF SHA256: dbe58aceed3401d43048432f51fba29a2cffe39520cd2d4d550b23af21190ca1.
- Temporary USB stream loaded successfully on shu2, container 929, board serial
  9100125, BMC 1.3.1-6. Hash matched before loading. SDK reports stream image;
  this is not an independent cryptographic hardware attestation.
- No reboot, flash write or priority change. DPC protection remains enabled.

## Observed host fault

On lanxin2, root port 0003:00:00.0 and endpoint 0003:01:00.0:

1. Bounded error clearing/recovery restored root DPC=1f00, Link=3105 and readable
   endpoint identity 0ddb8086. No repeated rescan loop.
2. Single endpoint 104.L=00000000 caused DPC=1f09 and Link=1015.
3. Subsequent endpoint accesses were stopped. Host write returning zero is
   not evidence of successful device completion.
4. A later bounded recovery restored the link. No further configuration write
   was performed during the trigger-repair experiments below.

## Instrumentation fault and repair

Earlier acquisitions completed before the planned transaction while every
sampled RX valid was zero. They cannot locate a missing request or completion.
Adding setup-view metadata alone did not change this behavior.

The installed Quartus native template stores a basic expression as text in
trigger/events/level, e.g. 'signal' == high. The generator previously set only
presentation level-0 attributes and left that expression empty. Runtime-only
repair fills the event expression while retaining fitted vectors, config, clock
and IP identity; structural regression tests verify these remain unchanged.

The repaired RX condition remained PRE with zero triggers through a 120-second
idle negative control and timed out as expected. Evidence:
logs/board-rxexpression-negative/. Timeout exports are retained as negative
control evidence, not treated as successful request captures.

The repaired cross-trigger session also reached PRE with zero triggers on all
three instances, rather than prematurely finishing the receiver instances.
The idle three-instance session timed out as expected. After explicit user
approval, a fresh attestation and new hybrid session were used: HIP independently
waited for its fitted RX segment-0 header input, CAM waited for configuration-write
decode, and SBR retained the compiled CAM cross-trigger. All reached PRE before
the single approved endpoint 104.L=00000000 at host UTC 04:51:24. Root DPC changed
1f00 -> 1f09 and link 3105 -> 1015; endpoint reads stopped. Root AER uncorrectable
status was 00004000 (completion timeout), correctable 00000000, root error status
00000001, DPC control remained 003a. All three acquisitions timed out. See
logs/board-approvedwrite/ and logs/capcxl-write-probe.Os9gMm.tar.gz.

After captures and the ring dump finished, bounded recovery at host UTC 04:55:09
cleared only saved W1C status and performed one downstream rescan. Final root
DPC=1f00, link=3105 and endpoint ID=0ddb8086; no new DPC. Boot was unchanged.
Receipt: logs/capcxl-recovery-FBUuiM.tar.gz. This restores accessibility, not
the defective write completion path.

This establishes fault reproduction with corrected runtime conditions, not
the absence of all device RX traffic: the fitted HIP trigger covers segment 0
only, and CAM's single fitted trigger covers p_slcfgwr1. Wider receive/decode
trigger coverage needs a newly compiled, separately qualified image.

## Independent ring recorder

Virtual JTAG instance 42 successfully exported 256 frozen records through the
existing passive recorder. Signature/layout/geometry and chronology passed the
decoder checks. Raw file: logs/approvedwrite-ring-20260918.txt; decoded JSON is
adjacent. The recorder was not rearmed before this test, so its first-auto-trigger
history may correspond to an earlier fault after this image load; do not match
it to the newly approved write by filename or retrieval time.

The retained ring has IP uncorrectable/SERR trigger at capture cycle 136166489950,
IP flags 00000004 and zero native error header. Application TX ready stays high,
the trigger record has all observable reset levels released, and the ring has
zero application RX/TX headers. Bridge completion-header credits are 63, no
application error is offered, and no TX stall is shown in this retained window.
These observations do not establish the state of the encrypted internal normal
configuration completion queue or prove a link-level packet.

Lifetime PF0 external AVMM counts show 4 accepted reads / 4 read-response beats,
last address 200f00; PF1 shows 1 / 1, last 200e00. Neither reports an external
AVMM write. These interface-level counters do not cover all internal config writes.

## Remaining proof

Arm all three instances, issue exactly one approved write from a fresh identity
attestation, and correlate requester/tag/address/byte enables with the internal
decode and native completion. If DPC appears, stop endpoint accesses immediately.
Internal completion construction is not proof of transmission; HIP valid needs
ready/acceptance, and packet ordering must be confirmed from vendor wire mapping.
Default CSV ns labels are sample indices, not measured hardware time; cross-clock
latency and the stage at which this write stalls are not yet established.

Validation: 31 Python tests pass. Raw captures and build receipts are separate
from hardware-correctness claims. No timeout relaxation or DPC disable is used.
