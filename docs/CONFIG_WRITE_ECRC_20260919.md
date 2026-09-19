# Standard configuration writes: native completion evidence

## Status

Two real PF0 configuration writes completed when Root-Port ECRC generation was
temporarily disabled. This is a diagnostic A/B, NOT an FPGA repair or an approved
deployment workaround. ECRC generation was restored after each test. The user
subsequently required an FPGA-only repair with generation left enabled; do not
repeat the ECRC-off experiment without new authorization.

No host reboot, flash write, priority change, forced BAR address, or DPC/AER
disable was performed. Root ECRC checking stayed enabled.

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

Software regression after the RX0-only profile: 178 tests, zero failures, one skip.
The native decoder independently preserves data-only RX beats and explicitly
decodes TD/EP without changing the recorded header. Four mocked experiment
tests cover success, child failure, uncertain generation-disable write, and failed
restore readback. None of those unit tests accesses hardware.
